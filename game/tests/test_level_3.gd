extends RefCounted
## Headless tests for the assembled Level 3 (#1511): Checkpoint Rampart -> Killing Yard -> Furnace Foundry -> exit
## into the boss stage, joined door to door with no walking connectors. One of each stand-alone extra, the three
## arenas in order with one lockdown each, short links (at most 8 s) with floor under them and nothing in the way,
## the full kit from the start, and the exit gate emitting `Events.level_completed(&"level_3", t)` once.

const SCENE_PATH := "res://levels/level3/level_3.tscn"
const ARENAS: Array[String] = ["A1CheckpointRampart/Arena", "A2KillingYard/Arena", "A1Foundry/Arena"]
const IDS: Array[StringName] = [&"l4_a1_checkpoint_rampart", &"l4_a2_killing_yard", &"l5_a1_furnace_foundry"]
const LINK_MAX_S := 8.0

var _failed: Array[String] = []
var _completed: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_three_arenas_in_order_and_one_of_each_extra() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var counts: Dictionary = {
		"players": _count_script(scene, load("res://player/player.gd")),
		"environments": _count_type(scene, "WorldEnvironment"),
		"music": _count_script(scene, load("res://audio/combat_music.gd")),
		"wrecks": _count_script(scene, load("res://art/props/wreck_backdrop/wreck_backdrop.gd")),
	}
	for key: String in counts:
		if counts[key] != 1:
			fail("expected exactly one of %s, got %d" % [key, counts[key]])
	var suns_on: int = 0
	for sun: Node in scene.find_children("*", "DirectionalLight3D", true, false):
		if (sun as DirectionalLight3D).visible:
			suns_on += 1
	if suns_on != 1:
		fail("expected one directional light lit at the start, got %d" % suns_on)
	for gone: String in ["ShantyOverpass", "BlastBreach", "A1SlantedBazaar", "A2OverpassPlaza", "C4APerimeterTrench",
			"C4BArmoryGallery", "C5AIntake", "C5BCatwalk"]:
		if not scene.find_children(gone, "Node3D", true, false).is_empty():
			fail("old piece %s is still in the level" % gone)
	var arenas: Array = scene.find_children("Arena", "Node3D", true, false)
	if arenas.size() != 3:
		fail("expected 3 arenas, got %d" % arenas.size())
	var last_z: float = 1.0e9
	for i: int in range(ARENAS.size()):
		var arena: Node3D = scene.get_node_or_null(ARENAS[i]) as Node3D
		if arena == null:
			fail("missing %s" % ARENAS[i])
			continue
		if arena.call(&"resolved_arena_id") != IDS[i]:
			fail("%s has id %s" % [ARENAS[i], arena.call(&"resolved_arena_id")])
		if arena.global_position.z >= last_z:
			fail("%s is not further along than the arena before it" % ARENAS[i])
		last_z = arena.global_position.z
	var exit_gate: LevelExit = scene.get_node("LevelExit") as LevelExit
	if exit_gate.required_arena_ids != IDS:
		fail("exit requires %s" % str(exit_gate.required_arena_ids))
	var spawn: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position
	var player: Node3D = scene.get_node("Player") as Node3D
	if player.global_position.distance_to(spawn) > 0.3:
		fail("player is not at PlayerSpawn: %s" % str(player.global_position))
	for tool: StringName in [&"grapple", &"volley", &"satchel"]:
		if not player.get_node("ToolUnlocks").call(&"is_unlocked", tool):
			fail("%s should be owned at spawn" % tool)
	_cleanup(tree, scene)


func test_links_are_short_with_floor_and_open() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var limit: float = LINK_MAX_S * Tune.data.player_run_speed
	# Each link: exit door of one arena -> entry door of the next (or the exit gate), feet height.
	var links: Array = [
		[_door(scene, 0, "ExitDoor"), _door(scene, 1, "EntranceDoor")],
		[_door(scene, 1, "ExitDoor"), _door(scene, 2, "EntranceDoor")],
		[_door(scene, 2, "ExitDoor"), (scene.get_node("LevelExit") as Node3D).global_position - Vector3(0, 1.6, 0)],
	]
	for path: String in ARENAS:
		for door: Node in scene.get_node(path).call(&"get_doors"):
			door.call(&"unlock", true)
	await _ticks(tree, 90)
	for link: Array in links:
		var from: Vector3 = link[0]
		var to: Vector3 = link[1]
		var length: float = Vector2(to.x - from.x, to.z - from.z).length()
		if length > limit:
			fail("link %s -> %s is %.0f m, over %.0f m" % [str(from), str(to), length, limit])
		if absf(from.y - to.y) > 0.3:
			fail("link %s -> %s changes height" % [str(from), str(to)])
		var steps: int = int(from.distance_to(to) / 0.5) + 1
		for i: int in range(steps + 1):
			var p: Vector3 = from.lerp(to, float(i) / float(steps))
			var floor_hit: Dictionary = _ray(space, p + Vector3(0, 1.0, 0), p + Vector3(0, -1.0, 0))
			if floor_hit.is_empty() or absf((floor_hit.position as Vector3).y - p.y) > 0.3:
				fail("gap or step in the floor at %s" % str(p))
				break
		var wall: Dictionary = _ray(space, from + Vector3(0, 1.0, -0.6), to + Vector3(0, 1.0, 0.6))
		if not wall.is_empty():
			fail("join blocked between %s and %s by %s" % [str(from), str(to), str(wall.collider.get_path())])
		# Contained: from the middle of the link every direction ends on something solid.
		var mid: Vector3 = from.lerp(to, 0.5) + Vector3(0, 1.5, 0)
		for k: int in range(16):
			var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(k) / 16.0)
			if _ray(space, mid, mid + dir * 600.0).is_empty():
				fail("nothing solid from %s towards %s" % [str(mid), str(dir)])
	_cleanup(tree, scene)


func test_each_arena_locks_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var player: Node3D = scene.get_node("Player") as Node3D
	for path: String in ARENAS:
		var arena: Node = scene.get_node(path)
		arena.call(&"start_arena", player)
		await _ticks(tree, 40)
		var locked: int = 0
		for door: Node in arena.call(&"get_doors"):
			if door.call(&"is_locked"):
				locked += 1
		if locked == 0:
			fail("%s did not lock" % path)
		arena.call(&"_clear_arena")
		if not bool(arena.call(&"is_cleared")):
			fail("could not force-clear %s" % path)
		await _ticks(tree, 90)
		for door: Node in arena.call(&"get_doors"):
			if door.call(&"is_locked") and door.name == &"ExitDoor":
				fail("%s exit stayed shut after the clear" % path)
		arena.call(&"start_arena", player)
		if bool(arena.call(&"is_active")):
			fail("%s locked a second time" % path)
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
	var away: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position
	player.global_position = exit_gate.global_position
	await _ticks(tree, 6)
	if not _completed.is_empty():
		fail("exit fired before the arenas were cleared")
	player.global_position = away
	await _ticks(tree, 4)
	for path: String in ARENAS:
		var arena: Node = scene.get_node(path)
		arena.call(&"start_arena", player)
		arena.call(&"_clear_arena")
	await _ticks(tree, 20)
	for i: int in range(2):
		player.global_position = exit_gate.global_position
		await _ticks(tree, 6)
		player.global_position = away
		await _ticks(tree, 4)
	if _completed.size() != 1:
		fail("expected exactly one level_completed, got %d" % _completed.size())
	elif _completed[0][0] != &"level_3" or float(_completed[0][1]) <= 0.0:
		fail("wrong level_completed payload: %s" % str(_completed[0]))
	Events.level_completed.disconnect(cb)
	tree.paused = false
	_cleanup(tree, scene)


## Level 4's Ledger items inside the two arenas come along: the Rampart drum, the Yard jar and the cover crates.
func test_the_level_4_arena_ledger_came_with_the_arenas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# prop id -> [arena piece, spot in that piece (the same spot Level 4 has it)]
	var props: Dictionary = {
		&"l4_m05": ["A1CheckpointRampart", Vector3(-6.5, 0.0, 5.2)],
		&"l4_m10": ["A2KillingYard", Vector3(15.0, 0.0, 5.1)],
	}
	var found: Array = scene.find_children("*", "Node3D", true, false).filter(
			func(n: Node) -> bool: return n is Breakable)
	for id: StringName in props:
		var matches: Array = found.filter(func(b: Breakable) -> bool: return b.prop_id == id)
		if matches.size() != 1:
			fail("expected one %s, got %d" % [id, matches.size()])
			continue
		var prop: Breakable = matches[0]
		var want: Vector3 = (scene.get_node(props[id][0]) as Node3D).transform * (props[id][1] as Vector3)
		if prop.global_position.distance_to(want) > 0.1:
			fail("%s is at %s, expected %s" % [id, str(prop.global_position), str(want)])
		if prop.level_id != &"level_3":
			fail("%s pays into %s" % [id, prop.level_id])
		if _ray(space, prop.global_position + Vector3(0, 1.5, 0), prop.global_position + Vector3(0, -0.5, 0)).is_empty():
			fail("%s floats" % id)
	var cover: Dictionary = {}
	for crate: Breakable in found.filter(func(b: Breakable) -> bool: return b.kind == "cover_crate"):
		if not String(crate.name).begins_with("Cover_"):
			continue
		cover[crate.arena_id] = int(cover.get(crate.arena_id, 0)) + 1
		if crate.level_id != &"level_3":
			fail("%s pays into %s" % [crate.name, crate.level_id])
	for arena_id: StringName in [IDS[0], IDS[1]]:
		if int(cover.get(arena_id, 0)) == 0:
			fail("no cover crates in %s" % arena_id)
	if not (scene.get_node("A1CheckpointRampart/Geometry/Cover/BakedCollision/Sandbags_SW") as CollisionShape3D).disabled:
		fail("the sandbag slab still collides under its cover crates")
	_cleanup(tree, scene)


func _door(scene: Node3D, arena: int, door_name: String) -> Vector3:
	return (scene.get_node(ARENAS[arena] + "/Doors/" + door_name) as Node3D).global_position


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
