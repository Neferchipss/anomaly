class_name BossPartSkin
extends RefCounted
## Puts a detailed SAM 3D mesh (`art/enemies/boss/sam/<part>.glb` + `.png`) in place of one part of a rigged boss
## model. Every boss part hangs on exactly one bone, and the new meshes are built in the old part's own space, so
## the new mesh takes the old one's bone and skin: no clip, bone, hitbox or timing changes.

const DIR := "res://art/enemies/boss/sam/"
## The heart's parts share one sheet, so that petals, eye and eyelids still merge into one draw: each part's
## corner of `core_set.png`. "old" is the rig's own sheet, for the eye and the valve caps.
const SHEET := "core_set"
const SHEET_RECTS: Dictionary = {
	"petal": Rect2(0.0, 0.0, 0.5, 1.0), "old": Rect2(0.5, 0.0, 0.25, 0.5), "valve": Rect2(0.75, 0.0, 0.25, 0.5),
	"lid_up": Rect2(0.5, 0.5, 0.25, 0.5), "lid_down": Rect2(0.5, 0.5, 0.25, 0.5),
}
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


## Swaps `target`'s mesh for `part`. A part that repeats round the model (petals, valves) is turned about the
## upright axis by the angle between `first`, the mesh the art was made from, and `target`'s own mesh.
## False, and nothing changes, when the art is missing.
static func swap(target: MeshInstance3D, part: String, first: Mesh = null) -> bool:
	if target == null or target.mesh == null or not ResourceLoader.exists(DIR + part + ".glb"):
		return false
	var key: String = "%s|%s" % [part, target.name]
	if not _meshes.has(key):
		_meshes[key] = _build(target.mesh, part, first)
	if _meshes[key] == null:
		return false
	target.mesh = _meshes[key]
	return true


## Moves the first surface of a part that keeps its own mesh onto the shared sheet; its other surfaces (the glow)
## stay as they are.
static func use_sheet(target: MeshInstance3D) -> void:
	if target == null or target.mesh == null or not ResourceLoader.exists(DIR + SHEET + ".png"):
		return
	var key: String = "old|%s" % target.name
	if not _meshes.has(key):
		var mesh := ArrayMesh.new()
		for i: int in target.mesh.get_surface_count():
			var arrays: Array = target.mesh.surface_get_arrays(i)
			if i == 0:
				_to_sheet(arrays, "old")
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
					target.mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			mesh.surface_set_material(i, _material("old") if i == 0 else target.mesh.surface_get_material(i))
		_meshes[key] = mesh
	target.mesh = _meshes[key]


static func _to_sheet(arrays: Array, part: String) -> void:
	var rect: Rect2 = SHEET_RECTS[part]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i: int in uvs.size():
		uvs[i] = rect.position + uvs[i].clampf(0.0, 1.0) * rect.size
	arrays[Mesh.ARRAY_TEX_UV] = uvs


static func _material(part: String) -> StandardMaterial3D:
	if SHEET_RECTS.has(part):
		part = SHEET
	if not _materials.has(part):
		var mat := StandardMaterial3D.new()
		mat.resource_name = "sam_%s" % part
		mat.albedo_texture = load(DIR + part + ".png") as Texture2D
		_materials[part] = mat
	return _materials[part]


static func _angle(mesh: Mesh) -> float:
	var sum := Vector3.ZERO
	for point: Vector3 in (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		sum += point
	return atan2(sum.x, sum.z)


static func _build(old: Mesh, part: String, first: Mesh) -> ArrayMesh:
	var scene: Node = (load(DIR + part + ".glb") as PackedScene).instantiate()
	var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	var source: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	scene.free()
	if source == null:
		return null
	var arrays: Array = source.surface_get_arrays(0)
	if first != null:
		var turn := Transform3D(Basis(Vector3.UP, _angle(old) - _angle(first)), Vector3.ZERO)
		arrays[Mesh.ARRAY_VERTEX] = turn * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		arrays[Mesh.ARRAY_NORMAL] = turn * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	arrays[Mesh.ARRAY_TANGENT] = null # no normal map
	if SHEET_RECTS.has(part):
		_to_sheet(arrays, part)
	var old_arrays: Array = old.surface_get_arrays(0)
	if old_arrays[Mesh.ARRAY_BONES] != null:
		var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var old_weights: PackedFloat32Array = old_arrays[Mesh.ARRAY_WEIGHTS]
		var slot: int = 0
		for i: int in 4:
			if old_weights[i] > old_weights[slot]:
				slot = i
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(count * 4)
		weights.resize(count * 4)
		for i: int in count:
			bones[i * 4] = old_arrays[Mesh.ARRAY_BONES][slot]
			weights[i * 4] = 1.0
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material(part))
	return mesh
