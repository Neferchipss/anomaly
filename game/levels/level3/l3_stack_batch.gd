class_name L3StackBatch
extends Node3D
## Batches the Shanty Overpass wall stacks (#1050). The scene still lists every stack as a `bazaar_prop` node
## (position, yaw and scale are the layout; `dress_walks.py` writes them), but 267 separate props cost ~6,700
## draw items. On `_ready` this node swaps them for one `MultiMeshInstance3D` per stack variant and 60 m
## chunk of the street (one draw per surface per chunk), using the `_lite` copy of each stack glb
## (`make_stack_lite.py` beside this file: same silhouette and colours, no ropes or posts, ~210 tris).
## Each chunk also gets one ink-outline multimesh that disappears past `HULL_RANGE_M`, like `InkHull`.

const CHUNK_M := 60.0
## Hull draw distance: InkHull's 35 m plus half a chunk, because the range is measured to the chunk, not each stack.
const HULL_RANGE_M := InkHull.RANGE_END_M + CHUNK_M * 0.5
## #781: a chunk is hidden past 120 m (its centre, so half a chunk more keeps the near stacks drawn to 120 m).
const STACK_RANGE_M := LevelStreaming.MEDIUM_RANGE_M + CHUNK_M * 0.5
const PROP := preload("res://art/env/level3/bazaar_prop.gd")

var _templates: Dictionary = {}


func _ready() -> void:
	var groups: Dictionary = {}
	for c: Node in get_children():
		var path: String = String(c.get(&"glb_path")) if c is Node3D else ""
		if path.is_empty():
			continue
		var key := Vector2i(path.hash() & 0xffff, int(floor(-(c as Node3D).position.z / CHUNK_M)))
		if not groups.has(key):
			groups[key] = {"path": path, "xf": []}
		(groups[key]["xf"] as Array).append((c as Node3D).transform)
		remove_child(c)
		c.free()
	var keys: Array = groups.keys()
	keys.sort()
	for key: Vector2i in keys:
		_build_chunk(groups[key]["path"], groups[key]["xf"], key.y)


func _build_chunk(path: String, xforms: Array, chunk: int) -> void:
	var tpl: Dictionary = _template(path)
	if tpl.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tpl["mesh"]
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = "Batch_%s_%d" % [path.get_file().get_basename(), chunk]
	inst.multimesh = mm
	inst.visibility_range_end = STACK_RANGE_M
	inst.visibility_range_end_margin = LevelStreaming.RANGE_MARGIN_M
	inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(inst)
	if tpl["hull"] != null:
		var hmm := MultiMesh.new()
		hmm.transform_format = MultiMesh.TRANSFORM_3D
		hmm.mesh = tpl["hull"]
		hmm.instance_count = xforms.size()
		for i: int in xforms.size():
			hmm.set_instance_transform(i, xforms[i])
		var hull := MultiMeshInstance3D.new()
		hull.name = "InkHull"
		hull.multimesh = hmm
		hull.material_override = InkHull.ink_material(PROP.OUTLINE_GROW_M)
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hull.visibility_range_end = HULL_RANGE_M
		hull.visibility_range_end_margin = InkHull.RANGE_MARGIN_M
		hull.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		inst.add_child(hull)


## The styled mesh (comic materials, as `bazaar_prop` restyles it) from the lite glb, and the outline hull from the
## FULL glb: the inverted hull needs closed geometry, which the lite copy no longer has. The hull is merged into
## one surface and only drawn within `HULL_RANGE_M`. Built once per glb.
func _template(path: String) -> Dictionary:
	if _templates.has(path):
		return _templates[path]
	var out: Dictionary = {}
	var lite_prop: Node3D = _prop_for(path.get_file().replace(".glb", "_lite.glb").insert(0, "res://levels/level3/"))
	var lite: MeshInstance3D = _first_mesh(lite_prop)
	if lite != null:
		var mesh: ArrayMesh = (lite.mesh as ArrayMesh).duplicate()
		for s: int in mesh.get_surface_count():
			mesh.surface_set_material(s, lite.get_surface_override_material(s))
		var hull: ArrayMesh = null
		var full_prop: Node3D = _prop_for(path)
		var full: MeshInstance3D = _first_mesh(full_prop)
		if full != null:
			var st := SurfaceTool.new()
			var any := false
			for s: int in full.mesh.get_surface_count():
				var m: Material = full.mesh.surface_get_material(s)
				if m != null and String(m.resource_name).ends_with("_nl"):
					continue
				st.append_from(full.mesh, s, Transform3D.IDENTITY)
				any = true
			if any:
				hull = st.commit()
		_drop(full_prop)
		out = {"mesh": mesh, "hull": hull}
	_drop(lite_prop)
	_templates[path] = out
	return out


## A `bazaar_prop` for `path`, in the tree so its `_ready` loads and restyles the glb.
func _prop_for(path: String) -> Node3D:
	var prop: Node3D = PROP.new()
	prop.set(&"glb_path", path)
	add_child(prop)
	return prop


func _first_mesh(prop: Node3D) -> MeshInstance3D:
	for n: Node in prop.find_children("*", "MeshInstance3D", true, false):
		if n.name != InkHull.HULL_NAME:
			return n as MeshInstance3D
	return null


func _drop(prop: Node) -> void:
	remove_child(prop)
	prop.free()
