extends RefCounted
## Headless test for Level 1's onboarding path (#1508): the floor is continuous from the spawn to
## the exit doorway, the wall to jump is exactly 1.1 m, and the Claws appear only after the targets.

const SCENE_PATH := "res://levels/level1/l1_onboarding.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_path_has_no_gaps_and_claws_follow_the_shooting_beat() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var scene: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(scene)
	for _i: int in range(6):
		await tree.physics_frame

	var spawn: Marker3D = scene.get_node_or_null("PlayerSpawn") as Marker3D
	var end: Marker3D = scene.get_node_or_null("End") as Marker3D
	if spawn == null or end == null:
		fail("missing PlayerSpawn or End")
		scene.queue_free()
		return

	# Walk the centre line spawn -> exit: a floor under every metre, no step bigger than 0.6 m
	# except the 1.1 m wall which must be exactly 1.1 m tall.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var z: float = spawn.global_position.z
	var prev_y: float = spawn.global_position.y
	var wall_rise: float = 0.0
	while z > end.global_position.z:
		var q := PhysicsRayQueryParameters3D.create(Vector3(0.65, prev_y + 1.4, z), Vector3(0.65, prev_y - 3.0, z))
		q.collision_mask = 1
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			fail("no floor at z=%.1f (fall-through)" % z)
			break
		var y: float = (hit["position"] as Vector3).y
		if y - prev_y > 0.6:
			wall_rise = maxf(wall_rise, y - prev_y)
		if y - prev_y < -1.15:
			fail("drop of %.2f m at z=%.1f onto %s" % [prev_y - y, z, str(hit["collider"])])
		prev_y = y
		z -= 0.25
	if absf(wall_rise - 1.1) > 0.05:
		fail("jump wall should be 1.1 m, got %.2f" % wall_rise)
	if absf(prev_y - end.global_position.y) > 0.5:
		fail("path ends at y=%.2f, End marker is y=%.2f" % [prev_y, end.global_position.y])

	# Claws only after the shooting beat.
	if not scene.get_claws().is_empty():
		fail("Claws exist before any target was shot")
	var shoot: Node = scene.get_node("Targets/Shoot")
	var reload: Node = scene.get_node("Targets/Reload")
	if shoot.get_child_count() != 3:
		fail("shooting beat should have 3 targets, has %d" % shoot.get_child_count())
	for t: Node in shoot.get_children():
		t.call(&"apply_damage", 10.0, scene)
	for _i: int in range(4):
		await tree.physics_frame
	if not bool(scene.call(&"shoot_beat_done")):
		fail("shoot beat should be done after 3 hits")
	if not scene.get_claws().is_empty():
		fail("Claws spawned before the reload bank was cleared")
	for t: Node in reload.get_children():
		t.call(&"apply_damage", 10.0, scene)
	for _i: int in range(6):
		await tree.physics_frame
	if scene.get_claws().size() != 3:
		fail("expected 3 Claws after the beats, got %d" % scene.get_claws().size())

	scene.queue_free()
	await tree.physics_frame
