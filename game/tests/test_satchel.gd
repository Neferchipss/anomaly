extends RefCounted
## Headless tests for Satchel charge (#147): ammo limits & `add_satchels`, second-press detonate
## (including mid-air), sticking to world/moving enemies, linear falloff + LOS, knockback,
## zero self-damage, and ~8 m blast-jump apex.

const PLAYER_SCENE := preload("res://player/player.tscn")
const DAMAGEABLE_SCRIPT := preload("res://combat/damageable.gd")
const ENEMY_BASE_SCRIPT := preload("res://enemies/base/enemy_base.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_ammo_limits_add_satchels_and_signals() -> void:
	var events_seen: Array[int] = []
	var listener := func(count: int) -> void: events_seen.append(count)
	Events.satchels_changed.connect(listener)

	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var satchel: Node = player.get_node(^"Abilities/Satchel")

	_check(satchel.get_satchel_count() == Tune.data.satchel_start,
			"expected start count %d, got %d" % [Tune.data.satchel_start, satchel.get_satchel_count()])
	_check(not events_seen.is_empty() and events_seen.back() == Tune.data.satchel_start,
			"Events.satchels_changed not emitted on ready: %s" % str(events_seen))

	var added_1: int = satchel.add_satchels(1)
	_check(added_1 == 1 and satchel.get_satchel_count() == Tune.data.satchel_max,
			"add_satchels(1) failed: added=%d count=%d" % [added_1, satchel.get_satchel_count()])
	_check(events_seen.back() == Tune.data.satchel_max,
			"Events.satchels_changed did not emit max count")

	var before_len: int = events_seen.size()
	var added_overflow: int = satchel.add_satchels(5)
	_check(added_overflow == 0 and satchel.get_satchel_count() == Tune.data.satchel_max,
			"add_satchels overflowed max: added=%d count=%d" % [added_overflow, satchel.get_satchel_count()])
	_check(events_seen.size() == before_len, "satchels_changed emitted when already at max")

	# Drain all charges and confirm throwing fails at 0 ammo.
	var saved_cd: float = Tune.data.satchel_throw_cooldown_s
	Tune.data.satchel_throw_cooldown_s = 0.0
	for i: int in Tune.data.satchel_max:
		_check(satchel.throw_charge(), "throw %d failed with ammo remaining" % i)
		_check(satchel.detonate(), "detonate %d failed" % i)
	_check(satchel.get_satchel_count() == 0, "expected 0 ammo after throwing all")
	_check(not satchel.throw_charge(), "threw satchel with 0 ammo")

	# Forwarding helper on Player works for pickups (#127).
	var via_player: int = player.add_satchels(2)
	_check(via_player == 2 and satchel.get_satchel_count() == 2,
			"player.add_satchels(2) failed: added=%d count=%d" % [via_player, satchel.get_satchel_count()])
	Tune.data.satchel_throw_cooldown_s = saved_cd

	Events.satchels_changed.disconnect(listener)
	_teardown(world)


func test_detonate_on_second_press_and_cooldown() -> void:
	var explosions: Array[Dictionary] = []
	var exp_listener := func(origin: Vector3, radius: float, force: float, source: Node) -> void:
		explosions.append({"origin": origin, "radius": radius, "force": force, "source": source})
	Events.explosion.connect(exp_listener)

	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	player.position = Vector3(0.0, 0.05, 0.0)
	await _ticks(3)

	# First press throws.
	Input.action_press(&"satchel")
	await _ticks(2)
	Input.action_release(&"satchel")
	_check(satchel.has_live_charge(), "first satchel press did not throw a live charge")
	_check(satchel.get_satchel_count() == Tune.data.satchel_start - 1, "throwing did not consume 1 satchel")

	# Second press immediately in flight buffers and detonates once armed.
	await _ticks(2)
	Input.action_press(&"satchel")
	await _ticks(2)
	Input.action_release(&"satchel")
	var arm_ticks: int = int(ceil(Tune.data.satchel_arm_time_s * float(Engine.physics_ticks_per_second))) + 6
	for i: int in arm_ticks:
		await _ticks(1)
		if not satchel.has_live_charge():
			break

	_check(not satchel.has_live_charge(), "second press did not detonate live satchel")
	_check(explosions.size() == 1, "expected 1 Events.explosion, got %d" % explosions.size())
	if explosions.size() == 1:
		_check(is_equal_approx(float(explosions[0]["radius"]), Tune.data.satchel_radius_m),
				"explosion radius mismatch: %s" % str(explosions[0]["radius"]))
		_check(explosions[0]["source"] == player, "explosion source was not Player")

	# Cooldown blocks immediate re-throw, then clears after satchel_throw_cooldown_s.
	_check(not satchel.throw_charge(), "allowed throw during post-detonation cooldown")
	var cd_ticks: int = int(ceil(Tune.data.satchel_throw_cooldown_s * float(Engine.physics_ticks_per_second))) + 3
	await _ticks(cd_ticks)
	_check(satchel.throw_charge(), "could not throw after cooldown elapsed")
	satchel.clear_live_charge()

	Events.explosion.disconnect(exp_listener)
	_teardown(world)


func test_sticks_to_world_and_follows_moving_enemy() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var satchel: Node = player.get_node(^"Abilities/Satchel")

	# 1. Stick to a static wall in front of the player (-Z).
	var wall: StaticBody3D = _make_box_body(Vector3(4.0, 4.0, 0.5), Vector3(0.0, 2.0, -4.0))
	world.add_child(wall)
	await _ticks(2)

	_check(satchel.throw_charge(), "failed to throw satchel at wall")
	var charge: Node3D = satchel.get_live_charge()
	for i: int in 40:
		await _ticks(1)
		if charge.is_stuck:
			break
	_check(charge.is_stuck and charge.stuck_body == wall,
			"satchel did not stick to wall (stuck=%s body=%s)" % [str(charge.is_stuck), str(charge.stuck_body)])
	satchel.clear_live_charge()
	wall.queue_free()
	await _ticks(2)

	# 2. Stick to a moving enemy body and follow it as it moves.
	var mover := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 2.0
	col.shape = cap
	col.position = Vector3(0.0, 1.0, 0.0)
	mover.add_child(col)
	mover.position = Vector3(0.0, 0.0, -3.5)
	world.add_child(mover)
	await _ticks(2)

	satchel.set_satchel_count(Tune.data.satchel_max)
	_check(satchel.throw_charge(), "failed to throw satchel at moving enemy")
	var stuck_charge: Node3D = satchel.get_live_charge()
	for i: int in 40:
		await _ticks(1)
		if stuck_charge.is_stuck:
			break
	_check(stuck_charge.is_stuck and stuck_charge.stuck_body == mover,
			"satchel did not stick to enemy (stuck=%s body=%s)" % [str(stuck_charge.is_stuck), str(stuck_charge.stuck_body)])
	var pos_before: Vector3 = stuck_charge.global_position
	var shift := Vector3(4.5, 0.0, -2.0)
	mover.global_position += shift
	await _ticks(2)
	var delta_pos: Vector3 = stuck_charge.global_position - pos_before
	_check(delta_pos.distance_to(shift) < 0.05,
			"stuck satchel did not follow moving enemy: moved %s expected %s" % [delta_pos, shift])

	satchel.clear_live_charge()
	_teardown(world)


func test_linear_falloff_los_and_knockback() -> void:
	var hit_events: Array[Dictionary] = []
	var hit_listener := func(
		target: Node,
		_pt: Vector3,
		_n: Vector3,
		damage: float,
		is_wp: bool,
		_rage: bool,
	) -> void:
		hit_events.append({"target": target, "damage": damage, "is_weakpoint": is_wp})
	Events.hit_landed.connect(hit_listener)

	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	# Move player far away so blast jump doesn't interfere with setup.
	player.position = Vector3(0.0, 0.05, 25.0)
	await _ticks(2)

	var blast_origin := Vector3(0.0, 1.0, 0.0)
	var radius: float = Tune.data.satchel_radius_m
	var peak: float = Tune.data.satchel_damage

	# Near target (1.0 m, inside the core), mid target (4.0 m), out-of-range target (6.0 m).
	var near_t: StaticBody3D = _make_damageable_target(Vector3(1.0, 1.0, 0.0), 200.0)
	var mid_t: StaticBody3D = _make_damageable_target(Vector3(-4.0, 1.0, 0.0), 200.0)
	var far_t: StaticBody3D = _make_damageable_target(Vector3(6.0, 1.0, 0.0), 200.0)
	# Occluded target (2.0 m behind a thick wall at z = -1.0).
	var blocker: StaticBody3D = _make_box_body(Vector3(4.0, 4.0, 0.4), Vector3(0.0, 1.5, -1.0))
	var blocked_t: StaticBody3D = _make_damageable_target(Vector3(0.0, 1.0, -2.2), 200.0)
	# RigidBody3D prop in range for knockback impulse check.
	var prop := RigidBody3D.new()
	var prop_col := CollisionShape3D.new()
	var prop_box := BoxShape3D.new()
	prop_box.size = Vector3(0.5, 0.5, 0.5)
	prop_col.shape = prop_box
	prop.add_child(prop_col)
	prop.position = Vector3(0.0, 1.0, 2.0)

	# EnemyBase in range to verify Events.explosion knockback integration.
	var enemy: CharacterBody3D = ENEMY_BASE_SCRIPT.new()
	enemy.max_health = 300.0
	enemy.apply_gravity = false
	var e_col := CollisionShape3D.new()
	var e_cap := CapsuleShape3D.new()
	e_cap.radius = 0.4
	e_cap.height = 1.8
	e_col.shape = e_cap
	e_col.position = Vector3(0.0, 0.9, 0.0)
	enemy.add_child(e_col)
	enemy.position = Vector3(2.0, 0.0, 2.0)

	world.add_child(near_t)
	world.add_child(mid_t)
	world.add_child(far_t)
	world.add_child(blocker)
	world.add_child(blocked_t)
	world.add_child(prop)
	world.add_child(enemy)
	await _ticks(3)

	var near_sources: Array[Node] = []
	var near_dmg: Node = DAMAGEABLE_SCRIPT.find_on(near_t)
	near_dmg.damaged.connect(func(_amt: float, src: Node, _wp: bool) -> void: near_sources.append(src))

	_check(satchel.throw_charge(), "failed to spawn satchel for blast test")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(blast_origin - Vector3.UP * 0.05, Vector3.UP, null)
	charge.global_position = blast_origin
	await _ticks(2)

	_check(satchel.detonate(), "detonate() failed")
	await _ticks(2)

	var expected_near: float = peak
	var expected_mid: float = peak * (radius - 4.0) / (radius - Tune.data.satchel_core_radius_m)
	var near_taken: float = 200.0 - near_dmg.health
	var mid_taken: float = 200.0 - DAMAGEABLE_SCRIPT.find_on(mid_t).health
	var far_taken: float = 200.0 - DAMAGEABLE_SCRIPT.find_on(far_t).health
	var blocked_taken: float = 200.0 - DAMAGEABLE_SCRIPT.find_on(blocked_t).health

	_check(absf(near_taken - expected_near) < 0.5,
			"near target damage %.2f, expected %.2f" % [near_taken, expected_near])
	_check(absf(mid_taken - expected_mid) < 0.5,
			"mid target damage %.2f, expected %.2f" % [mid_taken, expected_mid])
	_check(near_taken > mid_taken, "closer target did not take more damage than farther target")
	_check(is_equal_approx(far_taken, 0.0), "out-of-range target took %.2f damage" % far_taken)
	_check(is_equal_approx(blocked_taken, 0.0), "occluded target behind wall took %.2f damage" % blocked_taken)
	_check(near_sources.size() == 1 and near_sources[0] == player, "damage source was not Player")
	for ev: Dictionary in hit_events:
		_check(not bool(ev["is_weakpoint"]), "satchel blast must never report weakpoint hit")
	_check(prop.linear_velocity.length() > 3.0,
			"RigidBody3D did not receive knockback impulse (vel=%s)" % str(prop.linear_velocity))
	_check(enemy.knockback_velocity.length() > 2.0,
			"EnemyBase did not receive explosion knockback (kb=%s)" % str(enemy.knockback_velocity))

	Events.hit_landed.disconnect(hit_listener)
	_teardown(world)


func test_no_self_damage_and_blast_jump_apex() -> void:
	var damaged_events: Array[float] = []
	var dmg_listener := func(amount: float, _left: float, _src: Node) -> void: damaged_events.append(amount)
	Events.player_damaged.connect(dmg_listener)

	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	var health_node: Node = player.get_node(^"Health")
	var start_hp: float = health_node.health
	var start_y: float = player.position.y

	_check(player.is_on_floor(), "player should start on floor before blast jump")

	# Place satchel directly at player's feet and detonate.
	_check(satchel.throw_charge(), "failed to throw satchel")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(Vector3(player.global_position.x, 0.0, player.global_position.z), Vector3.UP, null)
	await _ticks(2)

	_check(satchel.detonate(), "detonate() failed for blast jump")
	_check(is_equal_approx(health_node.health, start_hp) and damaged_events.is_empty(),
			"satchel dealt self-damage: hp=%.2f events=%s" % [health_node.health, str(damaged_events)])

	# Track apex over flight.
	var apex: float = player.position.y
	for i: int in 140:
		await _ticks(1)
		apex = maxf(apex, player.position.y)
		if i > 10 and player.is_on_floor():
			break

	var gained: float = apex - start_y
	var target_h: float = Tune.data.satchel_blast_jump_m
	_check(absf(gained - target_h) <= 0.35,
			"blast-jump apex %.3f m, expected %.2f +/- 0.35 m" % [gained, target_h])

	# Mid-air second satchel cancels falling speed cleanly (D-002).
	var saved_cd: float = Tune.data.satchel_throw_cooldown_s
	Tune.data.satchel_throw_cooldown_s = 0.0
	player.position = Vector3(0.0, 10.0, 0.0)
	player.velocity = Vector3(0.0, -18.0, 0.0)
	await _ticks(1)
	satchel.set_satchel_count(2)
	_check(satchel.throw_charge(), "failed to throw mid-air satchel")
	var air_charge: Node3D = satchel.get_live_charge()
	air_charge.stick_at(player.global_position - Vector3(0.0, 0.2, 0.0), Vector3.UP, null)
	_check(satchel.detonate(), "failed to detonate mid-air satchel")
	_check(player.velocity.y >= 19.0,
			"mid-air blast jump did not cancel falling speed (vy=%.2f)" % player.velocity.y)
	Tune.data.satchel_throw_cooldown_s = saved_cd

	Events.player_damaged.disconnect(dmg_listener)
	_teardown(world)

const CLAW_SCENE := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const POUNCER_SCENE := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const BRUTE_SCENE := preload("res://enemies/brute/brute.tscn")


## DESIGN: fodder thrown ~6 m and downed 1 s; the Brute doesn't move.
func test_push_throws_claw_and_never_moves_brute() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	player.position = Vector3(0.0, 0.05, 40.0)
	# Hide the player from the enemies: a chase would be counted as knockback (#1682).
	player.remove_from_group(&"player")
	var origin := Vector3(0.0, 0.3, 0.0)

	var claw: EnemyBase = CLAW_SCENE.instantiate() as EnemyBase
	claw.position = Vector3(2.0, 0.05, 0.0)
	world.add_child(claw)
	var brute: EnemyBase = BRUTE_SCENE.instantiate() as EnemyBase
	brute.position = Vector3(-1.0, 0.05, 0.0)
	world.add_child(brute)
	await _ticks(10)
	# Inside the core the blast kills a 60 HP Claw (#1554); extra current HP keeps it alive to measure
	# the throw, while its max stays 60 so it still counts as fodder for the down.
	DAMAGEABLE_SCRIPT.find_on(claw).health = 200.0
	var claw_start: Vector3 = claw.global_position
	var brute_start: Vector3 = brute.global_position

	_check(satchel.throw_charge(), "failed to spawn satchel for push test")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(origin - Vector3.UP * 0.05, Vector3.UP, null)
	charge.global_position = origin
	await _ticks(2)
	_check(satchel.detonate(), "detonate() failed for push test")
	var downed: float = 0.0
	for i: int in 240:
		await _ticks(1)
		if claw.is_staggered():
			downed += 1.0 / 60.0
	var moved: float = Vector2(claw.global_position.x - claw_start.x, claw.global_position.z - claw_start.z).length()
	_check(moved >= 5.0 and moved <= 7.0, "Claw 2 m from the blast travels 5-7 m (was %.2f)" % moved)
	_check(absf(downed - 1.0) <= 0.1, "Claw is downed 1.0 s (was %.2f)" % downed)
	var brute_moved: float = brute.global_position.distance_to(brute_start)
	_check(brute_moved <= 0.05, "Brute 1 m away stays within 0.05 m (moved %.3f)" % brute_moved)
	_teardown(world)


func test_leaping_pouncer_loses_the_leap() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	player.position = Vector3(0.0, 0.05, 40.0)
	var pouncer: EnemyBase = POUNCER_SCENE.instantiate() as EnemyBase
	pouncer.position = Vector3(2.0, 0.05, 0.0)
	world.add_child(pouncer)
	await _ticks(10)
	# Put it mid-leap towards -x.
	pouncer.set(&"_leap_velocity", Vector3(-12.0, 4.0, 0.0))
	pouncer.call(&"_enter", pouncer.State.LEAP, 1.0)
	await _ticks(3)
	_check(pouncer.get(&"_state") == pouncer.State.LEAP, "setup: pouncer is leaping")
	Events.explosion.emit(Vector3(4.0, 0.3, 0.0), Tune.data.satchel_radius_m, Tune.data.satchel_knockback_force, player)
	await _ticks(2)
	_check(pouncer.get(&"_state") != pouncer.State.LEAP, "blast ends the leap")
	_teardown(world)


func _make_world() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var floor_body: StaticBody3D = _make_box_body(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0))
	world.add_child(floor_body)
	var player: Node3D = PLAYER_SCENE.instantiate()
	player.position = Vector3(0.0, 0.05, 0.0)
	world.add_child(player)
	tree.root.add_child(world)
	await _ticks(8)
	return world


func _make_box_body(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	body.position = pos
	return body


func _make_damageable_target(pos: Vector3, max_hp: float) -> StaticBody3D:
	var body: StaticBody3D = _make_box_body(Vector3(0.6, 0.6, 0.6), pos)
	var dmg: Node = DAMAGEABLE_SCRIPT.new()
	dmg.name = "Damageable"
	dmg.max_health = max_hp
	body.add_child(dmg)
	return body


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _teardown(world: Node3D) -> void:
	Input.action_release(&"satchel")
	world.get_parent().remove_child(world)
	world.free()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
