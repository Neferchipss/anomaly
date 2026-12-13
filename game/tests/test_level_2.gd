extends RefCounted
## Headless tests for the assembled Level 2 (#1510): Hanging Derrick -> Slanted Bazaar -> Overpass Plaza in
## order with one lockdown each, one of each stand-alone extra, volley then satchel on the two joins, solid
## floor and open doorways along the route, and the exit gate emitting `Events.level_completed` once.

const SCENE_PATH := "res://levels/level2/level_2.tscn"

var _failed: Array[String] = []
var _completed: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_assembled_level_has_single_player_sun_hud_wreck_and_music() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	if _count_script(scene, load("res://player/player.gd")) != 1:
		fail("expected exactly one Player")
	if _count_type(scene, "WorldEnvironment") != 1:
		fail("expected one WorldEnvironment, got %d" % _count_type(scene, "WorldEnvironment"))
	if _count_type(scene, "DirectionalLight3D") != 1:
		fail("expected one DirectionalLight3D, got %d" % _count_type(scene, "DirectionalLight3D"))
	if _count_script(scene, load("res://audio/combat_music.gd")) != 1:
		fail("expected exactly one CombatMusic")
	var wrecks: int = 0
	for n: Node in scene.find_children("Wreck*", "Node3D", true, false):
		if n.name == &"WreckLandmark" or n.name == &"WreckSilhouette":
			wrecks += 1
	if wrecks != 1:
		fail("expected one wreck backdrop, got %d" % wrecks)
	for gone: String in ["RiggersGap", "A1CrusherPit", "CableCatwalk"]:
		if scene.get_node_or_null(gone) != null:
			fail("%s should no longer be in Level 2" % gone)
	for child_name: String in ["A2HangingDerrick", "A1SlantedBazaar", "A2OverpassPlaza", "ExitCorridor",
			"TraversalAmbience", "DeathScreen", "LevelClearScreen", "HUD", "Player", "PlayerSpawn", "CombatMusic"]:
		if scene.get_node_or_null(child_name) == null:
			fail("missing %s" % child_name)
	var player: Node3D = scene.get_node("Player") as Node3D
	if player.global_position.distance_to(scene.get_node("PlayerSpawn").global_position) > 0.1:
		fail("player is not at PlayerSpawn")
	_cleanup(tree, scene)


const ARENA_PATHS: Array[String] = ["A2HangingDerrick/Arena", "A1SlantedBazaar/Arena", "A2OverpassPlaza/Arena"]


func test_three_arenas_in_order_with_one_lockdown_each() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var arenas: Array = scene.find_children("*", "Node3D", true, false).filter(
			func(n: Node) -> bool: return n.get_script() == load("res://levels/arena/arena.gd"))
	var ids: Array = arenas.map(func(n: Node) -> StringName: return n.call("resolved_arena_id"))
	var want: Array = [&"l2_a2_hanging_derrick", &"l3_a1_slanted_bazaar", &"l3_a2_overpass_plaza"]
	if ids != want:
		fail("arenas %s, want %s" % [str(ids), str(want)])
	var last_z: float = INF
	for arena: Node3D in arenas:
		var z: float = arena.global_position.z
		if z >= last_z:
			fail("%s is not further along than the arena before it" % arena.get_path())
		last_z = z
		var areas: Array = arena.find_children("*", "Area3D", false, false)
		if areas.size() != 1:
			fail("%s has %d lockdown areas, want 1" % [arena.get_path(), areas.size()])
	_cleanup(tree, scene)


func test_volley_then_satchel_arrive_on_the_joins() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var unlocks: Node = player.get_node("ToolUnlocks")
	for tool_id: StringName in [&"grapple", &"volley", &"satchel"]:
		if bool(unlocks.call(&"is_unlocked", tool_id)) != (tool_id == &"grapple"):
			fail("wrong start kit: %s" % tool_id)
	for pair: Array in [["VolleyPickup", &"volley"], ["SatchelPickup", &"satchel"]]:
		player.global_position = (scene.get_node(pair[0]) as Node3D).global_position
		await _ticks(tree, 8)
		if not bool(unlocks.call(&"is_unlocked", pair[1])):
			fail("%s did not unlock %s" % pair)
	_cleanup(tree, scene)


func test_route_has_solid_floor_and_open_joints() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# Derrick alcove -> yard -> join -> Bazaar alcove -> street -> join -> Plaza alcove -> yard -> exit
	var route: Array[Vector3] = [
		Vector3(0, 3.5, 21), Vector3(0, 0, 8), Vector3(0, 0, -20), Vector3(0, 0, -23.8),
		Vector3(0, 0.1, -25.0), Vector3(0, 0.1, -28.0),
		Vector3(0, -5.63, -77.2), Vector3(0, -5.75, -79.8), Vector3(0, -5.77, -80.6), Vector3(0, -5.77, -86.0),
		Vector3(8, -9.27, -126.0), Vector3(8, -9.27, -133.0), Vector3(8, -9.27, -144.0),
	]
	for p: Vector3 in route:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.5, 0)))
		if hit.is_empty():
			fail("no floor under route point %s" % str(p))
	# The doorways must be open at body height.
	for j: Array in [
		[Vector3(0, 1.0, -20.0), Vector3(0, 1.0, -26.0)],
		[Vector3(0, -4.4, -77.0), Vector3(0, -4.4, -84.0)],
		[Vector3(8, -8.2, -127.0), Vector3(8, -8.2, -142.0)],
	]:
		var query := PhysicsRayQueryParameters3D.create(j[0], j[1])
		var hit2: Dictionary = space.intersect_ray(query)
		if not hit2.is_empty():
			fail("walled join between %s and %s: %s at %s" % [str(j[0]), str(j[1]), str((hit2["collider"] as Node).get_path()), str(hit2["position"])])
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
	var hook: Node = scene.get_node("A2HangingDerrick/GrapplePoints/Grapple_ExitGate")
	if not bool(hook.get("enabled")):
		fail("exit hook did not enable on arena_cleared")

	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	player.global_position = scene.get_node("PlayerSpawn").global_position
	await _ticks(tree, 4)
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)

	if _completed.size() != 1:
		fail("expected exactly one level_completed, got %d" % _completed.size())
	else:
		if _completed[0][0] != &"level_2":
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
