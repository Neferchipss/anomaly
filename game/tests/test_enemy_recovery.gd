extends RefCounted
## #611: fallen / stuck ground enemies are carried back to their spawn spot with health unchanged.

const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const KITE := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")

var _failed: Array[String] = []
var _world: Node3D
var _saved_stuck_s: float = 12.0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_defaults_match_task() -> void:
	if not is_equal_approx(Tune.data.enemy_fall_limit_m, 30.0):
		fail("enemy_fall_limit_m should default to 30")
	if not is_equal_approx(Tune.data.enemy_stuck_time_s, 12.0):
		fail("enemy_stuck_time_s should default to 12")


func test_fallen_enemy_returns_with_same_health() -> void:
	_setup()
	var e: EnemyBase = _spawn("Claw", Vector3(3.0, 0.0, 3.0), 60.0)
	await _ticks(3)
	e.apply_damage(15.0, null, false)
	var hp: float = e.health
	e.global_position = Vector3(3.0, -40.0, 3.0)
	await _ticks(60)
	if e.global_position.distance_to(Vector3(3.0, 0.0, 3.0)) > 0.5:
		fail("fallen enemy not returned to spawn: %s" % e.global_position)
	if not is_equal_approx(e.health, hp):
		fail("health changed on recovery: %s -> %s" % [hp, e.health])
	if e.velocity.length() > 0.5:
		fail("velocity not zeroed after recovery")
	_cleanup()


func test_stuck_enemy_returns_but_busy_ones_do_not() -> void:
	_setup()
	Tune.data.enemy_stuck_time_s = 1.5
	_add_player(Vector3(20.0, 0.0, 0.0))
	var stuck: EnemyBase = _spawn("Stuck", Vector3(0.0, 0.0, 0.0), 60.0)
	var staggered: EnemyBase = _spawn("Staggered", Vector3(0.0, 0.0, 4.0), 60.0)
	var kite: EnemyBase = _spawn("Kite", Vector3(0.0, 0.0, -4.0), 60.0)
	kite.apply_gravity = false
	kite.add_to_group(&"scrap_kite")
	await _ticks(2)
	stuck.set_spawn_position(Vector3(0.0, 0.0, 8.0)) # pretend it was spawned elsewhere
	staggered.apply_stagger(30.0)
	var recovered: Array[bool] = [false, false, false]
	stuck.recovered_to_spawn.connect(func(_p: Vector3) -> void: recovered[0] = true)
	staggered.recovered_to_spawn.connect(func(_p: Vector3) -> void: recovered[1] = true)
	kite.recovered_to_spawn.connect(func(_p: Vector3) -> void: recovered[2] = true)
	await _ticks(60 * 4)
	if not recovered[0]:
		fail("stuck enemy was not recovered")
	elif stuck.global_position.distance_to(Vector3(0.0, 0.0, 8.0)) > 0.5:
		fail("stuck enemy not at spawn: %s" % stuck.global_position)
	if recovered[1]:
		fail("staggered enemy must not be recovered")
	if recovered[2]:
		fail("flying kite must not be recovered for standing still")
	_cleanup()


func test_second_recovery_within_cooldown_is_refused() -> void:
	_setup()
	var e: EnemyBase = _spawn("Claw", Vector3(0.0, 0.0, 0.0), 60.0)
	await _ticks(2)
	if not e.recover_to_spawn():
		fail("first recovery should start")
	if e.recover_to_spawn():
		fail("second recovery while recovering should be refused")
	await _ticks(60)
	if e.is_recovering():
		fail("recovery should have completed")
	if e.recover_to_spawn():
		fail("second recovery inside 10 s should be refused")
	_cleanup()


func test_boxed_claw_returns_only_when_not_attacking() -> void:
	_setup()
	Tune.data.enemy_stuck_time_s = 1.5
	_add_player(Vector3(20.0, 0.0, 0.0))
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var wall := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.2, 4.0, 1.6) if side.x != 0.0 else Vector3(1.6, 4.0, 0.2)
		col.shape = box
		wall.add_child(col)
		wall.position = side * 0.7 + Vector3(0.0, 2.0, 0.0)
		_world.add_child(wall)
	var claw := CLAW.instantiate() as EnemyBase
	claw.set(&"ai_enabled", false) # holds the swipe tell and its melee token
	_world.add_child(claw)
	await _ticks(3)
	var spawn := Vector3(0.0, 0.0, 8.0)
	claw.set_spawn_position(spawn)
	var count: Array[int] = [0]
	claw.recovered_to_spawn.connect(func(_p: Vector3) -> void: count[0] += 1)
	if not claw.call(&"start_combo_now"):
		fail("claw could not start its attack")
	await _ticks(60 * 3)
	if count[0] != 0:
		fail("attacking claw must not be recovered")
	claw.stop_parry_tell()
	claw.release_attack_token()
	claw.set(&"_state", 0) # back to CHASE
	claw.set(&"ai_enabled", true)
	await _ticks(60 * 4)
	if count[0] != 1:
		fail("boxed claw should be recovered once, got %d" % count[0])
	_cleanup()


func test_real_kite_hovering_is_not_recovered() -> void:
	_setup()
	Tune.data.enemy_stuck_time_s = 1.5
	_add_player(Vector3(20.0, 0.0, 0.0))
	var kite := KITE.instantiate() as EnemyBase
	kite.position = Vector3(0.0, 6.0, 0.0)
	kite.set(&"ai_enabled", false)
	_world.add_child(kite)
	await _ticks(2)
	var count: Array[int] = [0]
	kite.recovered_to_spawn.connect(func(_p: Vector3) -> void: count[0] += 1)
	await _ticks(60 * 4)
	if count[0] != 0:
		fail("hovering kite must not be recovered")
	_cleanup()


func test_arena_still_needs_every_kill_after_a_recovery() -> void:
	_setup()
	var tree := Engine.get_main_loop() as SceneTree
	var arena: ArenaScript = ArenaScript.new()
	arena.arena_id = &"recovery_arena"
	for i: int in 3:
		var marker := Marker3D.new()
		marker.position = Vector3(float(i) * 3.0, 0.0, 0.0)
		arena.add_child(marker)
	var entry := ArenaWaveSpawnScript.new()
	entry.enemy_scene = CLAW
	entry.count = 3
	var wave := ArenaWaveScript.new()
	wave.spawns.append(entry)
	arena.waves.append(wave)
	_world.add_child(arena)
	arena.start_arena()
	# The arena spawns on an idle frame. After a slow frame the engine runs several physics ticks in a row
	# first, so a fixed tick count is not enough: wait for the spawns themselves.
	var claws: Array[EnemyBase] = []
	for i: int in 120:
		await _ticks(1)
		claws.clear()
		for child: Node in arena.get_children():
			if child is EnemyBase:
				claws.append(child as EnemyBase)
		if claws.size() == 3:
			break
	if claws.size() != 3:
		fail("arena should spawn 3 claws, got %d" % claws.size())
		_cleanup()
		return
	var count: Array[int] = [0]
	claws[0].recovered_to_spawn.connect(func(_p: Vector3) -> void: count[0] += 1)
	await _ticks(3) # let the claws settle, so the spawn point is known
	claws[0].global_position.y = -40.0
	for i: int in 300:
		await _ticks(1)
		if count[0] > 0:
			break
	if count[0] != 1:
		fail("fallen arena claw was not recovered")
	if arena.get_alive_enemy_count() != 3 or arena.is_cleared():
		fail("recovery changed the wave count: %d alive" % arena.get_alive_enemy_count())
	for i: int in 3:
		if arena.is_cleared():
			fail("arena cleared after only %d kills" % i)
		claws[i].apply_damage(9999.0, null, false)
		await tree.process_frame
	if not arena.is_cleared():
		fail("arena should clear after 3 kills")
	_cleanup()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	tree.root.add_child(_world)
	_saved_stuck_s = Tune.data.enemy_stuck_time_s
	var floor_body := StaticBody3D.new()
	var fcol := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100.0, 1.0, 100.0)
	fcol.shape = box
	floor_body.add_child(fcol)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)


func _cleanup() -> void:
	Tune.data.enemy_stuck_time_s = _saved_stuck_s
	if _world != null and is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _add_player(pos: Vector3) -> void:
	var p := Node3D.new()
	p.add_to_group(&"player")
	p.position = pos
	_world.add_child(p)


func _spawn(enemy_name: String, pos: Vector3, hp: float) -> EnemyBase:
	var e := EnemyBase.new()
	e.name = enemy_name
	e.position = pos
	e.max_health = hp
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	e.add_child(col)
	_world.add_child(e)
	return e


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
