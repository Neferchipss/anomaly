extends RefCounted
## Headless tests for Jackal Pouncer (#150): tuning, orbit band, tell timing and parry window,
## melee tokens, bottle burst only in crouch/air, blast hurts enemies and not the player.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PlayerScene := preload("res://player/player.tscn")
const ParryableAttackScript := preload("res://combat/parryable_attack.gd")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")
const BurstScript := preload("res://enemies/jackal_pouncer/pouncer_burst.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var damage_taken: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


func test_health_and_plain_bottle_hit_while_circling() -> void:
	var root := _make_arena()
	var pouncer := _spawn(root, Vector3.ZERO, false)
	await _physics_frames(3)
	if not is_equal_approx(pouncer.health, Tune.data.pouncer_health):
		fail("expected %s HP, got %s" % [Tune.data.pouncer_health, pouncer.health])
	var bottle: Node = pouncer.find_child("BottleL", true, false)
	var bursts := [0]
	pouncer.bottle_burst.connect(func(_id: StringName) -> void: bursts[0] += 1)
	var dealt: float = bottle.call(&"apply_damage", 10.0, null)
	if not is_equal_approx(dealt, 10.0 * Tune.data.weakpoint_multiplier):
		fail("circling bottle hit should deal x%s, dealt %s" % [Tune.data.weakpoint_multiplier, dealt])
	if bursts[0] != 0 or pouncer.get_state() == PouncerScript.State.CORKSCREW:
		fail("a bottle must not burst outside crouch/air")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	_cleanup(root)


func test_orbits_in_band_and_keeps_moving() -> void:
	var root := _make_arena()
	var target := _target(root)
	var pack: Array[PouncerScript] = []
	for i: int in 3:
		var pouncer := _spawn(root, Vector3(-3.0 + 3.0 * i, 0.0, -16.0), true)
		pouncer.set_target(target)
		pouncer.set("_cooldown_left", 1000.0)
		pack.append(pouncer)
	await _physics_frames(180)
	var before: Array[Vector3] = []
	for pouncer: PouncerScript in pack:
		before.append(pouncer.global_position)
	await _physics_frames(30)
	for i: int in pack.size():
		var dist: float = Vector2(pack[i].global_position.x, pack[i].global_position.z).length()
		if dist < Tune.data.pouncer_orbit_min_m - 0.5 or dist > Tune.data.pouncer_orbit_max_m + 0.5:
			fail("pouncer %d settled at %.1f m, outside the orbit band" % [i, dist])
		if pack[i].global_position.distance_to(before[i]) < 1.0:
			fail("pouncer %d stopped circling" % i)
	_cleanup(root)


func test_tell_timing_parry_window_and_leap_damage() -> void:
	var root := _make_arena()
	var target := _target(root)
	var pouncer := _spawn(root, Vector3(0.0, 0.0, -10.0), true)
	pouncer.set_target(target)
	pouncer.set("_cooldown_left", 0.0)
	var ticks := [0]
	var tell_tick := [-1]
	var leap_tick := [-1]
	var seen := {}
	pouncer.tell_started.connect(func(_d: float) -> void:
		tell_tick[0] = ticks[0]
		seen["tell"] = pouncer.is_parry_tell_active()
		seen["early_parry"] = pouncer.is_parryable()
	)
	pouncer.leap_started.connect(func(_p: Vector3) -> void:
		leap_tick[0] = ticks[0]
		seen["parry"] = pouncer.parryable and pouncer.is_parry_tell_active()
	)
	var landed := [false]
	pouncer.landed.connect(func() -> void: landed[0] = true)
	for _i: int in 240:
		await _physics_frames(1)
		ticks[0] += 1
		if landed[0]:
			break
	if tell_tick[0] < 0 or leap_tick[0] < 0 or not landed[0]:
		fail("expected crouch -> leap -> landing (tell=%d leap=%d)" % [tell_tick[0], leap_tick[0]])
		_cleanup(root)
		return
	var tell_s: float = float(leap_tick[0] - tell_tick[0]) / float(Engine.physics_ticks_per_second)
	if absf(tell_s - Tune.data.pouncer_tell_s) > 0.05:
		fail("tell lasted %.3f s, expected %.3f" % [tell_s, Tune.data.pouncer_tell_s])
	# D-008 (c): the crouch starts uncoloured; cyan comes 0.75 s before contact (test_tell_ladder.gd)
	if seen["tell"] or seen["early_parry"] or not seen["parry"]:
		fail("cyan must wait for 0.75 s to contact and parry only open in the air: %s" % seen)
	if not is_equal_approx(target.damage_taken, Tune.data.pouncer_leap_damage):
		fail("leap on a still target should deal %s once, dealt %s" % [Tune.data.pouncer_leap_damage, target.damage_taken])
	if pouncer.parryable or pouncer.is_parry_tell_active() or pouncer.has_attack_token():
		fail("landing must close the parry window, tell and token")
	_cleanup(root)


func test_parry_in_the_air_staggers() -> void:
	var root := _make_arena()
	var target := _target(root)
	var pouncer := _spawn(root, Vector3(0.0, 0.0, -10.0), true)
	pouncer.set_target(target)
	await _physics_frames(3)
	pouncer.start_crouch()
	if pouncer.try_parry(target):
		fail("crouch must not be parryable")
	await _until_state(pouncer, PouncerScript.State.LEAP)
	if not pouncer.try_parry(target):
		fail("leap must be parryable")
	if not is_equal_approx(pouncer.get_stagger_remaining_s(), Tune.data.parry_stagger_s):
		fail("expected %s s stagger, got %s" % [Tune.data.parry_stagger_s, pouncer.get_stagger_remaining_s()])
	if pouncer.is_parryable() or pouncer.has_attack_token():
		fail("parry must clear the window and free the tokens")
	await _physics_frames(40)
	if target.damage_taken > 0.0:
		fail("a parried leap must not hurt")
	_cleanup(root)


func test_leaps_take_melee_tokens_shared_with_claws() -> void:
	var root := _make_arena()
	var pack: Array[PouncerScript] = []
	for i: int in 3:
		pack.append(_spawn(root, Vector3(-5.0 + 5.0 * i, 0.0, -10.0), false))
	await _physics_frames(3)
	var granted: Array[bool] = [pack[0].start_crouch(), pack[1].start_crouch(), pack[2].start_crouch()]
	if granted != ([true, true, false] as Array[bool]):
		fail("melee cap of 2 expected, got %s" % [granted])
	if not pack[0].has_attack_token(PoolScript.AttackKind.MELEE):
		fail("a crouching pouncer holds a MELEE token in AttackTokenPool")
	pack[0].apply_stagger(0.5)
	pack[1].apply_damage(1000.0)
	var pool: PoolScript = pack[0].get_attack_token_pool()
	if pack[0].has_attack_token() or pack[1].has_attack_token() or pool.active_count(PoolScript.AttackKind.MELEE) != 0:
		fail("stagger and death must free tokens")
	# Two Claws holding the shared AttackTokenPool leave no room for a Pouncer.
	var claws: Array[Node] = []
	for i: int in 2:
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		root.add_child(claw)
		if not bool(claw.call(&"request_attack_token", PoolScript.AttackKind.MELEE)):
			fail("claw %d should claim a shared melee token" % i)
		claws.append(claw)
	if pack[2].start_crouch() or pack[2].has_attack_token():
		fail("pouncer must not attack while two claws hold the melee tokens")
	_cleanup(root)


func test_bottle_bursts_in_crouch() -> void:
	await _check_burst(false)


func test_bottle_bursts_in_air() -> void:
	await _check_burst(true)


func test_blast_hurts_enemies_not_player() -> void:
	var root := _make_arena()
	var player := _target(root)
	player.add_to_group(&"player")
	var pouncer := _spawn(root, Vector3.ZERO, false)
	var mate := _spawn(root, Vector3(2.0, 0.0, 0.0), false)
	var far := _spawn(root, Vector3(9.0, 0.0, 0.0), false)
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.position = Vector3(-1.5, 0.0, 0.0)
	root.add_child(claw)
	player.position = Vector3(0.0, 0.0, 1.0)
	await _physics_frames(3)
	var blasts := [0]
	pouncer.exploded.connect(func(_o: Vector3) -> void: blasts[0] += 1)
	# Freeze the corkscrew so the blast goes off where it stands.
	var speed: float = Tune.data.pouncer_corkscrew_speed
	Tune.data.pouncer_corkscrew_speed = 0.0
	pouncer.start_crouch()
	pouncer.find_child("BottleR", true, false).call(&"apply_damage", 1.0, player)
	Tune.data.pouncer_corkscrew_speed = speed
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	await _physics_frames(int(Tune.data.pouncer_corkscrew_s * 60.0) + 5)
	if blasts[0] != 1:
		fail("expected one explosion, got %d" % blasts[0])
	if not mate.is_dead:
		fail("pouncer 2 m away should die in the blast")
	if not bool(claw.get("is_dead")):
		fail("claw 1.5 m away should die in the blast")
	if not is_equal_approx(far.health, Tune.data.pouncer_health):
		fail("pouncer 9 m away must be untouched")
	if player.damage_taken != 0.0:
		fail("the blast must never hurt the player, dealt %s" % player.damage_taken)
	_cleanup(root)


func test_gun_ray_reaches_bottle_from_front_and_back() -> void:
	var root := _make_arena()
	var pouncer := _spawn(root, Vector3.ZERO, false)
	await _physics_frames(5)
	var bottle: Node3D = pouncer.find_child("BottleL", true, false)
	var bottle_hb: Node = bottle.call(&"get_hurtbox") if bottle != null and bottle.has_method(&"get_hurtbox") else null
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var aim: Vector3 = bottle.global_position + bottle.global_basis.y * 0.4
	for z: float in [-10.0, 10.0]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(aim.x, aim.y, z), Vector3(aim.x, aim.y, -z))
		query.collide_with_areas = true
		var hit: Dictionary = space.intersect_ray(query)
		var col: Object = hit.get("collider")
		var hit_bottle: bool = not hit.is_empty() and (col == bottle or col == bottle_hb) and bool(col.get(&"is_weakpoint"))
		if not hit_bottle:
			fail("ray from z=%s should strike a bottle weakpoint, hit %s" % [z, col])
	_cleanup(root)


func test_parryable_contract_with_player() -> void:
	var hitstop_before: float = Tune.data.parry_hitstop_s
	Tune.data.parry_hitstop_s = 0.0
	var root := _make_arena()
	var player: Node3D = PlayerScene.instantiate()
	player.position = Vector3.ZERO
	root.add_child(player)
	player.set_physics_process(false)
	var parry: Node = player.get_node(^"Abilities/Parry")
	parry.set_physics_process(false)
	var health_node: Node = player.get_node(^"Health")
	var parry_events: Array = []
	parry.parry_succeeded.connect(func(attacker: Node) -> void: parry_events.append(attacker))

	var pouncer := _spawn(root, Vector3(0.0, 0.0, -10.0), true)
	pouncer.set_target(player)
	var pouncer_parried := [0]
	pouncer.parried.connect(func(_by: Node, _stagger: float) -> void: pouncer_parried[0] += 1)
	await _physics_frames(3)

	if not pouncer.start_crouch():
		fail("pouncer failed to start crouch against player")
	if not ParryableAttackScript.is_attacking(pouncer):
		fail("crouching pouncer must arm its ParryableAttack")
	await _until_state(pouncer, PouncerScript.State.LEAP)

	# Let the leap reach the player while the player's parry window is open.
	var pressed := false
	for _i: int in 90:
		var flat_dist: float = Vector2(
			pouncer.global_position.x - player.global_position.x,
			pouncer.global_position.z - player.global_position.z
		).length()
		if not pressed and flat_dist <= Tune.data.pouncer_hit_reach_m + 1.0:
			pressed = parry.press()
		parry.step(1.0 / 60.0)
		await _physics_frames(1)
		if pouncer_parried[0] > 0:
			break
	if pouncer_parried[0] != 1 or parry_events.size() != 1 or parry_events[0] != pouncer:
		fail("player parry should stagger leaping pouncer via ParryableAttack (events=%s, pouncer=%d)" % [parry_events, pouncer_parried[0]])
	if not is_equal_approx(float(health_node.get(&"health")), Tune.data.player_max_health):
		fail("parried leap must not damage the player")
	if not pouncer.is_staggered() or pouncer.get_stagger_remaining_s() <= 1.0:
		fail("parried pouncer must enter %s s stagger" % Tune.data.parry_stagger_s)

	# Remove first pouncer so it doesn't physically block pouncer2's leap arc.
	pouncer.get_parent().remove_child(pouncer)
	pouncer.free()
	_reset_tokens()

	# Unparried leap must deal damage once after late grace (no double-intercept).
	var pouncer2 := _spawn(root, Vector3(0.0, 0.0, -10.0), true)
	pouncer2.set_target(player)
	parry.reset()
	await _physics_frames(3)
	if not pouncer2.start_crouch():
		fail("pouncer2 failed to start crouch against player")
	await _until_state(pouncer2, PouncerScript.State.LEAP)
	var struck := [0]
	pouncer2.leap_struck.connect(func(hit: bool) -> void:
		if hit:
			struck[0] += 1
	)
	for _i: int in 120:
		parry.step(1.0 / 60.0)
		await _physics_frames(1)
		if struck[0] > 0:
			break
	var expected_hp: float = Tune.data.player_max_health - Tune.data.pouncer_leap_damage
	if struck[0] != 1 or not is_equal_approx(float(health_node.get(&"health")), expected_hp):
		fail("unparried leap should hit player once for %s (hp=%s, struck=%d)" % [Tune.data.pouncer_leap_damage, health_node.get(&"health"), struck[0]])
	Tune.data.parry_hitstop_s = hitstop_before
	_cleanup(root)


func _check_burst(airborne: bool) -> void:
	var root := _make_arena()
	var target := _target(root)
	var pouncer := _spawn(root, Vector3(0.0, 0.0, -10.0), true)
	pouncer.set_target(target)
	await _physics_frames(3)
	pouncer.start_crouch()
	if airborne:
		await _until_state(pouncer, PouncerScript.State.LEAP)
		await _physics_frames(8)
	var kills: Array = []
	var on_killed := func(enemy: Node, by_wp: bool) -> void:
		if enemy == pouncer:
			kills.append(by_wp)
	Events.enemy_killed.connect(on_killed)
	var bursts: Array = []
	pouncer.bottle_burst.connect(func(id: StringName) -> void: bursts.append(id))
	# 1 damage: any hit on a volatile bottle bursts it.
	pouncer.find_child("BottleR", true, false).call(&"apply_damage", 1.0, null)
	if bursts != [&"bottle_right"] or pouncer.get_state() != PouncerScript.State.CORKSCREW:
		fail("expected right bottle burst and corkscrew, got %s state %d" % [bursts, pouncer.get_state()])
	if pouncer.parryable or pouncer.has_attack_token() or pouncer.apply_damage(10.0) != 0.0:
		fail("a corkscrewing pouncer is out of the fight")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	await _physics_frames(int(Tune.data.pouncer_corkscrew_s * 60.0) + 5)
	if kills != [true]:
		fail("expected one enemy_killed(by_weakpoint = true), got %s" % [kills])
	if target.damage_taken != 0.0:
		fail("burst pouncer must not damage the target")
	Events.enemy_killed.disconnect(on_killed)
	_cleanup(root)


func _make_arena() -> Node3D:
	_reset_tokens()
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _target(root: Node3D) -> DummyTarget:
	var target := DummyTarget.new()
	root.add_child(target)
	return target


func _spawn(root: Node3D, at: Vector3, ai: bool) -> PouncerScript:
	var pouncer: PouncerScript = PouncerScene.instantiate()
	pouncer.ai_enabled = ai
	pouncer.position = at
	root.add_child(pouncer)
	return pouncer


func _until_state(pouncer: PouncerScript, state: PouncerScript.State) -> void:
	for _i: int in 90:
		if pouncer.get_state() == state:
			return
		await _physics_frames(1)
	fail("never reached state %d" % state)


func _reset_tokens() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pool: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")


func _cleanup(root: Node) -> void:
	_reset_tokens()
	root.get_parent().remove_child(root)
	root.free()


func _physics_frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


## #1175: the burst corkscrews its bottle off, blows, and frees itself inside 1.5 s without
## leaving a node anywhere but under itself.
func test_burst_frees_itself_and_stays_in_its_subtree() -> void:
	var root := _make_arena()
	var children_before: int = root.get_child_count()
	var burst: Node3D = BurstScript.new()
	burst.set(&"bottle_flight_s", 0.4)
	root.add_child(burst)
	var tree := Engine.get_main_loop() as SceneTree
	await _physics_frames(2)
	if root.get_child_count() != children_before + 1:
		fail("the burst must add exactly one node next to itself, got %d" % (root.get_child_count() - children_before))
	var bottle: Node3D = burst.get(&"_bottle")
	if bottle == null or not bottle.visible:
		fail("the bottle should be flying in the first moments")
	var started: int = Time.get_ticks_msec()
	while is_instance_valid(burst) and not burst.is_queued_for_deletion() and Time.get_ticks_msec() - started < 1500:
		await tree.process_frame
	if is_instance_valid(burst) and not burst.is_queued_for_deletion():
		fail("the burst should free itself within 1.5 s")
	_cleanup(root)
