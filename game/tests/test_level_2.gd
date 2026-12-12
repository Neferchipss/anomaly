extends RefCounted
## Headless tests for the assembled Level 2 (#432): one spawn and one of each stand-alone extra, the grapple
## locked until the Rigger's Gap pickup, solid floor along the whole route, and the exit gate emitting
## `Events.level_completed` once.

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
	for child_name: String in ["RiggersGap", "A1CrusherPit", "CableCatwalk", "A2HangingDerrick", "ExitRun",
			"TraversalAmbience", "DeathScreen", "LevelClearScreen", "HUD", "Player", "PlayerSpawn", "CombatMusic"]:
		if scene.get_node_or_null(child_name) == null:
			fail("missing %s" % child_name)
	var player: Node3D = scene.get_node("Player") as Node3D
	if player.global_position.distance_to(scene.get_node("PlayerSpawn").global_position) > 0.1:
		fail("player is not at PlayerSpawn")
	_cleanup(tree, scene)


func test_grapple_locked_until_rigger_pickup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var unlocks: Node = player.get_node("ToolUnlocks")
	if bool(unlocks.call(&"is_unlocked", &"grapple")):
		fail("grapple must be locked at spawn")
	var pickup: Node3D = scene.get_node("RiggersGap/GrapplePickup") as Node3D
	player.global_position = pickup.global_position + Vector3(0, -0.5, 0)
	await _ticks(tree, 8)
	if not bool(unlocks.call(&"is_unlocked", &"grapple")):
		fail("grapple not unlocked after the Rigger's Gap pickup")
	_cleanup(tree, scene)


func test_route_has_solid_floor_and_open_joints() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var a1: Node3D = scene.get_node("A1CrusherPit") as Node3D
	var cat: Node3D = scene.get_node("CableCatwalk") as Node3D
	var a2: Node3D = scene.get_node("A2HangingDerrick") as Node3D
	var run: Node3D = scene.get_node("ExitRun") as Node3D
	var route: Array[Vector3] = []
	# Rigger's Gap start yard and landing -> A1 alcove
	for z: float in [-2.0, -50.0, -100.0, -156.0, -190.0, -199.0, -203.0]:
		route.append(Vector3(0, 0, z))
	route.append(a1.to_global(Vector3(0, 0, 0)))
	for z: float in [-17.0, -19.0, -21.0]:
		route.append(a1.to_global(Vector3(0, 0, z)))
	for z: float in [-2.0, -10.0, -40.0]:
		route.append(cat.to_global(Vector3(0, 0, z)))
	# Catwalk deck -> landing -> A2 alcove -> A2 yard -> exit run
	for z: float in [-140.0, -172.0, -190.0]:
		route.append(cat.to_global(Vector3(0, 15.0, z)))
	route.append(cat.to_global(Vector3(8, 15.0, -196)))
	route.append(a2.to_global(Vector3(0, 3.5, 24)))
	route.append(a2.to_global(Vector3(0, 3.5, 20)))
	route.append(a2.to_global(Vector3(0, 0, 0)))
	for z: float in [-17.0, -20.0, -24.0]:
		route.append(a2.to_global(Vector3(0, 0, z)))
	route.append(run.to_global(Vector3(0, 0, -33)))
	for p: Vector3 in route:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.5, 0)))
		if hit.is_empty():
			fail("no floor under route point %s" % str(p))
	# Joints must be open at body height: a horizontal ray across the joint hits no closet wall.
	var joints: Array = [
		[Vector3(0, 1.0, -190.0), Vector3(0, 1.0, -214.0)],
		[a1.to_global(Vector3(0, 1.0, -16.5)), a1.to_global(Vector3(0, 1.0, -21.5))],
		[a1.to_global(Vector3(0, 1.0, -21.0)), cat.to_global(Vector3(0, 1.0, -20.0))],
		[cat.to_global(Vector3(9, 16.5, -196)), a2.to_global(Vector3(0, 5.0, 18.0))],
		[a2.to_global(Vector3(0, 1.0, -22.0)), run.to_global(Vector3(0, 1.0, -34.0))],
	]
	for j: Array in joints:
		var hit2: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(j[0], j[1]))
		if not hit2.is_empty():
			fail("walled joint between %s and %s: %s" % [str(j[0]), str(j[1]), str(hit2.get("position"))])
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

	var exit_gate: Area3D = scene.get_node("ExitRun/LevelExit") as Area3D
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	if not _completed.is_empty():
		fail("exit fired before the arenas were cleared")
	player.global_position = scene.get_node("PlayerSpawn").global_position
	await _ticks(tree, 4)

	for arena_path: String in ["A1CrusherPit/Arena", "A2HangingDerrick/Arena"]:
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
