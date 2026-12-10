extends RefCounted
## Level 5's use of the artists' base08 kit (#857). Loads a kit piece's mesh (no kit collision: the walk
## scenes keep their own boxes) and places many copies of one piece as a single MultiMesh draw, in the
## wreck palette instead of the kit's slate trim. Preload this script (no class_name).

const DIR := "res://art/env/kit_base08/"

static var _meshes: Dictionary = {}


## The piece's mesh, or null if the glb is missing. Cached.
static func mesh(piece: String) -> Mesh:
	if _meshes.has(piece):
		return _meshes[piece] as Mesh
	var path: String = DIR + piece + ".glb"
	var found: Mesh = null
	var inst: Node = null
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			inst = packed.instantiate()
	if inst == null:
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_buffer(bytes, DIR, state) == OK:
				inst = doc.generate_scene(state)
	if inst == null:
		push_error("l5_kit: failed to load %s" % path)
		return null
	for n: Node in [inst] + inst.find_children("*", "MeshInstance3D", true, false):
		if n is MeshInstance3D and found == null:
			found = (n as MeshInstance3D).mesh
	inst.free()
	_meshes[piece] = found
	return found


## One draw for every copy of `piece`. The node is named after the piece and carries meta `kit_piece`.
static func batch(parent: Node, piece: String, xforms: Array[Transform3D], mat: Material, view_end: float = 0.0) -> MultiMeshInstance3D:
	var m: Mesh = mesh(piece)
	if m == null or xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = piece
	mmi.set_meta(&"kit_piece", piece)
	# the dummy headless renderer keeps no instance transforms: tests read the placements from here
	mmi.set_meta(&"kit_xforms", xforms)
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if view_end > 0.0:
		mmi.visibility_range_end = view_end
	parent.add_child(mmi)
	return mmi


## Transform: yaw (degrees about Y), uniform scale `s`, position.
static func xf(pos: Vector3, yaw_deg: float = 0.0, s: float = 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3(s, s, s)), pos)


## Places every collected piece (`{piece: Array[Transform3D]}`) as its own batch. `mats` maps piece -> Material
## (fallback `default_mat`).
static func flush(parent: Node, put: Dictionary, default_mat: Material, mats: Dictionary = {}, view_end: float = 0.0) -> void:
	for piece: String in put:
		var arr: Array[Transform3D] = []
		arr.assign(put[piece] as Array)
		batch(parent, piece, arr, mats.get(piece, default_mat) as Material, view_end)


static func add(put: Dictionary, piece: String, t: Transform3D) -> void:
	if not put.has(piece):
		put[piece] = [] as Array[Transform3D]
	(put[piece] as Array).append(t)
