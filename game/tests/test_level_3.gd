extends RefCounted
## Headless tests for the assembled Level 3 (#433): the scene loads with one of each stand-alone extra, volley and
## satchel are locked at spawn and unlock at their pickups, the route has floor under it from the Overpass to the
## exit, and the exit gate emits `Events.level_completed(&"level_3", t)` once after both arenas are cleared.

const SCENE_PATH := "res://levels/level3/level_3.tscn"

var _failed: Array[String] = []
var _completed: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_loads_with_single_player_sun_and_wreck() -> void:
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
	for child_name: String in ["ShantyOverpass", "A1SlantedBazaar", "BlastBreach", "A2OverpassPlaza", "LevelExit",
			"TraversalAmbience", "DeathScreen", "LevelClearScreen", "HUD", "Player", "PlayerSpawn", "CombatMusic"]:
		if scene.get_node_or_null(child_name) == null:
			fail("missing %s" % child_name)
	for gone: String in ["ShantyOverpass/PlayerSpawn", "A1SlantedBazaar/PlayerSpawn", "BlastBreach/PlayerSpawn",
			"A2OverpassPlaza/PlayerSpawn", "BlastBreach/A2Frame", "BlastBreach/Geometry/Story/PlazaBrutePlaceholder",
			"BlastBreach/Geometry/Floors/PlazaFloorBelow", "BlastBreach/Geometry/Backdrop/WreckSilhouette",
			"A2OverpassPlaza/Geometry/WreckLandmark", "A1SlantedBazaar/WreckBackdrop"]:
		if scene.get_node_or_null(gone) != null:
			fail("%s should have been stripped" % gone)
	if scene.get_node_or_null("ShantyOverpass/Geometry/Backdrop/WreckSilhouette") == null:
		fail("the one wreck (Shanty silhouette) is missing")
	var music: int = _count_script(scene, load("res://audio/combat_music.gd"))
	if music != 1:
		fail("expected one CombatMusic, got %d" % music)
	var player: Node3D = scene.get_node("Player") as Node3D
	var spawn: Node3D = scene.get_node("PlayerSpawn") as Node3D
	if player.global_position.distance_to(spawn.global_position) > 0.1:
		fail("player is not at PlayerSpawn: %s" % str(player.global_position))
	for arena_path: String in ["A1SlantedBazaar/Arena", "A2OverpassPlaza/Arena"]:
		if scene.get_node_or_null(arena_path) == null or not scene.get_node(arena_path).has_method("start_arena"):
			fail("%s is not a working Arena" % arena_path)
	_cleanup(tree, scene)


func test_tools_locked_at_spawn_and_unlocked_by_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var unlocks: Node = player.get_node("ToolUnlocks")
	if not unlocks.call(&"is_unlocked", &"grapple"):
		fail("grapple should be owned at spawn")
	if unlocks.call(&"is_unlocked", &"volley"):
		fail("volley should be locked at spawn")
	if unlocks.call(&"is_unlocked", &"satchel"):
		fail("satchel should be locked at spawn")
	var volley: Node3D = scene.get_node("ShantyOverpass/VolleyPickup") as Node3D
	player.global_position = volley.global_position
	player.velocity = Vector3.ZERO
	await _ticks(tree, 12)
	if not unlocks.call(&"is_unlocked", &"volley"):
		fail("touching the crate did not unlock the volley")
	if unlocks.call(&"is_unlocked", &"satchel"):
		fail("satchel unlocked before its pickup")
	# Stepping into the Breach hands over its entry kit (grapple + volley), still no satchel.
	var entry: Node3D = scene.get_node("BreachEntry") as Node3D
	player.global_position = entry.global_position
	await _ticks(tree, 12)
	if not unlocks.call(&"is_unlocked", &"volley") or unlocks.call(&"is_unlocked", &"satchel"):
		fail("Breach entry kit should be grapple + volley only")
	var satchel: Node3D = scene.get_node("BlastBreach/SatchelPickup") as Node3D
	player.global_position = satchel.global_position
	player.velocity = Vector3.ZERO
	await _ticks(tree, 12)
	if not unlocks.call(&"is_unlocked", &"satchel"):
		fail("touching the bandolier did not unlock the satchel")
	_cleanup(tree, scene)


func test_route_has_solid_floor_to_the_exit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var a1: Node3D = scene.get_node("A1SlantedBazaar") as Node3D
	var breach: Node3D = scene.get_node("BlastBreach") as Node3D
	var a2: Node3D = scene.get_node("A2OverpassPlaza") as Node3D
	var route: Array[Vector3] = [
		Vector3(0, 0, -2),
		Vector3(0, 5.0, -112), # crate pinch (StubDeck top)
		scene.get_node("ShantyOverpass/End").global_position,
		a1.to_global(Vector3(0, 4.7, 25.0)), # A1 alcove
		a1.to_global(Vector3(0, 0, 0)), # street
		a1.to_global(Vector3(0, -1.0, -25.0)), # exit corridor
		breach.to_global(Vector3(0, 0, 1.0)), # breach yard
		breach.to_global(Vector3(0, 0, -100.0)),
		breach.to_global(Vector3(0, 4.0, -215.0)), # overlook deck
		a2.to_global(Vector3(0, 3.6, 22.8)), # plaza alcove
		a2.to_global(Vector3(0, 0, 0)), # plaza floor
		a2.to_global(Vector3(8, 0, -22.6)), # exit stub
		Vector3(8, -5.37, -578), # exit corridor
	]
	for p: Vector3 in route:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p + Vector3(0, -2.5, 0)))
		if hit.is_empty():
			fail("no floor under route point %s" % str(p))
	# Each join is open: a ray along the route at head height must not hit a wall between the pieces.
	var joins: Array[Array] = [
		[Vector3(0, 1.0, -226.0), Vector3(0, 1.0, -240.0)], # Shanty -> A1 alcove
		[a1.to_global(Vector3(0, -0.2, -24.0)), breach.to_global(Vector3(0, 1.2, -4.0))], # corridor -> Breach
		[breach.to_global(Vector3(0, 4.9, -222.0)), a2.to_global(Vector3(0, 4.6, 18.0))], # deck -> plaza alcove
		[a2.to_global(Vector3(8, 1.0, -17.0)), Vector3(8, -4.0, -580)], # exit stub -> exit corridor
	]
	for pair: Array in joins:
		var seg: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0], pair[1]))
		# Arena doors are closed at start (they open when the arena starts / clears); ignore those.
		if not seg.is_empty() and not _is_door(seg.collider):
			fail("join blocked between %s and %s by %s" % [str(pair[0]), str(pair[1]), str(seg.collider.get_path())])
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
	var spawn: Vector3 = scene.get_node("PlayerSpawn").global_position

	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	if not _completed.is_empty():
		fail("exit fired before the arenas were cleared")
	player.global_position = spawn
	await _ticks(tree, 4)

	for arena_path: String in ["A1SlantedBazaar/Arena", "A2OverpassPlaza/Arena"]:
		var arena: Node = scene.get_node(arena_path)
		arena.call("start_arena", player)
		arena.call("_clear_arena")
		if not bool(arena.call("is_cleared")):
			fail("could not force-clear %s" % arena_path)
	await _ticks(tree, 20)

	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	player.global_position = spawn
	await _ticks(tree, 4)
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)

	if _completed.size() != 1:
		fail("expected exactly one level_completed, got %d" % _completed.size())
	else:
		if _completed[0][0] != &"level_3":
			fail("wrong level id: %s" % str(_completed[0][0]))
		if float(_completed[0][1]) <= 0.0:
			fail("time_sec must be > 0, got %f" % float(_completed[0][1]))

	Events.level_completed.disconnect(cb)
	_cleanup(tree, scene)


func _is_door(collider: Object) -> bool:
	var n: Node = collider as Node
	while n != null:
		if n is ArenaDoor:
			return true
		n = n.get_parent()
	return false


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
