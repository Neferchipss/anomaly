extends RefCounted
## Headless test for Level 1's onboarding path (#1508): the real Player runs from the spawn through
## the exit doorway (jumping the 1.1 m wall), the reload beat needs more than one pistol magazine,
## and the Claws come one at a time, only after the targets.

const SCENE_PATH := "res://levels/level1/l1_onboarding.tscn"
## Dry Cistern's entry arch (`l1_a1_dry_cistern.tscn` EntryFrame*): opening, and how far beyond the spawn.
const DOOR_WIDTH_M := 3.6
const DOOR_HEIGHT_M := 3.2
const DOOR_PAST_END_M := 3.0
## Beside the middle dummy and inside the reload bank's centre lane.
const WALK_X := 1.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_piece(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return null
	var scene: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(scene)
	for _i: int in range(6):
		await tree.physics_frame
	return scene


func test_player_runs_from_spawn_through_the_exit_door() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_piece(tree)
	if scene == null:
		return
	var player := scene.get_node("Player") as CharacterBody3D
	var end := scene.get_node("End") as Marker3D
	var wall := scene.get_node("Geometry/JumpWall") as StaticBody3D
	var box := (wall.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	if absf(box.size.y - 1.1) > 0.01:
		fail("jump wall should be 1.1 m, is %.2f" % box.size.y)

	# #2290: the parry gate is opened here (parried in test_tutorial_hall.gd)
	scene.get_node("ParryTrainer").call(&"open_now")
	player.global_position.x = WALK_X
	var target_z: float = end.global_position.z - DOOR_PAST_END_M - 2.0
	var lowest: float = 0.0
	var jumped: bool = false
	Input.action_press(&"move_forward")
	for _i: int in range(1500):
		await tree.physics_frame
		var z: float = player.global_position.z
		lowest = minf(lowest, player.global_position.y)
		if not jumped and z < wall.global_position.z + 3.0 and player.is_on_floor():
			Input.action_press(&"jump")
			jumped = true
		elif jumped and z < wall.global_position.z - 1.0:
			Input.action_release(&"jump")
		if z < target_z:
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")

	if player.global_position.z >= target_z:
		fail("player stopped at %s, never got past the exit door (z < %.1f)" % [player.global_position, target_z])
	if lowest < end.global_position.y - 0.5:
		fail("player fell through: lowest y %.2f" % lowest)

	# The opening is Dry Cistern's entry arch, at the same place relative to the join point.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var mid := Vector3(0.0, end.global_position.y + 1.6, end.global_position.z - DOOR_PAST_END_M)
	var width: float = _clear(space, mid, Vector3.LEFT) + _clear(space, mid, Vector3.RIGHT)
	var height: float = 1.6 + _clear(space, mid, Vector3.UP)
	if absf(width - DOOR_WIDTH_M) > 0.05:
		fail("door width %.2f m, want %.2f" % [width, DOOR_WIDTH_M])
	if absf(height - DOOR_HEIGHT_M) > 0.05:
		fail("door height %.2f m, want %.2f" % [height, DOOR_HEIGHT_M])

	scene.queue_free()
	await tree.physics_frame


func test_side_walls_close_the_whole_path() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_piece(tree)
	if scene == null:
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var z: float = (scene.get_node("Start") as Marker3D).global_position.z
	var last_z: float = (scene.get_node("End") as Marker3D).global_position.z
	var open_at: Array[String] = []
	while z >= last_z:
		var down := PhysicsRayQueryParameters3D.create(Vector3(5.5, 10.0, z), Vector3(5.5, -10.0, z))
		down.collision_mask = 1
		var floor_hit: Dictionary = space.intersect_ray(down)
		if floor_hit.is_empty():
			fail("no floor at z %.1f" % z)
			break
		# from just inside each wall, half a metre over the floor (or the jump wall's top)
		var y: float = (floor_hit["position"] as Vector3).y + 0.5
		for side: float in [-1.0, 1.0]:
			var from := Vector3(5.5 * side, y, z)
			if _clear(space, from, Vector3(side, 0.0, 0.0)) > 0.6:
				open_at.append("%s z %.1f" % ["W" if side < 0.0 else "E", z])
		z -= 0.5
	if not open_at.is_empty():
		fail("path open to the side at: %s" % ", ".join(open_at))

	scene.queue_free()
	await tree.physics_frame


func test_reload_beat_then_claws_one_at_a_time() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_piece(tree)
	if scene == null:
		return
	var shoot: Node = scene.get_node("Targets/Shoot")
	var reload: Node = scene.get_node("Targets/Reload")
	if shoot.get_child_count() != 3:
		fail("shooting beat should have 3 targets, has %d" % shoot.get_child_count())
	# captured now: broken props add their debris to this node
	var bank: Array[Node] = reload.get_children()
	var needed: int = shoot.get_child_count() + bank.size()
	if needed <= Tune.data.pistol_mag_size:
		fail("%d targets fit in one %d-round magazine: no reload" % [needed, Tune.data.pistol_mag_size])

	if not scene.get_claws().is_empty():
		fail("Claws exist before any target was shot")
	# #2290: the gate with the held Claw is opened here (parried in test_tutorial_hall.gd)
	scene.get_node("ParryTrainer").call(&"open_now")
	# targets break on their second body hit
	for _shot: int in 2:
		for t: Node in shoot.get_children():
			t.call(&"apply_damage", 10.0, scene)
		await tree.physics_frame
		await tree.physics_frame
	for _i: int in range(4):
		await tree.physics_frame
	if not bool(scene.call(&"shoot_beat_done")):
		fail("shoot beat should be done after 3 hits")
	for i: int in range(bank.size() - 1):
		bank[i].call(&"apply_damage", 10.0, scene)
	for _i: int in range(4):
		await tree.physics_frame
	if not scene.get_claws().is_empty():
		fail("Claws spawned with a reload target still standing")
	bank[bank.size() - 1].call(&"apply_damage", 10.0, scene)

	for n: int in range(1, 4):
		for _i: int in range(6):
			await tree.physics_frame
		var claws: Array = scene.get_claws()
		if claws.size() != n:
			fail("expected Claw %d alone, %d have spawned" % [n, claws.size()])
			break
		claws[n - 1].call(&"apply_damage", 1.0e9, scene)
	for _i: int in range(6):
		await tree.physics_frame
	if scene.get_claws().size() != 3:
		fail("expected 3 Claws in total, got %d" % scene.get_claws().size())

	scene.queue_free()
	await tree.physics_frame


func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 10.0)
	q.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(q)
	return from.distance_to(hit["position"]) if not hit.is_empty() else 10.0
