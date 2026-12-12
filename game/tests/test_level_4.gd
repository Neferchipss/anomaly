extends RefCounted
## Headless tests for the assembled Level 4 (#602): one of each stand-alone extra with the spawn in the Trench,
## solid floor and open joints along the whole route, walls all round it, locked arenas that restart on death,
## and the exit gate emitting `Events.level_completed` once after both arenas are cleared.

const SCENE_PATH := "res://levels/level4/level_4.tscn"
const ARENAS: Array[String] = ["A1CheckpointRampart/Arena", "A2KillingYard/Arena"]

var _failed: Array[String] = []
var _completed: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_one_of_each_extra_and_spawn_in_the_trench() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var counts: Dictionary = {
		"players": _count_script(scene, load("res://player/player.gd")),
		"suns": _count_type(scene, "DirectionalLight3D"),
		"environments": _count_type(scene, "WorldEnvironment"),
		"music": _count_script(scene, load("res://audio/combat_music.gd")),
		"wrecks": _count_script(scene, load("res://art/props/wreck_backdrop/wreck_backdrop.gd")),
	}
	for key: String in counts:
		if counts[key] != 1:
			fail("expected exactly one of %s, got %d" % [key, counts[key]])
	for name_: String in ["WreckSilhouette", "A1Placeholder", "Yard"]:
		if not scene.find_children(name_, "Node3D", true, false).is_empty():
			fail("stand-alone piece '%s' is still in the level" % name_)
	for child_name: String in ["DeathScreen", "LevelClearScreen", "HUD", "Player", "PlayerSpawn"]:
		if scene.get_node_or_null(child_name) == null:
			fail("missing %s" % child_name)
	var spawn: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position
	if (scene.get_node("Player") as Node3D).global_position.distance_to(spawn) > 0.3:
		fail("player is not at PlayerSpawn")
	var trench: Node3D = scene.get_node("C4APerimeterTrench") as Node3D
	if spawn.distance_to((trench.get_node("Start") as Node3D).global_position) > 3.0:
		fail("spawn is not at the start of the Perimeter Trench")
	_cleanup(tree, scene)


func test_route_has_floor_open_joints_and_walls_all_round() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var c4a: Node3D = scene.get_node("C4APerimeterTrench") as Node3D
	var a1: Node3D = scene.get_node("A1CheckpointRampart") as Node3D
	var c4b: Node3D = scene.get_node("C4BArmoryGallery") as Node3D
	var a2: Node3D = scene.get_node("A2KillingYard") as Node3D
	# Joints, walked in 0.5 m steps: floor underfoot, no step the player cannot take, nothing in the way.
	var joints: Array = [
		[c4a.to_global(Vector3(0, 3.84, -224)), a1.to_global(Vector3(0, 3.5, 15))],
		[a1.to_global(Vector3(0, 0, -11)), c4b.to_global(Vector3(0, 0, -4))],
		[c4b.to_global(Vector3(-30, 0, -178)), a2.to_global(Vector3(0, 3.5, 27))],
		[a2.to_global(Vector3(-6, 0, -22)), a2.to_global(Vector3(-6, 0, -40))],
	]
	# The A1 exit shutter is meant to be shut until the arena clears; open it for this walk.
	for arena_path: String in ARENAS:
		for door: Node in scene.get_node(arena_path).call(&"get_doors"):
			door.call(&"unlock", true)
	await _ticks(tree, 4)
	for j: Array in joints:
		var from: Vector3 = j[0]
		var to: Vector3 = j[1]
		var steps: int = int(from.distance_to(to) / 0.5) + 1
		for i: int in range(steps + 1):
			var p: Vector3 = from.lerp(to, float(i) / float(steps))
			var floor_hit: Dictionary = _ray(space, p + Vector3(0, 1.0, 0), p + Vector3(0, -1.0, 0))
			if floor_hit.is_empty() or absf((floor_hit.position as Vector3).y - p.y) > 0.2:
				fail("gap or step in the floor at %s" % str(p))
				break
		var wall: Dictionary = _ray(space, from + Vector3(0, 1.0, 0), to + Vector3(0, 1.0, 0))
		if not wall.is_empty():
			fail("walled joint between %s and %s: %s" % [str(from), str(to), str(wall.position)])
	# Containment: from points along the route every horizontal direction ends on something solid.
	var points: Array[Vector3] = [(scene.get_node("PlayerSpawn") as Node3D).global_position]
	for piece: Node3D in [c4a, c4b]:
		for mark: Node in piece.get_node("PathWaypoints").get_children():
			# The gallery's chute waypoint is on the deck edge; the rest are open floor.
			points.append((mark as Node3D).global_position)
	for j: Array in joints:
		points.append((j[0] as Vector3).lerp(j[1], 0.5))
	for p: Vector3 in points:
		for height: float in [0.5, 1.7]:
			for k: int in range(16):
				var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(k) / 16.0)
				var from: Vector3 = p + Vector3(0, height, 0)
				if _ray(space, from, from + dir * 600.0).is_empty():
					fail("nothing solid from %s towards %s" % [str(from), str(dir)])
	_cleanup(tree, scene)


func test_arenas_lock_and_death_restarts_only_the_current_one() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var player: Node3D = scene.get_node("Player") as Node3D
	var a1: Node = scene.get_node(ARENAS[0])
	var a2: Node = scene.get_node(ARENAS[1])
	a1.call(&"start_arena", player)
	a1.call(&"_clear_arena")
	a2.call(&"start_arena", player)
	await _ticks(tree, 40)
	var locked: int = 0
	for door: Node in a2.call(&"get_doors"):
		if door.call(&"is_locked"):
			locked += 1
	if locked == 0:
		fail("the Killing Yard did not lock")
	Events.player_respawned.emit()
	await _ticks(tree, 4)
	if not bool(a1.call(&"is_cleared")):
		fail("dying in the yard reset the cleared rampart")
	if not bool(a2.call(&"is_active")) or int(a2.call(&"get_current_wave")) != 1:
		fail("the yard did not restart at wave 1")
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
	var away: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	if not _completed.is_empty():
		fail("exit fired before the arenas were cleared")
	player.global_position = away
	await _ticks(tree, 4)
	for arena_path: String in ARENAS:
		var arena: Node = scene.get_node(arena_path)
		arena.call(&"start_arena", player)
		arena.call(&"_clear_arena")
		if not bool(arena.call(&"is_cleared")):
			fail("could not force-clear %s" % arena_path)
	await _ticks(tree, 20)
	for i: int in range(2):
		player.global_position = exit_gate.global_position
		await _ticks(tree, 6)
		player.global_position = away
		await _ticks(tree, 4)
	if _completed.size() != 1:
		fail("expected exactly one level_completed, got %d" % _completed.size())
	elif _completed[0][0] != &"level_4" or float(_completed[0][1]) <= 0.0:
		fail("wrong level_completed payload: %s" % str(_completed[0]))
	Events.level_completed.disconnect(cb)
	tree.paused = false
	_cleanup(tree, scene)


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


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
	await _ticks(tree, 6)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
