extends RefCounted
## #2295: the first wave starts however the player gets in (round 3: "the first enemy wave spawn is uncertain if
## player misses the certain trigger area"). Every arena of every level, entered where the old trigger box is not:
## along either side wall, over the box (grapple), and deep past it (dash). Never from the connector outside the
## entrance door, and not after a save restore cleared it.

const ARENA_SCRIPT := preload("res://levels/arena/arena.gd")
const SIDE_STEP_M := 1.6

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_arena_starts_from_entries_that_miss_the_trigger_box() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var checked: int = 0
	for level: int in range(1, 6):
		var lvl: Node = (load("res://levels/level%d/level_%d.tscn" % [level, level]) as PackedScene).instantiate()
		tree.root.add_child(lvl)
		await _ticks(tree, 3)
		var player := lvl.find_children("*", "Player", true, false)[0] as Player
		player.motion_locked = true
		var arenas: Array[Arena] = []
		for node: Node in lvl.find_children("*", "Node3D", true, false):
			if node is Arena:
				arenas.append(node as Arena)
		for arena: Arena in arenas:
			checked += 1
			await _check_arena(tree, "L%d %s" % [level, arena.resolved_arena_id()], arena, player)
			arena.prewarm_enabled = false
		tree.root.remove_child(lvl)
		lvl.free()
		await _ticks(tree, 2)
	if checked < 9:
		fail("expected at least 9 arenas in Levels 1-5, found %d" % checked)


func _check_arena(tree: SceneTree, label: String, arena: Arena, player: Player) -> void:
	var trigger := arena.get_node("TriggerVolume") as Area3D
	var shape := trigger.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var box: Vector3 = (shape.shape as BoxShape3D).size
	var centre: Vector3 = shape.global_position
	var floor_y: float = centre.y - box.y * 0.5
	var door: ArenaDoor = null
	for d: ArenaDoor in arena.get_doors():
		if not d.start_locked:
			door = d
	if door == null:
		fail("%s: no entrance door" % label)
		return
	var inward: Vector3 = door.global_basis.z
	inward.y = 0.0
	inward = inward.normalized()
	if (centre - door.global_position).dot(inward) < 0.0:
		inward = -inward
	var side: Vector3 = inward.cross(Vector3.UP)
	var half_side: float = absf(side.dot(shape.global_basis.x)) * box.x * 0.5 + absf(side.dot(shape.global_basis.z)) * box.z * 0.5
	var half_deep: float = absf(inward.dot(shape.global_basis.x)) * box.x * 0.5 + absf(inward.dot(shape.global_basis.z)) * box.z * 0.5
	var base := Vector3(centre.x, floor_y + 0.1, centre.z)

	# Outside: in the connector, right up to the door. Idle for half a second each.
	var door_at := Vector3(door.global_position.x, floor_y + 0.1, door.global_position.z)
	for back: float in [0.6, 3.0, 9.0]:
		await _stand(tree, player, door_at - inward * back)
		if arena.get_state() != Arena.State.IDLE:
			fail("%s: started from the connector, %.1f m outside the entrance" % [label, back])
			return
	# A clip through the zone for less than a moment does not count.
	var misses: Dictionary[String, Vector3] = {
		"along the left wall": base + side * (half_side + SIDE_STEP_M),
		"along the right wall": base - side * (half_side + SIDE_STEP_M),
		"over the box by grapple": base + Vector3.UP * (box.y + 2.0),
		"past the box by dash": base + inward * (half_deep + 2.0),
	}
	for how: String in misses:
		var at: Vector3 = misses[how]
		if _in_box(shape, box, at) or _in_box(shape, box, at + Vector3.UP * 1.8):
			fail("%s: test point '%s' is inside the old box" % [label, how])
			continue
		if not arena.is_inside_for_entry(at):
			fail("%s: entering %s does not count as inside (%s)" % [label, how, at])
	await _stand(tree, player, misses["along the left wall"])
	if arena.get_state() != Arena.State.ACTIVE:
		fail("%s: walking in along the wall did not start the fight" % label)
	elif arena.get_current_wave() > 1:
		fail("%s: started more than once (wave %d)" % [label, arena.get_current_wave()])


func test_a_restored_cleared_arena_stays_cleared_and_a_brief_clip_does_not_start() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var demo: Node3D = (load("res://levels/test/arena_demo.tscn") as PackedScene).instantiate()
	tree.root.add_child(demo)
	await _ticks(tree, 3)
	var arena := demo.get_node("Arena") as Arena
	var player := demo.find_children("*", "Player", true, false)[0] as Player
	player.motion_locked = true
	var beside := Vector3(7.0, 0.1, 0.0)  # behind the 7 m deep trigger box
	player.global_position = beside
	await _ticks(tree, 4)
	player.global_position = Vector3(0.0, 0.1, 30.0)
	await _ticks(tree, 30)
	if arena.get_state() != Arena.State.IDLE:
		fail("four ticks inside must not start the fight")
	arena.restore_cleared()
	await _stand(tree, player, beside)
	if arena.get_state() != Arena.State.CLEARED:
		fail("a restored cleared arena restarted")
	tree.root.remove_child(demo)
	demo.free()


func _stand(tree: SceneTree, player: Player, at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at
	await _ticks(tree, 30)


func _in_box(shape: CollisionShape3D, box: Vector3, at: Vector3) -> bool:
	var local: Vector3 = shape.global_transform.affine_inverse() * at
	return AABB(-box * 0.5, box).grow(0.45).has_point(local)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame
