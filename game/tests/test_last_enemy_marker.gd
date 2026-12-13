extends RefCounted
## The marker that points at the last enemies of a wave: only for a few, only after a quiet while, gone when cleared.

const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_marks_the_last_enemies_after_a_quiet_while() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	var arena := Arena.new()
	arena.arena_id = &"marker_arena"
	for i: int in 5:
		var gate := Marker3D.new()
		gate.position = Vector3(float(i) * 3.0, 0.0, 30.0) # behind the camera
		arena.add_child(gate)
	var entry := ArenaWaveSpawn.new()
	entry.enemy_scene = CLAW
	entry.count = 5
	var wave := ArenaWave.new()
	wave.spawns = [entry] as Array[ArenaWaveSpawn]
	arena.waves = [wave] as Array[ArenaWave]
	world.add_child(arena)
	var marker := LastEnemyMarker.new()
	marker.size = Vector2(1280.0, 720.0)
	world.add_child(marker)
	arena.start_arena()
	for i: int in 120:
		await tree.physics_frame
		if arena.get_alive_enemies().size() == 5:
			break
	marker._process(LastEnemyMarker.QUIET_S + 1.0)
	if not marker.get_marks().is_empty():
		fail("5 enemies left must not be marked")
	var alive: Array[Node3D] = arena.get_alive_enemies()
	if alive.size() != 5:
		fail("expected 5 enemies, got %d" % alive.size())
	for i: int in 3:
		(alive[i] as EnemyBase).apply_damage(99999.0, null, false)
	marker._process(1.0)
	if not marker.get_marks().is_empty():
		fail("marked right after a kill")
	marker._process(LastEnemyMarker.QUIET_S)
	if marker.get_marks().size() != 2:
		fail("2 enemies left should give 2 marks, got %d" % marker.get_marks().size())
	for mark: Dictionary in marker.get_marks():
		if not mark["edge"] or not Rect2(Vector2.ZERO, marker.size).has_point(mark["at"]):
			fail("an enemy behind the player should be marked at the screen edge: %s" % mark)
	for i: int in range(3, 5):
		(alive[i] as EnemyBase).apply_damage(99999.0, null, false)
	if not arena.is_cleared() or not marker.get_marks().is_empty():
		fail("marks must go when the arena is cleared")
	world.queue_free()
	await tree.process_frame
