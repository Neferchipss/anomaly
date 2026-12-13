extends RefCounted
## D-008 (a), #2040: +4 Rage when the killing hit is a weakpoint hit, and the Windmill Basin starts the
## meter at 50, once per entry and again after a retry of it.

const PLAYER := "res://player/player.tscn"
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")
const ARENA := &"l1_a2_windmill_basin"
const OTHER_ARENA := &"l1_a1_dry_cistern"

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _rage: Node
var _saved_best: Dictionary


func fail(msg: String) -> void:
	_failed.append(msg)


func test_weakpoint_kill_pays_4_on_top_of_the_damage_rule() -> void:
	await _setup()
	var claw: Node = _claw()
	Events.hit_landed.emit(claw, Vector3.ZERO, Vector3.UP, 60.0, true, false)
	claw.get(&"damageable").call(&"apply_damage", 1000.0, _player, true)
	_expect(10.0, "a 60 damage weakpoint kill (6 + 4)")
	_done()


func test_body_blast_and_reflected_kills_give_nothing() -> void:
	await _setup()
	# body hit and blast (satchel, Burst) both land with no weakpoint flag
	var body: Node = _claw()
	Events.hit_landed.emit(body, Vector3.ZERO, Vector3.UP, 60.0, false, false)
	body.get(&"damageable").call(&"apply_damage", 1000.0, _player, false)
	_expect(0.0, "a body or blast kill")
	# a reflected shot blocks gain (boss bolt) and marks the shooter (harpoon)
	_rage.set(&"gain_blocked", true)
	_claw().get(&"damageable").call(&"apply_damage", 1000.0, _player, true)
	_rage.set(&"gain_blocked", false)
	_expect(0.0, "a reflected kill while gain is blocked")
	var shooter: Node = _claw()
	shooter.set_meta(AttackScript.REFLECTED_HIT_META, true)
	shooter.get(&"damageable").call(&"apply_damage", 1000.0, _player, true)
	_expect(0.0, "a reflected kill announced late")
	_done()


func test_no_kill_bonus_for_a_kill_made_during_rage() -> void:
	await _setup()
	var claw: Node = _claw()
	_rage.call(&"restore", Tune.data.rage_max)
	if not bool(_rage.call(&"try_activate")):
		fail("setup: Rage did not activate")
	Events.enemy_killed.emit(claw, true)
	_expect(Tune.data.rage_max, "a kill while Rage is active")
	# a delayed death (a falling Kite) is announced after Rage ran out
	Events.hit_landed.emit(claw, Vector3.ZERO, Vector3.UP, 60.0, true, true)
	_rage.call(&"reset")
	_rage.call(&"restore", 0.0)
	claw.get(&"damageable").call(&"apply_damage", 1000.0, _player, true)
	_expect(0.0, "a Rage kill announced after Rage ended")
	_done()


func test_windmill_basin_starts_at_50_once() -> void:
	await _setup(false)
	Events.arena_started.emit(OTHER_ARENA)
	_expect(0.0, "after the Dry Cistern")
	Events.arena_started.emit(ARENA)
	_expect(50.0, "on first entry to the Windmill Basin")
	_rage.call(&"restore", 0.0)
	Events.arena_started.emit(ARENA)
	_expect(0.0, "on a second arena_started with no retry")
	_done()


func test_the_start_never_lowers_a_carried_meter() -> void:
	await _setup()
	_rage.call(&"restore", 70.0)
	Events.arena_started.emit(ARENA)
	_expect(70.0, "entering with 70 carried")
	_done()


func test_retry_of_the_basin_starts_at_50_again() -> void:
	await _setup(false)
	Events.arena_started.emit(ARENA)
	_rage.call(&"restore", 0.0)
	await _die_and_respawn()
	_expect(50.0, "after a death retry of the Basin")
	_rage.call(&"restore", 0.0)
	_player.get_node("Health").call(&"restart_alive")
	_expect(50.0, "after RESTART ARENA in the Basin")
	_done()


func test_a_death_after_the_basin_is_cleared_gives_no_start() -> void:
	await _setup()
	Events.arena_started.emit(ARENA)
	Events.arena_cleared.emit(ARENA)
	_player.get_node("Health").call(&"save_checkpoint")
	_rage.call(&"restore", 0.0)
	_player.get_node("Health").call(&"save_checkpoint")
	await _die_and_respawn()
	_expect(0.0, "after a death past the cleared Basin")
	Events.arena_started.emit(&"l2_a1_crusher_pit")
	await _die_and_respawn()
	_expect(0.0, "after a retry of another arena")
	_done()


func _expect(value: float, when: String) -> void:
	var meter: float = float(_rage.get(&"meter"))
	if not is_equal_approx(meter, value):
		fail("meter %.2f, expected %.2f %s" % [meter, value, when])


func _claw() -> Node:
	var claw: Node3D = CLAW.instantiate()
	claw.position = Vector3(20.0, 0.0, 20.0)
	_world.add_child(claw)
	return claw


func _die_and_respawn() -> void:
	_player.call(&"apply_damage", 100000.0, null)
	await _ticks(ceili(Tune.data.player_death_delay_s * Engine.physics_ticks_per_second) + 5)


## `completed` false is a first run of Level 1, where Rage is locked until the Basin.
func _setup(completed: bool = true) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var progress := Progress.shared()
	_saved_best = progress._best.duplicate()
	progress._best.erase(&"level_1")
	if completed:
		progress._best[&"level_1"] = 100.0
	_world = Node3D.new()
	_world.name = "level_1"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	tree.root.add_child(_world)
	tree.current_scene = _world
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	_rage = _player.get_node("Rage")
	await _ticks(4)


func _done() -> void:
	Progress.shared()._best = _saved_best
	var tree := Engine.get_main_loop() as SceneTree
	tree.current_scene = null
	_world.free()


func _ticks(n: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in range(n):
		await tree.physics_frame
