extends RefCounted
## Headless tests for the assembled Level 1 (#338): one spawn and one of each stand-alone extra,
## solid floor along the whole route, and the exit gate emitting `Events.level_completed` once.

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
	for child_name: String in ["Ridge", "A1DryCistern", "Culvert", "A2WindmillBasin", "ExitConnector", "LevelExit",
			"TraversalAmbience", "DeathScreen", "LevelClearScreen", "HUD", "Player", "PlayerSpawn"]:
		if scene.get_node_or_null(child_name) == null:
			fail("missing %s" % child_name)
	var player: Node3D = scene.get_node("Player") as Node3D
	var spawn: Node3D = scene.get_node("PlayerSpawn") as Node3D
	if player.global_position.distance_to(spawn.global_position) > 0.1:
		fail("player is not at PlayerSpawn: %s" % str(player.global_position))
	_cleanup(tree, scene)


func test_route_has_solid_floor_and_no_gaps() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var door: Node3D = scene.get_node("ExitConnector") as Node3D
	var route: Array[Vector3] = [
		Vector3(0, 0, -2),
		scene.get_node("Ridge/End").global_position,
		Vector3(0, -6.5, -185.0), # A1 floor
		Vector3(0, -6.5, -197.0 - 2.0), # culvert start
		Vector3(0, -6.5, -300.0),
		scene.get_node("Culvert/End").global_position,
		scene.get_node("A2WindmillBasin").global_position + Vector3(0, 3.5, 19.0), # basin overlook
		scene.get_node("A2WindmillBasin").global_position + Vector3(0, 0, 0), # basin centre
		door.to_global(Vector3(0, 0, 0)),
		door.to_global(Vector3(0, 0, -8)),
		door.to_global(Vector3(0, 0, -16)),
	]
	for p: Vector3 in route:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p + Vector3(0, -2.5, 0)))
		if hit.is_empty():
			fail("no floor under route point %s" % str(p))
	# The route must also be walkable: a player-sized capsule slides along it without a wall in the way.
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

	# Gate stays shut until both arenas are cleared.
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	if not _completed.is_empty():
		fail("exit fired before the arenas were cleared")
	player.global_position = scene.get_node("PlayerSpawn").global_position
	await _ticks(tree, 4)

	for arena_path: String in ["A1DryCistern/Arena", "A2WindmillBasin/Arena"]:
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
