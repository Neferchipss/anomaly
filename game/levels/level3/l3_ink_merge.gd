class_name L3InkMerge
extends Node3D
## Fewer ink-outline draws in Level 3 (#1240), with the same lines on the same props. A child of a piece's root;
## it works on its siblings once their `_ready` has built the `InkHull` children (#793):
## 1. every `bazaar_prop` outline becomes ONE surface (a wall stack's hull was 12 draws, one per material;
##    the ink material is the same for all of them);
## 2. the wall stacks (`l3_stack_*`, static scenery) also share one outline `MultiMesh` per stack variant and
##    `CHUNK_M` cell on each side of the street. Only stacks are batched: other props can move or break, and a
##    batched outline would stay behind.
## 3. #796: the stacks' surfaces become one `MultiMesh` per variant and `L3StackBatch.SURFACE_CHUNK_M` of
##    street, and the stack nodes are freed. A stack under a body (the breakable barricade's crown) or in a
##    group is something gameplay touches: it stays its own node. A piece with an `L3StackBatch` (the Shanty
##    Overpass) has its wall stacks batched there; the four on its overpass gate keep their full, brighter
##    meshes as single nodes.

const PROP := preload("res://art/env/level3/bazaar_prop.gd")
const CHUNK_M := 24.0
const BATCHED_PREFIX := "l3_stack_"

static var _merged: Dictionary = {}


func _ready() -> void:
	_merge.call_deferred()


func _merge() -> void:
	var groups: Dictionary = {}
	var to_local_space: Transform3D = global_transform.affine_inverse()
	# Collect the props first: freeing a batched hull below would leave a dead entry in a list of all nodes.
	var props: Array = get_parent().find_children("*", "Node3D", true, false).filter(
			func(c: Node) -> bool: return c.get_script() == PROP)
	for n: Node in props:
		var stack: bool = String(n.get(&"glb_path")).get_file().begins_with(BATCHED_PREFIX)
		for h: Node in n.find_children(InkHull.HULL_NAME, "MultiMeshInstance3D", true, false):
			var hull := h as MultiMeshInstance3D
			var mesh: Mesh = _one_surface(hull.multimesh.mesh)
			if not stack:
				hull.multimesh.mesh = mesh
				continue
			var xf: Transform3D = to_local_space * hull.global_transform
			var cell := Vector3i((xf.origin / CHUNK_M).floor())
			cell.x = 0 if xf.origin.x < 0.0 else 1
			var key := "%d|%s" % [mesh.get_instance_id(), str(cell)]
			if not groups.has(key):
				groups[key] = {"mesh": mesh, "xf": [], "ink": hull.material_override}
			(groups[key]["xf"] as Array).append(xf)
			hull.get_parent().remove_child(hull)
			hull.free()
	var index: int = 0
	for key: String in groups:
		_add_batch(index, groups[key]["mesh"], groups[key]["xf"], groups[key]["ink"])
		index += 1
	if get_parent().get_node_or_null(^"Dressing/WallStacks") is not L3StackBatch:
		_batch_surfaces(props, to_local_space)


func _batch_surfaces(props: Array, to_local_space: Transform3D) -> void:
	var groups: Dictionary = {}
	for n: Node in props:
		var path: String = String(n.get(&"glb_path"))
		if not path.get_file().begins_with(BATCHED_PREFIX) or _is_interactive(n):
			continue
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or mi.name == InkHull.HULL_NAME:
				continue
			var xf: Transform3D = to_local_space * mi.global_transform
			var key: Array = [path, L3StackBatch.surface_chunk(xf.origin.z), mi.cast_shadow, mi.mesh.get_instance_id()]
			if not groups.has(key):
				var list: Array[Transform3D] = []
				groups[key] = {"mi": mi, "mesh": _painted(mi), "xf": list}
			(groups[key]["xf"] as Array[Transform3D]).append(xf)
		n.get_parent().remove_child(n)
		n.queue_free()
	var used: Dictionary = {}
	for key: Array in groups:
		var base: String = "Batch_%s_%d" % [String(key[0]).get_file().get_basename(), key[1]]
		used[base] = int(used.get(base, 0)) + 1
		L3StackBatch.add_surface_batch(self, base if used[base] == 1 else "%s_%d" % [base, used[base]],
				groups[key]["mesh"], groups[key]["xf"], key[2])


func _is_interactive(prop: Node) -> bool:
	if not prop.get_groups().is_empty():
		return true
	var up: Node = prop.get_parent()
	while up != null and up != get_parent():
		if up is CollisionObject3D:
			return true
		up = up.get_parent()
	return false


## The prop's mesh with the materials `bazaar_prop` put on the instance.
static func _painted(mi: MeshInstance3D) -> Mesh:
	var mesh := mi.mesh.duplicate() as ArrayMesh
	for s: int in mesh.get_surface_count():
		mesh.surface_set_material(s, mi.get_active_material(s))
	return mesh


## One outline for many stacks. Each batch sits in its own holder so the node keeps the name `InkHull`, which
## `test_perf_budget.gd` counts as an ink pass.
func _add_batch(index: int, mesh: Mesh, xforms: Array, ink: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	var box: AABB = (xforms[0] as Transform3D) * mesh.get_aabb()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		box = box.merge((xforms[i] as Transform3D) * mesh.get_aabb())
	# The visibility range is measured to the batch's centre, so add the farthest member's offset from it:
	# every stack still has its outline within InkHull.RANGE_END_M.
	var reach: float = 0.0
	for xf: Transform3D in xforms:
		reach = maxf(reach, box.get_center().distance_to(xf * mesh.get_aabb().get_center()))
	var hull := MultiMeshInstance3D.new()
	hull.name = InkHull.HULL_NAME
	hull.multimesh = mm
	hull.material_override = ink
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.visibility_range_end = InkHull.RANGE_END_M + reach
	hull.visibility_range_end_margin = InkHull.RANGE_MARGIN_M
	hull.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var holder := Node3D.new()
	holder.name = "StackInk%d" % index
	holder.add_child(hull)
	add_child(holder)


static func _one_surface(src: Mesh) -> Mesh:
	if src.get_surface_count() < 2:
		return src
	var id: int = src.get_instance_id()
	if not _merged.has(id):
		var st := SurfaceTool.new()
		for s: int in src.get_surface_count():
			st.append_from(src, s, Transform3D.IDENTITY)
		_merged[id] = st.commit()
	return _merged[id]
