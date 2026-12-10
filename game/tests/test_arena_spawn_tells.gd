extends RefCounted
## #753: chute spawns play the 0.7 s tell before the enemy exists, 0.25 s apart per chute,
## prefer out-of-view chutes, and count as alive while pending.

const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const CHUTE_SCENE := preload("res://levels/props/spawn_chute.tscn")
const ENEMY_SCENE := preload("res://levels/arena/arena_standin_enemy.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame


func _build(tree: SceneTree, marker_nodes: Array[Marker3D], counts: Array[int], waves_n: int = 1) -> Node3D:
	var root := Node3D.new()
	tree.root.add_child(root)
	var arena: Node3D = ArenaScript.new()
	arena.name = "Arena"
	root.add_child(arena)
	var points := Node3D.new()
	points.name = "SpawnPoints"
	arena.add_child(points)
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	arena.add_child(enemies)
	var names: Array[StringName] = []
	for m: Marker3D in marker_nodes:
		points.add_child(m)
		names.append(StringName(m.name))
	var entry := ArenaWaveSpawnScript.new()
	entry.enemy_scene = ENEMY_SCENE
	entry.count = counts[0]
	entry.spawn_marker_names = names
	var wave := ArenaWaveScript.new()
	wave.spawns = [entry]
	var all_waves: Array[ArenaWaveScript] = []
	for w: int in range(waves_n):
		all_waves.append(wave)
	arena.waves = all_waves
	arena.call(&"refresh_references")
	return root


func _chute(node_name: String, pos: Vector3) -> Marker3D:
	var c: Marker3D = CHUTE_SCENE.instantiate() as Marker3D
	c.name = node_name
	c.position = pos
	return c


func _enemies(root: Node3D) -> Array[Node]:
	return root.get_node("Arena/Enemies").get_children()


func test_four_enemies_two_chutes_tell_then_staggered() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var a: Marker3D = _chute("ChuteA", Vector3(-10, 0, 0))
	var b: Marker3D = _chute("ChuteB", Vector3(10, 0, 0))
	var root: Node3D = _build(tree, [a, b], [4])
	await _ticks(tree, 2)
	var arena: Node3D = root.get_node("Arena")
	var cleared: Array[bool] = [false]
	var on_clear := func(_id: StringName) -> void: cleared[0] = true
	Events.arena_cleared.connect(on_clear)
	var waves_started: Array[int] = [0]
	var on_wave := func(_id: StringName, _w: int) -> void: waves_started[0] += 1
	Events.wave_started.connect(on_wave)

	var delta: float = 1.0 / float(Engine.physics_ticks_per_second)
	arena.call(&"start_arena", null)
	var t: float = 0.0
	var seen_count: int = 0
	var log_lines: Array[String] = []
	var first_tell_t: float = -1.0
	var spawn_times: Array[float] = []
	var guard: int = 0
	while t < 1.4 and guard < 400:
		guard += 1
		await tree.physics_frame
		t += delta
		var n: int = _enemies(root).size()
		if first_tell_t < 0.0 and (a.call(&"get_dust_trigger_count") as int) + (b.call(&"get_dust_trigger_count") as int) > 0:
			first_tell_t = t
			log_lines.append("t=%.3f first chute tell (dust+clang)" % t)
		while seen_count < n:
			seen_count += 1
			spawn_times.append(t)
			log_lines.append("t=%.3f enemy %d exists" % [t, seen_count])
		if t < 0.6:
			if n != 0:
				fail("enemy existed at t=%.3f during the tell" % t)
			if int(arena.call(&"get_alive_enemy_count")) != 4:
				fail("pending spawns must count as alive (got %d at t=%.3f)" % [int(arena.call(&"get_alive_enemy_count")), t])
			if cleared[0]:
				fail("arena cleared while spawns were pending")
	print("[#753 proof] spawn log, 4 enemies at 2 chutes, tell 0.7 s, stagger 0.25 s:\n  " + "\n  ".join(log_lines))

	if spawn_times.size() != 4:
		fail("expected 4 enemies by t=1.4 s, got %d" % spawn_times.size())
	else:
		# Two chutes, first of each at ~0.7 s, second of each ~0.25 s later.
		if absf(spawn_times[0] - 0.7) > 0.07 or absf(spawn_times[1] - 0.7) > 0.07:
			fail("first spawns should land ~0.7 s, got %s" % [spawn_times])
		if absf(spawn_times[2] - 0.95) > 0.07 or absf(spawn_times[3] - 0.95) > 0.07:
			fail("second spawns should land ~0.95 s, got %s" % [spawn_times])
	if waves_started[0] != 1:
		fail("wave_started should fire once, got %d" % waves_started[0])
	if int(arena.call(&"get_pending_spawn_count")) != 0:
		fail("no spawns should be pending at the end")
	if cleared[0]:
		fail("arena cleared though 4 enemies are alive")
	Events.arena_cleared.disconnect(on_clear)
	Events.wave_started.disconnect(on_wave)
	root.queue_free()
	await tree.physics_frame


func test_pending_spawns_block_wave_advance() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var a: Marker3D = _chute("ChuteA", Vector3(-10, 0, 0))
	var root: Node3D = _build(tree, [a], [1], 2)
	await _ticks(tree, 2)
	var arena: Node3D = root.get_node("Arena")
	var waves_started: Array[int] = [0]
	var on_wave := func(_id: StringName, _w: int) -> void: waves_started[0] += 1
	Events.wave_started.connect(on_wave)
	arena.call(&"start_arena", null)
	await _ticks(tree, 20)
	if waves_started[0] != 1:
		fail("wave 2 started while wave 1's only enemy was still pending (waves started: %d)" % waves_started[0])
	if int(arena.call(&"get_pending_spawn_count")) != 1:
		fail("expected 1 pending spawn")
	await _ticks(tree, 40)
	if _enemies(root).size() != 1:
		fail("the pending enemy should exist after the tell")
	Events.wave_started.disconnect(on_wave)
	root.queue_free()
	await tree.physics_frame


func test_out_of_view_chute_used_first() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	cam.global_position = Vector3(0, 1.7, 0)
	cam.look_at(Vector3(0, 1.7, -10))
	cam.current = true
	var in_view: Marker3D = _chute("InView", Vector3(0, 0.5, -12))
	var behind: Marker3D = _chute("Behind", Vector3(0, 0.5, 12))
	var root: Node3D = _build(tree, [in_view, behind], [1])
	await _ticks(tree, 3)
	var arena: Node3D = root.get_node("Arena")
	arena.call(&"start_arena", null)
	await _ticks(tree, 60)
	var list: Array[Node] = _enemies(root)
	if list.size() != 1:
		fail("expected 1 enemy, got %d" % list.size())
	else:
		var z: float = (list[0] as Node3D).global_position.z
		if z < 5.0:
			fail("enemy used the in-view chute (z=%.2f) instead of the out-of-view one" % z)
	root.queue_free()
	cam.queue_free()
	await tree.physics_frame


func test_all_in_view_uses_farthest() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	cam.global_position = Vector3(0, 1.7, 0)
	cam.look_at(Vector3(0, 1.7, -10))
	cam.current = true
	var near: Marker3D = _chute("Near", Vector3(0, 0.5, -6))
	var far: Marker3D = _chute("Far", Vector3(0, 0.5, -20))
	var root: Node3D = _build(tree, [near, far], [1])
	await _ticks(tree, 3)
	root.get_node("Arena").call(&"start_arena", null)
	await _ticks(tree, 60)
	var list: Array[Node] = _enemies(root)
	if list.size() != 1 or (list[0] as Node3D).global_position.z > -15.0:
		fail("with every chute visible the farthest should be used")
	root.queue_free()
	cam.queue_free()
	await tree.physics_frame


func test_plain_marker_spawns_immediately() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var plain := Marker3D.new()
	plain.name = "Plain"
	plain.position = Vector3(3, 0, 3)
	var root: Node3D = _build(tree, [plain], [2])
	await _ticks(tree, 2)
	var arena: Node3D = root.get_node("Arena")
	arena.call(&"start_arena", null)
	if _enemies(root).size() != 2:
		fail("a non-chute marker should spawn immediately, got %d enemies" % _enemies(root).size())
	if int(arena.call(&"get_pending_spawn_count")) != 0:
		fail("a non-chute marker leaves nothing pending")
	root.queue_free()
	await tree.physics_frame
