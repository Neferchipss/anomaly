extends RefCounted
## #796: Level 3's wall stacks are drawn as at most 6 MultiMesh batches per piece (plus their ink-outline
## multimeshes). The overpass gate's four landmark stacks and
## those in the breakable barricade stay single nodes. Each piece is compared with a copy of itself that has the batchers removed: same stack count,
## same transforms, same ray hits.

const PerfBudget := preload("res://tests/test_perf_budget.gd")
const PROP := preload("res://art/env/level3/bazaar_prop.gd")

const PIECES: Dictionary = {
	"res://levels/level3/l3_c3a_shanty_overpass.tscn": {"stacks": 271, "individual": 4},
	"res://levels/level3/l3_c3b_blast_breach.tscn": {"stacks": 201, "individual": 5},
	"res://levels/level3/l3_a1_slanted_bazaar.tscn": {"stacks": 35, "individual": 0},
	"res://levels/level3/l3_a2_overpass_plaza.tscn": {"stacks": 34, "individual": 0},
}
const MAX_BATCHES := 6
const SAMPLES := 20
const TOLERANCE_M := 0.001
const VISIBILITY_M := 250.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_each_piece_batches_its_stacks() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in PIECES:
		var want: Dictionary = PIECES[path]
		var id: String = path.get_file().get_basename()

		var reference: Node3D = await _load(tree, path, false)
		var expected: Array[Transform3D] = []
		for prop: Node3D in _stack_props(reference):
			expected.append(_mesh_of(prop).global_transform)
		var rays: Array = _ray_hits(reference, expected)
		var items_before: int = int(PerfBudget.measure_tree(reference)["draw_items"])
		await _drop(tree, reference)
		if expected.size() != int(want["stacks"]):
			fail("%s: the unbatched piece has %d stacks, expected %d" % [id, expected.size(), want["stacks"]])

		var piece: Node3D = await _load(tree, path, true)
		var batches: Array[MultiMeshInstance3D] = _batches(piece)
		var individual: Array = _stack_props(piece)
		var batched: Array[Transform3D] = []
		for b: MultiMeshInstance3D in batches:
			# The headless renderer keeps no multimesh transforms, so the batcher records what it set.
			var set_to: Array = b.get_meta(&"xforms", [])
			if set_to.size() != b.multimesh.instance_count:
				fail("%s/%s: %d instances but %d transforms" % [id, b.name, b.multimesh.instance_count, set_to.size()])
			for xf: Transform3D in set_to:
				batched.append(b.global_transform * xf)
			if b.visibility_range_end < VISIBILITY_M:
				fail("%s/%s: visibility range %.0f m, expected at least %.0f" % [id, b.name, b.visibility_range_end, VISIBILITY_M])
			if b.multimesh.custom_aabb.size == Vector3.ZERO:
				fail("%s/%s: no custom AABB" % [id, b.name])
		if batches.is_empty() or batches.size() > MAX_BATCHES:
			fail("%s: %d stack multimeshes, expected 1 to %d" % [id, batches.size(), MAX_BATCHES])
		if individual.size() != int(want["individual"]):
			fail("%s: %d stacks are still individual nodes, expected %d" % [id, individual.size(), want["individual"]])
		if batched.size() + individual.size() != int(want["stacks"]):
			fail("%s: %d batched + %d individual stacks, expected %d" % [id, batched.size(), individual.size(), want["stacks"]])
		for prop: Node3D in individual:
			batched.append(_mesh_of(prop).global_transform)
		var step: int = maxi(1, expected.size() / SAMPLES)
		for k: int in SAMPLES:
			var xf: Transform3D = expected[(k * step) % expected.size()]
			if not _has_transform(batched, xf):
				fail("%s: no stack within 1 mm of the one at %s" % [id, xf.origin])
		var rays_after: Array = _ray_hits(piece, expected)
		if str(rays_after) != str(rays):
			fail("%s: ray hits changed: %s -> %s" % [id, rays, rays_after])
		var items_after: int = int(PerfBudget.measure_tree(piece)["draw_items"])
		print("STACKS %s draw_items %d -> %d, %d stack multimeshes" % [id, items_before, items_after, batches.size()])

		var barricade: Node = piece.get_node_or_null(^"CrackedBarricade")
		if barricade != null:
			barricade.call(&"open")
			for prop: Node3D in individual:
				if prop.is_visible_in_tree():
					fail("%s/%s: still drawn after the barricade opened" % [id, prop.name])
		await _drop(tree, piece)


func test_assembled_level_batches_its_stacks() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree, "res://levels/level3/level_3.tscn", true)
	var batches: int = _batches(level).size()
	if batches == 0 or batches > MAX_BATCHES * PIECES.size():
		fail("level_3: %d stack multimeshes, expected 1 to %d" % [batches, MAX_BATCHES * PIECES.size()])
	if _stack_props(level).size() != 9:
		fail("level_3: %d individual stacks, expected the gate's 4 and the barricade's 5" % _stack_props(level).size())
	print("STACKS level_3 draw_items %d, %d stack multimeshes" % [int(PerfBudget.measure_tree(level)["draw_items"]), batches])
	await _drop(tree, level)


## `batched` false gives the piece as it would be without the two batchers: every stack its own node.
func _load(tree: SceneTree, path: String, batched: bool) -> Node3D:
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	if not batched:
		var merge: Node = scene.get_node_or_null(^"InkMerge")
		if merge != null:
			scene.remove_child(merge)
			merge.free()
		var wall: Node = scene.get_node_or_null(^"Dressing/WallStacks")
		if wall != null and wall.get_script() == load("res://levels/level3/l3_stack_batch.gd"):
			wall.set_script(null)
	tree.root.add_child(scene)
	for i: int in 3:
		await tree.physics_frame
		await tree.process_frame
	return scene


func _drop(tree: SceneTree, scene: Node) -> void:
	tree.root.remove_child(scene)
	scene.free()
	await tree.process_frame


func _stack_props(scene: Node) -> Array:
	return scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool:
		return n.get_script() == PROP and String(n.get(&"glb_path")).get_file().begins_with("l3_stack_"))


func _batches(scene: Node) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for n: Node in scene.find_children("Batch_l3_stack_*", "MultiMeshInstance3D", true, false):
		out.append(n as MultiMeshInstance3D)
	return out


func _mesh_of(prop: Node) -> MeshInstance3D:
	for n: Node in prop.find_children("*", "MeshInstance3D", true, false):
		if n.name != InkHull.HULL_NAME:
			return n as MeshInstance3D
	return null


func _has_transform(list: Array[Transform3D], want: Transform3D) -> bool:
	for xf: Transform3D in list:
		if xf.origin.distance_to(want.origin) <= TOLERANCE_M and xf.basis.x.distance_to(want.basis.x) <= TOLERANCE_M \
				and xf.basis.y.distance_to(want.basis.y) <= TOLERANCE_M and xf.basis.z.distance_to(want.basis.z) <= TOLERANCE_M:
			return true
	return false


## Rays from the street's centre line out to sampled stacks: what a shot or the grapple would hit.
func _ray_hits(scene: Node3D, stacks: Array[Transform3D]) -> Array:
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var out: Array = []
	var step: int = maxi(1, stacks.size() / SAMPLES)
	for k: int in SAMPLES:
		var to: Vector3 = stacks[(k * step) % stacks.size()].origin
		var from := Vector3(0.0, to.y + 1.0, to.z)
		var query := PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * 3.0)
		var hit: Dictionary = space.intersect_ray(query)
		out.append("miss" if hit.is_empty() else str((hit["position"] as Vector3).snappedf(0.01)))
	return out
