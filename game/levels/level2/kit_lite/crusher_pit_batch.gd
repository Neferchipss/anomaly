class_name CrusherPitBatch
extends Node3D
## Draw-call batcher for a group of Crusher Pit kit props (#1054). Put it on a node whose children are
## `crusher_pit_prop.gd` pieces: instead of every piece building its own meshes (and its own ink hull,
## and its own shadow decision), the pieces that are one plain mesh are drawn as a few `MultiMeshInstance3D`s,
## one per (glb, shadow, outline, 40 m cell). The piece nodes stay in the scene as empty markers, so paths and
## transforms are unchanged; look, restyle, shadow and ink-hull rules are the prop script's own.
## A piece that is not a single plain mesh is left to build itself as before.
## The closed shipping containers among the pieces also get a box collider here (#2258): they are drawn only,
## and the player walked into them.

const PROP := preload("res://art/env/level2/crusher_pit_prop.gd")
const CELL_M := 40.0
const CONTAINER_PREFIX := "cp_container"
## The three container models are one shape: this size, standing on their origin.
const CONTAINER_SIZE_M := Vector3(5.68, 2.677, 6.24)

static var _meshes: Dictionary = {}

# group key -> {mesh, hull, shadow, xforms: Array[Transform3D]}
var _groups: Dictionary = {}


func _enter_tree() -> void:
	# Runs before the children's _ready: take over every piece we can batch by emptying its glb_path.
	var proto: Node3D = PROP.new()
	for n: Node in find_children("*", "Node3D", true, false):
		var prop := n as Node3D
		if prop.get_script() != PROP or String(prop.get("glb_path")).is_empty() or prop.get_child_count() > 0:
			continue
		var glb: String = prop.get("glb_path")
		var mesh: Mesh = _mesh_for(glb, proto)
		if mesh == null:
			continue
		# children are not inside the tree yet in _enter_tree: fold the local transforms up to this node by hand
		var to_prop: Transform3D = _local_to_self(prop)
		var xf: Transform3D = to_prop * (_meshes[glb]["rel"] as Transform3D)
		var scl: Vector3 = to_prop.basis.get_scale().abs()
		var dims: Vector3 = mesh.get_aabb().size * scl
		var lower: String = (String(prop.name) + " " + glb.get_file()).to_lower()
		var cast: bool = _casts(dims, lower, bool(prop.get("casts_shadow")))
		var scatter: bool = InkHull.is_scatter_name(lower) or maxf(dims.x, maxf(dims.y, dims.z)) < InkHull.SCATTER_MAX_M
		var cell := Vector2i(floori(xf.origin.x / CELL_M), floori(xf.origin.z / CELL_M))
		var key := "%s|%s|%s|%s" % [glb, cast, scatter, cell]
		if not _groups.has(key):
			_groups[key] = {"glb": glb, "shadow": cast, "scatter": scatter, "xforms": []}
		(_groups[key]["xforms"] as Array).append(xf)
		prop.set("glb_path", "")
		prop.set_meta(&"batched_glb", glb)
	proto.free()


## A batched piece has an empty `glb_path` and keeps the glb in its meta.
func _add_container_solids() -> void:
	for n: Node in find_children("*", "Node3D", true, false):
		var prop := n as Node3D
		if prop.get_script() != PROP:
			continue
		var used: String = prop.get("glb_path")
		if used.is_empty():
			used = String(prop.get_meta(&"batched_glb", ""))
		if not used.get_file().begins_with(CONTAINER_PREFIX):
			continue
		# a piece may be squashed (the stacks are half as wide): the body stays unscaled, the box is sized
		var s: Vector3 = prop.global_transform.basis.get_scale().abs()
		var box := BoxShape3D.new()
		box.size = CONTAINER_SIZE_M * s
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = Vector3(0.0, box.size.y * 0.5, 0.0)
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.scale = Vector3.ONE / s
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		body.add_child(shape)
		prop.add_child(body)


func _ready() -> void:
	_add_container_solids()
	for key: String in _groups:
		var g: Dictionary = _groups[key]
		var mesh: Mesh = _meshes[g["glb"]]["mesh"]
		var xforms: Array = g["xforms"]
		var mmi := _make_mmi(mesh, xforms)
		mmi.name = "Batch_%s" % key.get_slice("|", 0).get_file().get_basename()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if g["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		if not g["scatter"]:
			var hull_mesh: Mesh = _meshes[g["glb"]]["hull"]
			if hull_mesh != null:
				var hull := _make_mmi(hull_mesh, xforms)
				hull.name = InkHull.HULL_NAME
				hull.material_override = InkHull.ink_material(PROP.OUTLINE_GROW_M)
				hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hull.visibility_range_end = InkHull.RANGE_END_M
				hull.visibility_range_end_margin = InkHull.RANGE_MARGIN_M
				hull.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				mmi.add_child(hull)
	# Distance cull by size class (#780); the hulls keep their own.
	LevelStreaming.apply_visibility_range(self)


func _make_mmi(mesh: Mesh, xforms: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


## Same rule as crusher_pit_prop._apply_shadows, on the whole piece (it is one mesh).
static func _casts(dims: Vector3, lower_name: String, force: bool) -> bool:
	if force:
		return true
	var longest: float = maxf(dims.x, maxf(dims.y, dims.z))
	var flat: bool = dims.y < PROP.SHADOW_FLAT_M and maxf(dims.x, dims.z) >= PROP.SHADOW_MIN_M
	if longest < PROP.SHADOW_MIN_M or flat:
		return false
	for w: String in PROP.NO_SHADOW_WORDS:
		if w in lower_name:
			return false
	return true


func _local_to_self(node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = node
	while cur != self and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


## The ink hull is one flat colour whatever the surface, so all its surfaces go into one: one outline draw
## per mesh instead of one per material (#1239). A single-surface mesh is returned as it is.
static func _one_surface(hull: Mesh) -> Mesh:
	if hull == null or hull.get_surface_count() <= 1:
		return hull
	var st := SurfaceTool.new()
	for s: int in hull.get_surface_count():
		st.append_from(hull, s, Transform3D.IDENTITY)
	return st.commit()


## The restyled mesh for a glb (one MeshInstance3D at the root, no transform), or null when it is not that.
static func _mesh_for(glb: String, proto: Node) -> Mesh:
	if _meshes.has(glb):
		return _meshes[glb]["mesh"]
	_meshes[glb] = {"mesh": null, "hull": null, "rel": Transform3D.IDENTITY}
	var inst: Node = proto._instantiate_glb(glb)
	if inst == null:
		return null
	var found: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
	if inst is MeshInstance3D:
		found.append(inst)
	var ok: bool = found.size() == 1 and (found[0] as MeshInstance3D).mesh != null
	var rel := Transform3D.IDENTITY
	if ok:
		# the mesh may sit under plain Node3D wrappers (a Blender export does): fold their transforms in
		var cur: Node = found[0]
		while cur != null:
			if not (cur is Node3D) or (cur != found[0] and cur.get_child_count() != 1):
				ok = false
				break
			rel = (cur as Node3D).transform * rel
			cur = cur.get_parent()
	if ok:
		var src: Mesh = (found[0] as MeshInstance3D).mesh
		var mesh: Mesh = src.duplicate()
		for s: int in mesh.get_surface_count():
			var m: Material = src.surface_get_material(s)
			mesh.surface_set_material(s, proto._material_for(m.resource_name if m != null else ""))
		var hull: Mesh = _one_surface(InkHull._hull_mesh(src, func(_s: int, key: String) -> bool: return not PROP.NO_INK.has(key)))
		_meshes[glb] = {"mesh": mesh, "hull": hull, "rel": rel}
		inst.free()
		return mesh
	inst.free()
	return null
