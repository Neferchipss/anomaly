extends RefCounted
## Parry and melee (#148). The Parry node's physics is switched off and driven with `step()`, so
## the window timings are exact.

const PLAYER := preload("res://player/player.tscn")
const DUMMY := preload("res://combat/dev/parry_dummy.tscn")
const SHOOTER := preload("res://combat/dev/parry_shooter.tscn")
const BOLT := preload("res://combat/dev/parry_bolt.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")
const TICK := 1.0 / 60.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _parry: Node
var _enemy: Node3D
var _attack: AttackScript
var _parried: Array = []
var _hitstop_before: float


func fail(msg: String) -> void:
	_failed.append(msg)


func test_press_just_inside_window_parries() -> void:
	await _setup()
	_parry.press()
	_step(Tune.data.parry_window_s - 0.005)
	_attack.strike(_player)
	_check(_health() == Tune.data.player_max_health, "a hit inside the window did damage")
	_check(_parried.size() == 1 and _parried[0] == _enemy, "parry_succeeded(attacker) not emitted")
	_teardown()


func test_hit_just_outside_window_lands() -> void:
	await _setup()
	_parry.press()
	_step(Tune.data.parry_window_s + 0.005)
	_attack.strike(_player)
	_step(Tune.data.parry_late_grace_s + 0.01)
	_check(_health() == Tune.data.player_max_health - _attack.damage, "a late hit did no damage")
	_check(_parried.is_empty(), "a late hit was parried")
	_teardown()


func test_hit_just_before_press_is_held_and_parried() -> void:
	await _setup()
	_attack.strike(_player)
	_step(Tune.data.parry_late_grace_s - 0.005)
	_check(_health() == Tune.data.player_max_health, "the hit was not held")
	_parry.press()
	_step(0.2)
	_check(_health() == Tune.data.player_max_health and _parried.size() == 1, "held hit not parried")
	_teardown()


func test_press_too_late_after_hit_does_not_parry() -> void:
	await _setup()
	_attack.strike(_player)
	_step(Tune.data.parry_late_grace_s + 0.005)
	_parry.press()
	_check(_health() == Tune.data.player_max_health - _attack.damage, "damage missing")
	_check(_parried.is_empty(), "parried after the grace ran out")
	_teardown()


func test_hit_from_behind_cannot_be_parried() -> void:
	await _setup()
	_parry.press()
	_attack.strike(_player, Vector3(0.0, 0.0, 3.0))
	_check(_health() == Tune.data.player_max_health - _attack.damage, "parried a hit from behind")
	_teardown()


func test_rage_widens_window_and_removes_miss_lockout() -> void:
	await _setup()
	Events.rage_activated.emit()
	_parry.press()
	_step(Tune.data.parry_window_rage_s - 0.005)
	_attack.strike(_player)
	_check(_parried.size() == 1, "Rage window did not parry")
	_step(0.3)
	_parry.press()
	_step(Tune.data.parry_window_rage_s + 0.02)
	_check(_parry.can_press(), "a miss during Rage locked the button")
	Events.rage_ended.emit()
	_parry.press()
	_step(Tune.data.parry_window_s + 0.02)
	_check(_parry.is_recovering(), "normal rules did not return after Rage")
	_teardown()


func test_success_has_no_recovery() -> void:
	await _setup()
	_parry.press()
	_attack.strike(_player)
	_check(_parry.can_press(), "cannot press again at once after a parry")
	_step(0.2)
	_check(not _parry.is_recovering(), "a successful swing caused recovery")
	_teardown()


func test_parried_melee_staggers_with_weakpoint_bonus() -> void:
	await _setup()
	_parry.press()
	_attack.strike(_player)
	_check(_enemy.is_staggered(), "attacker not staggered")
	_check(is_equal_approx(_enemy.get_stagger_remaining_s(), Tune.data.parry_stagger_s), "wrong stagger time")
	var expected: float = 10.0 * Tune.data.weakpoint_multiplier * Tune.data.parry_weakpoint_mult
	_check(is_equal_approx(_enemy.damage_for(10.0, true), expected),
			"weakpoint damage %s, expected %s" % [_enemy.damage_for(10.0, true), expected])
	_teardown()


func test_parry_refills_current_magazine() -> void:
	await _setup()
	var gun: Node = _player.get_node(^"Camera/MultiF")
	gun.restore_ammo({&"pistol": Vector2i(2, -1)})
	_parry.press()
	_attack.strike(_player)
	_check(gun.in_mag(&"pistol") == Tune.data.pistol_mag_size, "magazine not refilled")
	_teardown()


func test_miss_is_a_melee_strike_then_locked_out() -> void:
	await _setup(60.0)
	_parry.press()
	_step(Tune.data.melee_connect_s - 0.02)
	_check(_enemy.health == 60.0, "melee connected early")
	_step(0.03)
	_check(is_equal_approx(_enemy.health, 60.0 - Tune.data.melee_damage), "melee health %s" % _enemy.health)
	_check(_enemy.is_staggered(), "fodder not staggered by melee")
	_step(Tune.data.parry_window_s)
	_check(_parry.is_recovering() and not _parry.press(), "could press during recovery")
	_attack.strike(_player)
	_step(0.1)
	_check(_parried.is_empty(), "parried during recovery")
	_step(Tune.data.melee_recovery_s)
	_check(_parry.press(), "still locked after the recovery")
	_teardown()


func test_melee_does_not_stagger_heavies_or_cyan_attacks() -> void:
	await _setup(300.0)
	_parry.press()
	_step(0.14)
	_check(_enemy.health < 300.0 and not _enemy.is_staggered(), "a heavy was staggered")
	_teardown()
	await _setup(60.0)
	_check(_enemy.start_attack(), "dummy could not start its attack")
	_parry.press()
	_step(0.14)
	_check(_enemy.health < 60.0, "melee missed")
	_check(not _enemy.is_staggered() and _attack.is_live(), "melee interrupted a cyan attack")
	_teardown()


func test_melee_misses_what_is_behind() -> void:
	await _setup(60.0)
	_player.rotation.y = PI
	await _ticks(2)
	_parry.press()
	_step(0.14)
	_check(_enemy.health == 60.0, "melee hit something behind")
	_teardown()


func test_parried_projectile_returns_and_kills_shooter() -> void:
	await _setup()
	var shooter: Node3D = SHOOTER.instantiate()
	shooter.auto_attack = false
	shooter.position = Vector3(0.0, 0.0, -6.0)
	_enemy.position = Vector3(20.0, 0.0, 0.0)
	_world.add_child(shooter)
	# no floor in the test world
	shooter.set_physics_process(false)
	var bolt: Node3D = BOLT.instantiate()
	_world.add_child(bolt)
	bolt.fire(shooter, Vector3(0.0, 1.4, -4.0), _player, Tune.data.dev_parry_projectile_mps)
	var died: Array = []
	shooter.died.connect(func(source: Node, by_weakpoint: bool) -> void: died.append([source, by_weakpoint]))
	var pressed := false
	for i: int in 180:
		if not pressed and bolt.global_position.z > -1.5:
			pressed = _parry.press()
		_parry.step(TICK)
		await _ticks(1)
		if not died.is_empty():
			break
	_check(_health() == Tune.data.player_max_health, "the bolt hurt the player")
	_check(_parried.size() == 1, "bolt not parried")
	_check(died.size() == 1 and died[0][0] == _player and died[0][1], "shooter not killed on its weakpoint")
	_teardown()


func test_unparried_projectile_hurts() -> void:
	await _setup()
	_enemy.position = Vector3(20.0, 0.0, 0.0)
	var bolt: Node3D = BOLT.instantiate()
	_world.add_child(bolt)
	bolt.fire(_enemy, Vector3(0.0, 1.4, -2.0), _player, Tune.data.dev_parry_projectile_mps)
	for i: int in 40:
		await _ticks(1)
		_parry.step(TICK)
	_check(_health() < Tune.data.player_max_health, "an unparried bolt did no damage")
	_teardown()


func test_jackal_claw_swipe_can_be_parried() -> void:
	await _setup()
	_enemy.position = Vector3(20.0, 0.0, 0.0)
	var claw: Node3D = load("res://enemies/jackal_claw/jackal_claw.tscn").instantiate()
	# facing the player at +z
	claw.rotation.y = PI
	claw.position = Vector3(0.0, 0.0, -1.5)
	_world.add_child(claw)
	claw.set_physics_process(false)
	claw._enter_swipe_tell(1)
	_player.apply_damage(12.0, claw)
	_check(_health() == Tune.data.player_max_health, "the swipe was not held")
	_parry.press()
	_check(_parried.size() == 1 and claw.is_staggered, "claw swipe not parried")
	_check(_health() == Tune.data.player_max_health, "parried swipe did damage")
	claw.is_staggered = false
	_parry.reset()
	claw._enter_swipe_tell(1)
	_player.apply_damage(12.0, claw)
	_step(Tune.data.parry_late_grace_s + 0.01)
	_check(_health() == Tune.data.player_max_health - 12.0, "an unparried swipe did no damage")
	_teardown()


func test_parry_action_swings_and_signal_reaches_bus() -> void:
	await _setup()
	# lane core declares the signal; stand in for it until then
	if not Events.has_signal(&"parry_succeeded"):
		Events.add_user_signal("parry_succeeded", [{"name": "attacker", "type": TYPE_OBJECT}])
	var heard: Array = []
	var listener := func(attacker: Node) -> void: heard.append(attacker)
	Events.connect(&"parry_succeeded", listener)
	_parry.set_physics_process(true)
	Input.action_press(&"parry")
	await _ticks(2)
	Input.action_release(&"parry")
	_check(_parry.is_window_open(), "the parry action did not open the window")
	_attack.strike(_player)
	_check(heard.size() == 1 and heard[0] == _enemy, "Events.parry_succeeded not forwarded")
	Events.disconnect(&"parry_succeeded", listener)
	_teardown()


func _setup(enemy_health := 300.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_hitstop_before = Tune.data.parry_hitstop_s
	Tune.data.parry_hitstop_s = 0.0
	_parried.clear()
	_world = Node3D.new()
	tree.root.add_child(_world)
	_player = PLAYER.instantiate()
	_world.add_child(_player)
	_player.set_physics_process(false)
	_enemy = DUMMY.instantiate()
	_enemy.auto_attack = false
	_enemy.max_health = enemy_health
	_enemy.position = Vector3(0.0, 0.0, -1.6)
	_world.add_child(_enemy)
	_enemy.set_physics_process(false)
	_parry = _player.get_node(^"Abilities/Parry")
	_parry.set_physics_process(false)
	_parry.parry_succeeded.connect(func(attacker: Node) -> void: _parried.append(attacker))
	_attack = _enemy.attack
	await _ticks(3)


func _teardown() -> void:
	Tune.data.parry_hitstop_s = _hitstop_before
	_world.get_parent().remove_child(_world)
	_world.free()


func _step(seconds: float) -> void:
	var left: float = seconds
	while left > 0.00001:
		_parry.step(minf(left, TICK))
		left -= TICK


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _health() -> float:
	return _player.get_node(^"Health").health


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
