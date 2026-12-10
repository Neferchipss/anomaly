extends RefCounted
## Every parryable attack in the game against the REAL Parry ability on a REAL Player (#719).
## One real enemy per attack, built from its own scene and put into the state where the attack is
## live; the enemy's own strike code delivers the hit. The Parry node's physics is switched off and
## driven with `step()`, so the windows are exact. For each attack:
##   - pressed inside the window: no damage, +Rage (`rage_gain_parry`), the magazine refills from
##     reserve, `parry_succeeded` fires, and the attacker staggers for the DESIGN time / the
##     projectile is reflected into the DESIGN target;
##   - pressed 0.2 s after the hit: the hit lands;
##   - the hit arrives 0.05 s before the press: still parried (the hold rule).
## Brute stomp and Herald horn are not parryable by design and must ignore the button.
## Prints one line per attack.

const PLAYER := preload("res://player/player.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const BruteScene := preload("res://enemies/brute/brute.tscn")
const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const HeraldScene := preload("res://enemies/herald/herald.tscn")
const CoreScene := preload("res://enemies/boss/boss_core.tscn")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")
const TICK := 1.0 / 60.0
const MAG_START := 2
const RESERVE_START := 40

const ATTACKS: Array[StringName] = [&"Claw swipe", &"Pouncer leap", &"Brute backhand",
		&"Kite harpoon", &"Boss plasma bolt"]

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _parry: Node
var _gun: Node
var _rage: Node
var _enemy: Node3D
var _bolt: Node3D
var _core: Node
var _parried: Array = []
var _hitstop_before: float
var _wp_hitstop_before: float
var _deaths: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_parryable_attack_parries() -> void:
	for attack: StringName in ATTACKS:
		await _check_on_time(attack)
		await _check_late(attack)
		await _check_hold(attack)


func test_stomp_and_horn_ignore_parry() -> void:
	for attack: StringName in [&"Brute stomp", &"Herald horn"]:
		await _setup()
		await _arm(attack)
		var before_rage: float = _rage.meter
		_check(not _enemy.call(&"is_parryable"), "%s: is_parryable() is true" % attack)
		_check(not _enemy.call(&"is_parry_tell_active"), "%s: shows the cyan tell" % attack)
		_check(not _parry.intercept(10.0, _enemy), "%s: Parry took the hit over" % attack)
		_parry.press()
		await _land_unparryable(attack)
		_check(_health() < Tune.data.player_max_health, "%s: a press made it harmless" % attack)
		_check(_parried.is_empty(), "%s: parry_succeeded fired" % attack)
		_check(is_equal_approx(_rage.meter, before_rage), "%s: parry Rage was paid" % attack)
		_check(not _enemy.is_staggered(), "%s: the attacker staggered" % attack)
		print("PARRY %-16s ok: not parryable, a press does nothing (took %.0f)"
				% [attack, Tune.data.player_max_health - _health()])
		_teardown()


# --- the three timings ---------------------------------------------------------------------------

func _check_on_time(attack: StringName) -> void:
	await _setup()
	await _arm(attack)
	var rage_before: float = _rage.meter
	var reserve_before: int = _gun.reserve(&"pistol")
	_parry.press()
	_step(Tune.data.parry_window_s - 0.05)
	await _fire(attack)
	await _check_reward(attack, "on time", rage_before, reserve_before)
	_teardown()


func _check_late(attack: StringName) -> void:
	await _setup()
	await _arm(attack)
	await _fire(attack)
	_step(0.2)
	_parry.press()
	_step(Tune.data.parry_late_grace_s + 0.01)
	_check(_health() < Tune.data.player_max_health, "%s: a press 0.2 s late still parried" % attack)
	_check(_parried.is_empty(), "%s: parry_succeeded fired for a late press" % attack)
	_check(not _enemy.has_method(&"is_staggered") or not _enemy.is_staggered(),
			"%s: staggered by a late press" % attack)
	_teardown()


func _check_hold(attack: StringName) -> void:
	await _setup()
	await _arm(attack)
	var rage_before: float = _rage.meter
	var reserve_before: int = _gun.reserve(&"pistol")
	await _fire(attack)
	_step(Tune.data.parry_late_grace_s)
	_parry.press()
	await _check_reward(attack, "held 0.05 s", rage_before, reserve_before)
	_teardown()


## The same reward for every attack; the stagger or the reflection differs per attack.
func _check_reward(attack: StringName, when: String, rage_before: float, reserve_before: int) -> void:
	var tag: String = "%s (%s)" % [attack, when]
	_check(is_equal_approx(_health(), Tune.data.player_max_health), "%s: damage was taken" % tag)
	_check(_parried.size() == 1, "%s: parry_succeeded fired %d times, expected 1" % [tag, _parried.size()])
	_check(is_equal_approx(_rage.meter - rage_before, 8.0),
			"%s: Rage gained %.2f, expected +8" % [tag, _rage.meter - rage_before])
	_check(_gun.in_mag(&"pistol") == Tune.data.pistol_mag_size, "%s: magazine not refilled" % tag)
	var taken: int = Tune.data.pistol_mag_size - MAG_START
	_check(_gun.reserve(&"pistol") == reserve_before - taken,
			"%s: reserve %d, expected %d" % [tag, _gun.reserve(&"pistol"), reserve_before - taken])
	var result: String = await _check_result(attack, tag)
	if when == "on time":
		print("PARRY %-16s ok: no damage, +8 Rage, mag %d->%d (reserve %d->%d), %s"
				% [attack, MAG_START, _gun.in_mag(&"pistol"), reserve_before, _gun.reserve(&"pistol"), result])


## The attack-specific half of the reward. Returns a one-line description for the log.
func _check_result(attack: StringName, tag: String) -> String:
	match attack:
		&"Kite harpoon":
			_bolt.set_physics_process(true)
			# a killed Kite crashes first, then dies
			for i: int in 600:
				await _ticks(1)
				if not _deaths.is_empty():
					break
			_check(not _deaths.is_empty(), "%s: the harpoon did not kill the Kite (health %.0f)"
					% [tag, _enemy.health])
			if not _deaths.is_empty():
				_check(_deaths[0] == true, "%s: the Kite died, but not on its core" % tag)
			await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
			_check(is_equal_approx(_rage.meter, 8.0) or _rage.meter == 8.0,
					"%s: the reflected harpoon paid Rage (%.2f)" % [tag, _rage.meter])
			return "reflected harpoon killed the Kite on its core"
		&"Boss plasma bolt":
			var valve: int = _nearest_valve_index()
			var before: float = _core.get_valve_health(valve).health
			_bolt.set_physics_process(true)
			for i: int in 240:
				await _ticks(1)
				if _core.get_valve_health(valve).health < before:
					break
			var lost: float = before - _core.get_valve_health(valve).health
			# the valve is a weakpoint: the reflected damage takes its multiplier
			var expected_loss: float = Tune.data.boss_core_plasma_reflect_damage * Tune.data.weakpoint_multiplier
			_check(is_equal_approx(lost, expected_loss),
					"%s: valve lost %.1f, expected %.1f" % [tag, lost, expected_loss])
			await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
			_check(is_equal_approx(_rage.meter, 8.0), "%s: the reflected bolt paid Rage (%.2f)" % [tag, _rage.meter])
			return "reflected bolt hit the nearest valve for %.0f" % lost
		_:
			var expected: float = Tune.data.brute_backhand_parry_stagger_s if attack == &"Brute backhand" \
					else Tune.data.parry_stagger_s
			_check(_enemy.is_staggered(), "%s: the attacker did not stagger" % tag)
			_check(absf(_enemy.get_stagger_remaining_s() - expected) < 0.01,
					"%s: stagger %.2f s, DESIGN says %.2f s" % [tag, _enemy.get_stagger_remaining_s(), expected])
			var wp: float = 10.0 * Tune.data.weakpoint_multiplier * Tune.data.parry_weakpoint_mult
			_check(is_equal_approx(_enemy.damage_for(10.0, true), wp),
					"%s: weakpoint takes %.2f, DESIGN says x1.5 further (%.2f)"
							% [tag, _enemy.damage_for(10.0, true), wp])
			return "staggered %.2f s, weakpoints x%.1f further" % [expected, Tune.data.parry_weakpoint_mult]


# --- one real enemy per attack ------------------------------------------------------------------

## Builds the enemy and brings its attack to the moment before the hit reaches the player.
func _arm(attack: StringName) -> void:
	match attack:
		&"Claw swipe":
			var claw: Node3D = ClawScene.instantiate()
			claw.rotation.y = PI
			claw.position = Vector3(0.0, 0.0, -1.5)
			_world.add_child(claw)
			claw.set_target(_player)
			claw.set_physics_process(false)
			claw._enter_swipe_tell(1)
			_enemy = claw
		&"Pouncer leap":
			var pouncer: Node3D = PouncerScene.instantiate()
			pouncer.ai_enabled = true
			pouncer.position = Vector3(0.0, 0.0, -9.0)
			_world.add_child(pouncer)
			pouncer.set_target(_player)
			await _ticks(3)
			_check(pouncer.start_crouch(), "Pouncer leap: could not start the crouch")
			for i: int in 90:
				if pouncer.get_state() == PouncerScript.State.LEAP:
					break
				await _ticks(1)
			_check(pouncer.get_state() == PouncerScript.State.LEAP, "Pouncer leap: never left the crouch")
			_check(pouncer.is_parryable(), "Pouncer leap: not parryable in the air")
			pouncer.set_physics_process(false)
			pouncer.global_position = Vector3(0.0, 0.0, -1.2)
			_enemy = pouncer
		&"Brute backhand":
			var brute: Node3D = BruteScene.instantiate()
			brute.set("ai_enabled", false)
			brute.position = Vector3(0.0, 0.0, -2.0)
			brute.rotation.y = PI
			_world.add_child(brute)
			brute.call(&"set_target", _player)
			await _ticks(2)
			_check(brute.call(&"start_backhand_now"), "Brute backhand: could not start")
			_check(brute.call(&"is_parryable"), "Brute backhand: not parryable during the tell")
			brute.set_physics_process(false)
			_enemy = brute
		&"Brute stomp":
			var brute: Node3D = BruteScene.instantiate()
			brute.set("ai_enabled", false)
			brute.position = Vector3(0.0, 0.0, -2.0)
			_world.add_child(brute)
			brute.call(&"set_target", _player)
			await _ticks(2)
			_check(brute.call(&"start_stomp_now"), "Brute stomp: could not start")
			brute.set("ai_enabled", true)
			_enemy = brute
		&"Herald horn":
			var herald: Node3D = HeraldScene.instantiate()
			herald.set("ai_enabled", false)
			herald.position = Vector3(0.0, 0.0, -2.5)
			_world.add_child(herald)
			herald.call(&"set_target", _player)
			await _ticks(2)
			_check(herald.call(&"start_blast_now"), "Herald horn: could not start")
			herald.set("ai_enabled", true)
			_enemy = herald
		&"Kite harpoon":
			var kite: Node3D = KiteScene.instantiate()
			kite.position = Vector3(0.0, 6.0, -12.0)
			_world.add_child(kite)
			kite.set_target(_player)
			kite.set("_cooldown_left", 1000.0)
			_deaths.clear()
			kite.died.connect(func(_s: Node, by_weakpoint: bool) -> void: _deaths.append(by_weakpoint))
			await _ticks(3)
			_check(kite.start_harpoon(), "Kite harpoon: could not start")
			for i: int in 240:
				if kite.harpoon != null and is_instance_valid(kite.harpoon):
					break
				await _ticks(1)
			_check(kite.harpoon != null and is_instance_valid(kite.harpoon), "Kite harpoon: never thrown")
			_bolt = kite.harpoon
			_bolt.set_physics_process(false)
			_enemy = kite
		&"Boss plasma bolt":
			_core = CoreScene.instantiate()
			_core.position = Vector3(0.0, 0.0, -24.0)
			_world.add_child(_core)
			var seen: Array[Node3D] = []
			_core.bolt_fired.connect(func(b: Node3D) -> void: seen.append(b))
			_check(_core.attack(&"plasma"), "Boss plasma bolt: the Core refused the attack")
			for i: int in 240:
				if not seen.is_empty():
					break
				await _ticks(1)
			_check(not seen.is_empty(), "Boss plasma bolt: no bolt was fired")
			_bolt = seen[0] if not seen.is_empty() else null
			if _bolt != null:
				_bolt.set_physics_process(false)
			_enemy = _core


## The enemy's own code delivers the hit.
func _fire(attack: StringName) -> void:
	match attack:
		&"Claw swipe":
			_check(_enemy._try_hit_target(), "Claw swipe: the swipe did not reach the player")
		&"Pouncer leap":
			_enemy._try_leap_hit()
		&"Brute backhand":
			# the end of the tell: the Brute's own tick swings
			_enemy.set("ai_enabled", true)
			_enemy.set("_state_timer", 0.0)
			_enemy.set_physics_process(true)
			await _ticks(1)
			_enemy.set_physics_process(false)
		&"Kite harpoon", &"Boss plasma bolt":
			# the projectile's own flight step makes contact with the player
			_bolt.global_position = _player.global_position + Vector3(0.0, 1.2, -0.6)
			_bolt._fly(TICK)


## Lets a stomp or a horn blast land (their own tick, a press in the last instant).
func _land_unparryable(attack: StringName) -> void:
	_enemy.set("_state_timer", Tune.data.parry_window_s * 0.5)
	for i: int in 20:
		await _ticks(1)
		_parry.step(TICK)
		if _health() < Tune.data.player_max_health:
			break


func _nearest_valve_index() -> int:
	var nearest: Node3D = _core.nearest_live_valve_hitbox(_bolt.global_position)
	for i: int in 3:
		if _core.get_valve_hitbox(i) == nearest:
			return i
	return 0


# --- the rig -------------------------------------------------------------------------------------

func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pool: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")
	_hitstop_before = Tune.data.parry_hitstop_s
	_wp_hitstop_before = Tune.data.weakpoint_hitstop_s
	Tune.data.parry_hitstop_s = 0.0
	Tune.data.weakpoint_hitstop_s = 0.0
	_parried.clear()
	_enemy = null
	_bolt = null
	_core = null
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	_world.add_child(floor_body)
	tree.root.add_child(_world)
	_player = PLAYER.instantiate()
	_world.add_child(_player)
	if not _player.is_in_group(&"player"):
		_player.add_to_group(&"player")
	_player.set_physics_process(false)
	_parry = _player.get_node(^"Abilities/Parry")
	_parry.set_physics_process(false)
	_parry.parry_succeeded.connect(func(attacker: Node) -> void: _parried.append(attacker))
	_gun = _player.get_node(^"Camera/MultiF")
	_rage = _player.get_node(^"Rage")
	await _ticks(3)
	_gun.restore_ammo({&"pistol": Vector2i(MAG_START, RESERVE_START)})
	_rage.set(&"meter", 0.0)


func _teardown() -> void:
	Tune.data.parry_hitstop_s = _hitstop_before
	Tune.data.weakpoint_hitstop_s = _wp_hitstop_before
	Engine.time_scale = 1.0
	_world.get_parent().remove_child(_world)
	_world.free()
	var tree := Engine.get_main_loop() as SceneTree
	for pool: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")


func _step(seconds: float) -> void:
	var left: float = seconds
	while left > 0.00001:
		_parry.step(minf(left, TICK))
		left -= TICK


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


func _health() -> float:
	return _player.get_node(^"Health").health


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
