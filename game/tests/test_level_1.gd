extends RefCounted
## Headless tests for the assembled Level 1 (#1509): onboarding -> Dry Cistern -> Windmill Basin -> Rigger's
## Gap -> Crusher Pit. Three arenas in order with one lockdown each, one of each stand-alone extra, solid floor
## and open joins along the route, the grapple on the gap's perch, and the exit emitting `level_completed` once.

const SCENE_PATH := "res://levels/level1/level_1.tscn"

var _failed: Array[String] = []
var _completed: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_assembled_level_has_single_player_sun_and_hud() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var players: int = _count_script(scene, load("res://player/player.gd"))
	if players != 1:
		fail("expected exactly one Player, got %d" % players)
	if _count_type(scene, "WorldEnvironment") != 1:
		fail("expected one WorldEnvironment, got %d" % _count_type(scene, "WorldEnvironment"))
	if _count_type(scene, "DirectionalLight3D") != 1:
		fail("expected one DirectionalLight3D, got %d" % _count_type(scene, "DirectionalLight3D"))
	for gone: String in ["Ridge", "Culvert", "ExitConnector"]:
		if scene.get_node_or_null(gone) != null:
			fail("%s should no longer be in Level 1" % gone)
	if _count_script(scene, load("res://audio/combat_music.gd")) != 1:
		fail("expected exactly one CombatMusic")
	for child_name: String in ["Onboarding", "A1DryCistern", "A2WindmillBasin", "RiggersGap", "CrusherPit", "LevelExit",
			"TraversalAmbience", "DeathScreen", "LevelClearScreen", "HUD", "Player", "PlayerSpawn"]:
		if scene.get_node_or_null(child_name) == null:
			fail("missing %s" % child_name)
	var player: Node3D = scene.get_node("Player") as Node3D
	var spawn: Node3D = scene.get_node("PlayerSpawn") as Node3D
	if player.global_position.distance_to(spawn.global_position) > 0.1:
		fail("player is not at PlayerSpawn: %s" % str(player.global_position))
	_cleanup(tree, scene)


const ARENA_PATHS: Array[String] = ["A1DryCistern/Arena", "A2WindmillBasin/Arena", "CrusherPit/Arena"]


func test_three_arenas_in_order_with_one_lockdown_each() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var arenas: Array = scene.find_children("*", "Node3D", true, false).filter(
			func(n: Node) -> bool: return n.get_script() == load("res://levels/arena/arena.gd"))
	var ids: Array = arenas.map(func(n: Node) -> StringName: return n.call("resolved_arena_id"))
	var want: Array = [&"l1_a1_dry_cistern", &"l1_a2_windmill_basin", &"l2_a1_crusher_pit"]
	if ids != want:
		fail("arenas %s, want %s" % [str(ids), str(want)])
	var last_z: float = INF
	for arena: Node3D in arenas:
		if arena.global_position.z >= last_z:
			fail("%s is not further along than the arena before it" % arena.get_path())
		last_z = arena.global_position.z
		var areas: Array = arena.find_children("*", "Area3D", false, false)
		if areas.size() != 1:
			fail("%s has %d lockdown areas, want 1" % [arena.get_path(), areas.size()])
	_cleanup(tree, scene)


func test_route_has_solid_floor_and_open_joins() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var gap: Node3D = scene.get_node("RiggersGap") as Node3D
	var pit: Node3D = scene.get_node("CrusherPit") as Node3D
	var route: Array[Vector3] = [
		Vector3(0, 0, -2), Vector3(0, 0, -100), Vector3(0, -3, -150), Vector3(0, -3, -153.5),
		Vector3(0, -3, -157), Vector3(0, -6.5, -180), Vector3(0, -6.5, -195), Vector3(0, -6.5, -199),
		Vector3(0, -6.5, -203), Vector3(0, -10, -221), Vector3(15, -10, -234.1),
		gap.to_global(Vector3(0, 0, -63)), gap.to_global(Vector3(0, 0, -64)), gap.to_global(Vector3(0, 0, -68)),
		gap.to_global(Vector3(0, 0, -110)), gap.to_global(Vector3(0, 0, -153)), gap.to_global(Vector3(0, 0, -158)),
		pit.to_global(Vector3(0, 3.5, 19)), pit.to_global(Vector3(0, 0, 0)), pit.to_global(Vector3(0, 0, -19)),
	]
	for p: Vector3 in route:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.5, 0)))
		if hit.is_empty():
			fail("no floor under route point %s" % str(p))
	# The doorways must be open at body height.
	for j: Array in [
		[Vector3(0, -1.8, -150), Vector3(0, -1.8, -159)],
		[Vector3(0, -5.3, -193), Vector3(0, -5.3, -203)],
		[gap.to_global(Vector3(0, 1.2, -58)), gap.to_global(Vector3(0, 1.2, -70))],
		[gap.to_global(Vector3(0, 1.2, -153)), gap.to_global(Vector3(0, 1.2, -163))],
	]:
		var hit2: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(j[0], j[1]))
		if not hit2.is_empty():
			fail("walled join between %s and %s: %s" % [str(j[0]), str(j[1]), str((hit2["collider"] as Node).get_path())])
	_cleanup(tree, scene)


func test_the_gap_hands_out_the_grapple_and_is_about_8_s_of_walking() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var unlocks: Node = player.get_node("ToolUnlocks")
	for tool_id: StringName in [&"grapple", &"volley", &"satchel"]:
		if bool(unlocks.call(&"is_unlocked", tool_id)):
			fail("a first run starts with %s" % tool_id)
	var pickup: Node3D = scene.get_node("RiggersGap/GrapplePickup") as Node3D
	player.global_position = pickup.global_position
	await _ticks(tree, 8)
	if not bool(unlocks.call(&"is_unlocked", &"grapple")):
		fail("the Rigger's Gap perch did not unlock the grapple")
	# Entry wall to exit wall, at run speed: "at most about 8 s" (the trench swing is faster than running).
	var gap: GDScript = load("res://levels/level1/level_1.gd")
	var seconds: float = (float(gap.GAP_ENTRY_Z) - float(gap.GAP_EXIT_Z)) / Tune.data.player_run_speed
	if seconds > 9.0:
		fail("the kept Rigger's Gap is %.1f s long" % seconds)
	var hooks: Array = scene.get_node("RiggersGap/GrapplePoints").get_children()
	if hooks.size() < 2:
		fail("the trench lost its grapple hooks")
	for hook: Node in hooks:
		var z: float = (hook as Node3D).position.z
		if z > float(gap.GAP_ENTRY_Z) or z < float(gap.GAP_EXIT_Z):
			fail("%s is outside the kept stretch" % hook.name)
	_cleanup(tree, scene)


func test_exit_gate_emits_level_completed_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	_completed.clear()
	var cb := func(level_id: StringName, time_sec: float) -> void: _completed.append([level_id, time_sec])
	Events.level_completed.connect(cb)

	var exit_gate: Area3D = scene.get_node("LevelExit") as Area3D
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D

	# Gate stays shut until all three arenas are cleared.
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	if not _completed.is_empty():
		fail("exit fired before the arenas were cleared")
	player.global_position = scene.get_node("PlayerSpawn").global_position
	await _ticks(tree, 4)

	for arena_path: String in ARENA_PATHS:
		var arena: Node = scene.get_node(arena_path)
		arena.call("start_arena", player)
		arena.call("_clear_arena")
		if not bool(arena.call("is_cleared")):
			fail("could not force-clear %s" % arena_path)
	await _ticks(tree, 20)

	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	player.global_position = scene.get_node("PlayerSpawn").global_position
	await _ticks(tree, 4)
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)

	if _completed.size() != 1:
		fail("expected exactly one level_completed, got %d" % _completed.size())
	else:
		if _completed[0][0] != &"level_1":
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
	Progress.shared().reset()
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
