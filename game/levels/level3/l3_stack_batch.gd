class_name L3StackBatch
extends Node3D
## #796: the surfaces are one multimesh per stack variant and `SURFACE_CHUNK_M` of street (6 for this piece);
## the outlines keep the shorter `CHUNK_M` chunks. `add_surface_batch` is shared with `l3_ink_merge.gd`, which
## batches the stack surfaces of the other Level 3 pieces.
## Batches the Shanty Overpass wall stacks (#1050). The scene still lists every stack as a `bazaar_prop` node
## (position, yaw and scale are the layout; `dress_walks.py` writes them), but 267 separate props cost ~6,700
## draw items. On `_ready` this node swaps them for one `MultiMeshInstance3D` per stack variant and 60 m
## chunk of the street (one draw per surface per chunk), using the `_lite` copy of each stack glb
## (`make_stack_lite.py` beside this file: same silhouette and colours, no ropes or posts, ~210 tris).
## Each chunk also gets one ink-outline multimesh that disappears past `HULL_RANGE_M`, like `InkHull`.

const CHUNK_M := 60.0
## Street length per surface batch: two cover a piece, so at most 3 variants x 2.
const SURFACE_CHUNK_M := 120.0
## How far a stack is still drawn (from the farthest member of its batch).
const VISIBILITY_M := 250.0
## Hull draw distance: InkHull's 35 m plus half a chunk, because the range is measured to the chunk, not each stack.
const HULL_RANGE_M := InkHull.RANGE_END_M + CHUNK_M * 0.5
const PROP := preload("res://art/env/level3/bazaar_prop.gd")

var _templates: Dictionary = {}


func _ready() -> void:
	var surfaces: Dictionary = {}
	var hulls: Dictionary = {}
	for c: Node in get_children():
		var path: String = String(c.get(&"glb_path")) if c is Node3D else ""
		if path.is_empty():
			continue
		var xf: Transform3D = (c as Node3D).transform
		_group(surfaces, path, surface_chunk(xf.origin.z), xf)
		_group(hulls, path, int(floor(-xf.origin.z / CHUNK_M)), xf)
		remove_child(c)
		c.free()
	for key: Array in _sorted_keys(surfaces):
		var tpl: Dictionary = _template(key[0])
		if not tpl.is_empty():
			add_surface_batch(self, "Batch_%s_%d" % [String(key[0]).get_file().get_basename(), key[1]],
					tpl["mesh"], surfaces[key], GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	for key: Array in _sorted_keys(hulls):
		var tpl: Dictionary = _template(key[0])
		if not tpl.is_empty() and tpl["hull"] != null:
			_add_hull("HullBatch_%s_%d" % [String(key[0]).get_file().get_basename(), key[1]], tpl["hull"], hulls[key])


static func surface_chunk(z: float) -> int:
	return maxi(0, int(floor(-z / SURFACE_CHUNK_M)))


static func _group(groups: Dictionary, path: String, chunk: int, xf: Transform3D) -> void:
	var key: Array = [path, chunk]
	if not groups.has(key):
		var list: Array[Transform3D] = []
		groups[key] = list
	(groups[key] as Array[Transform3D]).append(xf)


static func _sorted_keys(groups: Dictionary) -> Array:
	var keys: Array = groups.keys()
	keys.sort()
	return keys


## One draw per surface of `mesh` for all of `xforms` (in `parent` space).
static func add_surface_batch(parent: Node3D, batch_name: String, mesh: Mesh, xforms: Array[Transform3D],
		cast_shadow: GeometryInstance3D.ShadowCastingSetting) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	var box: AABB = xforms[0] * mesh.get_aabb()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		box = box.merge(xforms[i] * mesh.get_aabb())
	mm.custom_aabb = box
	var inst := MultiMeshInstance3D.new()
	inst.name = batch_name
	inst.multimesh = mm
	inst.cast_shadow = cast_shadow
	inst.set_meta(&"xforms", xforms)  # readable headless, where the multimesh buffer is not
	# The range is measured to the batch's centre, so add the box's half diagonal.
	inst.visibility_range_end = VISIBILITY_M + box.size.length() * 0.5
	parent.add_child(inst)


## The ink outline of one chunk, hidden past `HULL_RANGE_M`. In a holder so the node keeps the name `InkHull`.
func _add_hull(holder_name: String, mesh: Mesh, xforms: Array[Transform3D]) -> void:
	var hmm := MultiMesh.new()
	hmm.transform_format = MultiMesh.TRANSFORM_3D
	hmm.mesh = mesh
	hmm.instance_count = xforms.size()
	var box: AABB = xforms[0] * mesh.get_aabb()
	for i: int in xforms.size():
		hmm.set_instance_transform(i, xforms[i])
		box = box.merge(xforms[i] * mesh.get_aabb())
	hmm.custom_aabb = box
	var hull := MultiMeshInstance3D.new()
	hull.name = InkHull.HULL_NAME
	hull.multimesh = hmm
	hull.material_override = InkHull.ink_material(PROP.OUTLINE_GROW_M)
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.visibility_range_end = HULL_RANGE_M
	hull.visibility_range_end_margin = InkHull.RANGE_MARGIN_M
	hull.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var holder := Node3D.new()
	holder.name = holder_name
	holder.add_child(hull)
	add_child(holder)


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
