extends RefCounted
## Headless tests for the assembled Level 5 (#603): one spawn and one of each stand-alone extra, the Foundry
## clears and opens its exit, a walk along the whole route (Breach Intake -> Foundry -> Spine Catwalk -> boss hall
## entry) has floor under it and open joints, the hall is contained from the Foundry's catwalk rings, and
## `complete_level()` emits `level_completed(&"level_5", t)` once.

const SCENE_PATH := "res://levels/level5/level_5.tscn"

var _failed: Array[String] = []
var _completed: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_assembled_level_has_single_player_hud_and_screens() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	if _count_script(scene, load("res://player/player.gd")) != 1:
		fail("expected exactly one Player")
	if _count_type(scene, "WorldEnvironment") != 1:
		fail("expected one WorldEnvironment, got %d" % _count_type(scene, "WorldEnvironment"))
	var spawns: int = 0
	for n: Node in scene.find_children("PlayerSpawn", "Marker3D", true, false):
		spawns += 1
	if spawns != 1:
		fail("expected one PlayerSpawn, got %d" % spawns)
	for child_name: String in ["C5AIntake", "A1Foundry", "C5BCatwalk", "BossHall", "DeathScreen",
			"LevelClearScreen", "HUD", "Player", "PlayerSpawn"]:
		if scene.get_node_or_null(child_name) == null:
			fail("missing %s" % child_name)
	if scene.get_node_or_null("A1Foundry/Player") != null or scene.get_node_or_null("BossHall/Player") != null:
		fail("a piece kept its own Player")
	if not scene.get_node("C5BCatwalk").has_node("WakeTrigger") or not scene.get_node("C5BCatwalk").has_node("SkillTerminal") \
			or not scene.get_node("C5BCatwalk").has_node("SupplyCache"):
		fail("Spine Catwalk lost its WakeTrigger, SkillTerminal or SupplyCache")
	if scene.find_children("LevelExit", "Area3D", true, false).size() != 0:
		fail("Level 5 must not have a LevelExit")
	var player: Node3D = scene.get_node("Player") as Node3D
	if player.global_position.distance_to(scene.get_node("PlayerSpawn").global_position) > 0.1:
		fail("player is not at PlayerSpawn")
	_cleanup(tree, scene)


func test_foundry_clears_then_route_reaches_boss_hall_entry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var a1: Node3D = scene.get_node("A1Foundry") as Node3D
	var c5b: Node3D = scene.get_node("C5BCatwalk") as Node3D
	var boss: Node3D = scene.get_node("BossHall") as Node3D
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state

	# Force-clear the Foundry and open its exit.
	var arena: Node = a1.get_node("Arena")
	var exit_door: Node = a1.get_node("Arena/Doors/ExitDoor")
	arena.call("start_arena", player)
	arena.call("_clear_arena")
	if not bool(arena.call("is_cleared")):
		fail("could not force-clear the Foundry")
	await _ticks(tree, 90)
	if bool(exit_door.call("is_locked")):
		fail("Foundry exit did not open when the arena cleared")

	# The route, in order. Each entry: [point, check-floor].
	var route: Array[Vector3] = []
	for p: Vector3 in [Vector3(0, 0.05, -2), Vector3(0, -10, -120), Vector3(0, -16, -200), Vector3(0, -16, -222)]:
		route.append(p)
	route.append(a1.to_global(Vector3(0, 6, 27.5)))
	route.append(a1.to_global(Vector3(0, 6, 22.0)))
	route.append(a1.to_global(Vector3(0, 6, 16.25)))   # south outer ring
	route.append(a1.to_global(Vector3(-19.25, 6, 0)))  # west outer ring
	route.append(a1.to_global(Vector3(-15, 0, -14)))   # floor by the exit
	route.append(a1.to_global(Vector3(-15, 0, -23)))   # exit stub
	route.append(c5b.to_global(Vector3(0, 0, -2)))
	route.append(c5b.to_global(Vector3(0, 3.0, -60)))
	route.append(c5b.to_global(Vector3(0, 6.0, -106)))
	route.append(c5b.to_global(Vector3(0, 10.0, -154)))
	route.append(c5b.to_global(Vector3(0, 14.0, -200)))
	route.append(c5b.to_global(Vector3(0, 14.0, -222)))
	route.append(c5b.to_global(Vector3(0, 14.0, -240)))
	route.append(boss.to_global(Vector3(0, 6.5, 31.2)))
	for p: Vector3 in route:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -2.0, 0)))
		if hit.is_empty():
			fail("no floor under route point %s" % str(p))
	# Joints must be open at body height where the route crosses between pieces.
	var joints: Array = [
		[Vector3(0, -15, -222), a1.to_global(Vector3(0, 7, 27.5))],
		[a1.to_global(Vector3(-15, 1.0, -14)), c5b.to_global(Vector3(0, 1.0, -2))],
		[c5b.to_global(Vector3(0, 15.0, -222)), boss.to_global(Vector3(0, 7.5, 26.0))],
	]
	for j: Array in joints:
		var hit2: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(j[0], j[1]))
		if not hit2.is_empty():
			fail("walled joint between %s and %s: %s" % [str(j[0]), str(j[1]), str(hit2.get("position"))])

	# Teleport the whole route: the player must survive it (the catch floors are far below) and reach the hall.
	for p: Vector3 in route:
		player.global_position = p + Vector3(0, 0.1, 0)
		await _ticks(tree, 2)
	await _ticks(tree, 10)
	var end_spot: Vector3 = boss.to_global(Vector3(0, 6.5, 31.2))
	if player.global_position.distance_to(end_spot) > 3.0:
		fail("player is not at the boss hall door: %s vs %s" % [str(player.global_position), str(end_spot)])

	# The boss hall's entry shutter is open on the way in, and seals when the player crosses the trigger.
	var stage: BossHeartStage = boss as BossHeartStage
	if stage == null:
		fail("BossHall root is not BossHeartStage")
	else:
		if stage.get_entry_shutter().is_locked() or stage.is_fight_active():
			fail("boss hall entry shutter sealed before the player entered")
		player.global_position = (boss.get_node("FightTrigger") as Node3D).global_position
		await _ticks(tree, 8)
		if not stage.is_fight_active() or not stage.get_entry_shutter().is_locked():
			fail("crossing the boss trigger did not seal the entry shutter")
	_cleanup(tree, scene)


func test_contained_from_foundry_rings_and_route() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var a1: Node3D = scene.get_node("A1Foundry") as Node3D
	var c5b: Node3D = scene.get_node("C5BCatwalk") as Node3D
	var boss: Node3D = scene.get_node("BossHall") as Node3D
	var origins: Array[Vector3] = []
	for ring: Node in a1.find_children("*Ring*", "MeshInstance3D", true, false):
		origins.append((ring as Node3D).global_position + Vector3(0, 1.5, 0))
	if origins.size() < 8:
		fail("expected the Foundry's catwalk rings, found %d" % origins.size())
	origins.append(c5b.to_global(Vector3(0, 15.0, -200)))
	origins.append(c5b.to_global(Vector3(0, 7.0, -106)))
	origins.append(boss.to_global(Vector3(0, 7.5, 31.2)))
	origins.append(Vector3(0, 1.0, -100))
	origins.append(Vector3(0, -15, -210))
	var dirs: Array[Vector3] = []
	for i: int in range(8):
		var a: float = TAU * float(i) / 8.0
		dirs.append(Vector3(cos(a), 0, sin(a)))
	dirs.append(Vector3.UP)
	for o: Vector3 in origins:
		for d: Vector3 in dirs:
			var q := PhysicsRayQueryParameters3D.create(o, o + d * 400.0)
			if space.intersect_ray(q).is_empty():
				fail("ray escapes the level from %s toward %s" % [str(o), str(d)])
				break
	_cleanup(tree, scene)


func test_complete_level_emits_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	_completed.clear()
	var cb := func(level_id: StringName, time_sec: float) -> void: _completed.append([level_id, time_sec])
	Events.level_completed.connect(cb)
	await _ticks(tree, 4)
	if not scene.has_method(&"complete_level"):
		fail("level_5.gd has no complete_level()")
	else:
		if not bool(scene.call(&"complete_level")):
			fail("first complete_level() should report it emitted")
		await _ticks(tree, 2)
		if bool(scene.call(&"complete_level")):
			fail("second complete_level() should be ignored")
		await _ticks(tree, 2)
		if _completed.size() != 1:
			fail("expected exactly one level_completed, got %d" % _completed.size())
		else:
			if _completed[0][0] != &"level_5":
				fail("wrong level id: %s" % str(_completed[0][0]))
			if float(_completed[0][1]) <= 0.0:
				fail("time_sec must be > 0, got %f" % float(_completed[0][1]))
	Events.level_completed.disconnect(cb)
	_cleanup(tree, scene)


func _count_script(node: Node, script: Script) -> int:
	var n: int = 1 if node.get_script() == script else 0
	for c: Node in node.get_children():
		n += _count_script(c, script)
	return n


func _count_type(node: Node, type_name: String) -> int:
	var n: int = 1 if node.is_class(type_name) else 0
	for c: Node in node.get_children():
		n += _count_type(c, type_name)
	return n


func _load_scene(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 4)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
