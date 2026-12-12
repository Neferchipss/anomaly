extends RefCounted
## Headless tests for Jackal Claw (Task #125, migrated onto shared EnemyBase / Damageable / AttackTokenPool in #222):
## HP/tuning, mask weakpoint ×2.5 kill & signals, raycast intercept, half-ring pack spacing,
## global melee attack-token cap, 2-swipe cyan telegraph timing, and parry stagger hook.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ClawScript := preload("res://enemies/jackal_claw/jackal_claw.gd")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var damage_taken: float = 0.0
	var hits: int = 0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount
		hits += 1


func fail(msg: String) -> void:
	_failed.append(msg)


func test_hp_and_speed_from_tuning() -> void:
	var root := _make_arena_root()
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	root.add_child(claw)
	await _frames(2)

	var expected_hp: float = Tune.data.jackal_claw_max_health
	if not is_equal_approx(float(claw.get("max_health")), expected_hp):
		fail("expected max_health %s, got %s" % [expected_hp, claw.get("max_health")])
	if not is_equal_approx(float(claw.get("health")), expected_hp):
		fail("expected starting health %s, got %s" % [expected_hp, claw.get("health")])
	if Tune.data.jackal_claw_run_speed >= Tune.data.player_run_speed:
		fail("expected jackal_claw_run_speed (%s) < player_run_speed (%s)" % [
			Tune.data.jackal_claw_run_speed, Tune.data.player_run_speed
		])

	var killed_events: Array = []
	var on_killed := func(enemy: Node, by_wp: bool) -> void:
		if enemy == claw:
			killed_events.append(by_wp)
	Events.enemy_killed.connect(on_killed)

	var body_hb: Node = claw.get_node(^"BodyHurtbox")
	var dealt1: float = float(body_hb.call(&"hit", 30.0, null))
	if not is_equal_approx(dealt1, 30.0) or not is_equal_approx(float(claw.get("health")), 30.0):
		fail("expected body hit to deal 30 and leave 30 HP, got dealt=%s hp=%s" % [dealt1, claw.get("health")])
	if not killed_events.is_empty():
		fail("body hit at half HP should not emit enemy_killed")

	var dealt2: float = float(body_hb.call(&"hit", 30.0, null))
	if not is_equal_approx(dealt2, 30.0) or not bool(claw.get("is_dead")):
		fail("expected second 30 dmg body hit to kill, got dealt=%s dead=%s" % [dealt2, claw.get("is_dead")])
	if killed_events.size() != 1 or killed_events[0] != false:
		fail("expected one enemy_killed(claw, false), got %s" % [killed_events])

	Events.enemy_killed.disconnect(on_killed)
	_cleanup(root)


func test_mask_weakpoint_multiplier_kill_and_signals() -> void:
	var root := _make_arena_root()
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	root.add_child(claw)
	await _frames(2)

	var mask: Node = claw.get_node_or_null(^"MaskHitbox")
	if mask == null:
		fail("JackalClaw missing MaskHitbox child")
		_cleanup(root)
		return
	if not bool(mask.get("is_weakpoint")):
		fail("MaskHitbox.is_weakpoint should be true")

	var dmg_records: Array = []
	claw.connect(&"damaged", func(dmg: float, _src: Node, is_wp: bool) -> void:
		dmg_records.append({"damage": dmg, "is_weakpoint": is_wp})
	)
	var killed_records: Array = []
	var on_killed := func(enemy: Node, by_wp: bool) -> void:
		if enemy == claw:
			killed_records.append(by_wp)
	Events.enemy_killed.connect(on_killed)

	# 10 * 2.5 = 25 damage -> 35 HP left.
	var mult: float = Tune.data.weakpoint_multiplier
	var dealt1: float = float(mask.call(&"hit", 10.0, null))
	if not is_equal_approx(dealt1, 10.0 * mult):
		fail("expected mask hit to deal %s (×%s), got %s" % [10.0 * mult, mult, dealt1])
	if not is_equal_approx(float(claw.get("health")), Tune.data.jackal_claw_max_health - 10.0 * mult):
		fail("unexpected health after weakpoint hit: %s" % claw.get("health"))
	if dmg_records.size() != 1 or not bool(dmg_records[0]["is_weakpoint"]):
		fail("expected claw.damaged with is_weakpoint=true, got %s" % [dmg_records])

	# 20 * 2.5 = 50 -> clamped to 35 remaining HP -> kills with by_weakpoint=true.
	var dealt2: float = float(mask.call(&"hit", 20.0, null))
	if not is_equal_approx(dealt2, 35.0):
		fail("expected killing mask hit to clamp dealt to remaining 35.0, got %s" % dealt2)
	if not bool(claw.get("is_dead")):
		fail("expected JackalClaw to be dead after lethal mask weakpoint hit")
	if killed_records.size() != 1 or killed_records[0] != true:
		fail("expected one Events.enemy_killed(claw, true), got %s" % [killed_records])

	# Subsequent hits on a corpse must deal 0 and not re-emit enemy_killed.
	var dealt3: float = float(mask.call(&"hit", 30.0, null))
	if not is_equal_approx(dealt3, 0.0) or killed_records.size() != 1:
		fail("dead JackalClaw should ignore further damage (dealt=%s kills=%d)" % [dealt3, killed_records.size()])

	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	Events.enemy_killed.disconnect(on_killed)
	_cleanup(root)


func test_mask_hitbox_raycast_kills_with_pistol_damage() -> void:
	var root := _make_arena_root()
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(claw)
	await _physics_frames(3)

	var mask: Node3D = claw.get_node(^"MaskHitbox") as Node3D
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var ray_origin: Vector3 = mask.global_position + Vector3(0.0, 0.0, -10.0)
	var ray_end: Vector3 = mask.global_position + Vector3(0.0, 0.0, 2.0)
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		fail("10 m frontal raycast missed JackalClaw MaskHitbox")
		_cleanup(root)
		return
	if hit["collider"] != mask:
		fail("expected frontal mask raycast to hit MaskHitbox first, hit %s" % hit["collider"])

	var killed_by_wp := [false]
	var on_killed := func(enemy: Node, by_wp: bool) -> void:
		if enemy == claw:
			killed_by_wp[0] = by_wp
	Events.enemy_killed.connect(on_killed)

	# Pistol shot (30 dmg) × 2.5 = 75 >= 60 HP -> 1-shot mask kill.
	hit["collider"].call(&"hit", Tune.data.pistol_damage, null)
	if not bool(claw.get("is_dead")) or not killed_by_wp[0]:
		fail("expected 30 dmg pistol shot on MaskHitbox to kill via weakpoint")

	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	Events.enemy_killed.disconnect(on_killed)
	_cleanup(root)


func test_half_ring_pack_spacing_and_token_cap() -> void:
	var root := _make_arena_root()
	var pool: AttackTokenPoolScript = root.get_node(^"AttackTokenPool") as AttackTokenPoolScript
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(target)

	var pack: Array[Node3D] = []
	for i: int in 5:
		var claw: Node3D = ClawScene.instantiate()
		# Start clustered tightly 10 m ahead of the target so the pack must rush and fan out.
		claw.position = Vector3(-0.8 + float(i) * 0.4, 0.0, -10.0)
		root.add_child(claw)
		claw.call(&"set_attack_token_pool", pool)
		claw.call(&"set_target", target)
		pack.append(claw)

	var max_simultaneous_tokens: int = 0
	for _tick: int in 115:
		await _physics_frames(1)
		max_simultaneous_tokens = maxi(max_simultaneous_tokens, pool.active_count(AttackTokenPoolScript.AttackKind.MELEE))

	var avg_dist: float = 0.0
	var angles: Array[float] = []
	var min_pair_dist: float = 999.0
	for i: int in pack.size():
		var pos_i: Vector3 = pack[i].global_position
		var flat_i := Vector2(pos_i.x - target.global_position.x, pos_i.z - target.global_position.z)
		avg_dist += flat_i.length()
		angles.append(atan2(flat_i.x, -flat_i.y))
		for j: int in range(i + 1, pack.size()):
			var pos_j: Vector3 = pack[j].global_position
			var d: float = Vector2(pos_i.x - pos_j.x, pos_i.z - pos_j.z).length()
			min_pair_dist = minf(min_pair_dist, d)
	avg_dist /= float(pack.size())

	if avg_dist > 5.5:
		fail("pack failed to rush target (avg_dist=%.2f m from 10 m start)" % avg_dist)
	if min_pair_dist < 0.85:
		fail("pack stacked instead of spacing apart (min_pair_dist=%.2f m)" % min_pair_dist)

	angles.sort()
	var angular_span_deg: float = rad_to_deg(angles[angles.size() - 1] - angles[0])
	if angular_span_deg < 60.0:
		fail("pack did not fan into a half-ring (angular_span=%.1f deg)" % angular_span_deg)
	if angular_span_deg > 200.0:
		fail("pack wrapped past a front half-ring (angular_span=%.1f deg)" % angular_span_deg)

	if max_simultaneous_tokens > Tune.data.enemy_attack_tokens_melee:
		fail("melee token cap exceeded: max=%d limit=%d" % [
			max_simultaneous_tokens, Tune.data.enemy_attack_tokens_melee
		])

	_cleanup(root)


func test_two_swipe_telegraph_timing_and_damage() -> void:
	var root := _make_arena_root()
	var pool: AttackTokenPoolScript = root.get_node(^"AttackTokenPool") as AttackTokenPoolScript
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(target)

	var claw: Node3D = ClawScene.instantiate()
	claw.position = Vector3(0.0, 0.0, -2.4)
	root.add_child(claw)
	claw.call(&"set_attack_token_pool", pool)
	claw.call(&"set_target", target)

	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var sim_clock: Array[float] = [0.0]
	var tell_starts: Dictionary = {}
	var tell_durations: Dictionary = {}
	var struck_indices: Array[int] = []
	var saw_parryable_during_tell: Dictionary = {}

	claw.connect(&"swipe_tell_started", func(idx: int, _dur: float) -> void:
		tell_starts[idx] = sim_clock[0]
		saw_parryable_during_tell[idx] = (
			bool(claw.call(&"is_parryable"))
			and bool(claw.call(&"is_cyan_tell_active"))
			and bool(claw.call(&"is_parry_tell_active"))
		)
	)
	claw.connect(&"swipe_tell_ended", func(idx: int, _was_parried: bool) -> void:
		if tell_starts.has(idx):
			tell_durations[idx] = sim_clock[0] - float(tell_starts[idx])
	)
	claw.connect(&"swipe_struck", func(idx: int, _did_hit: bool) -> void:
		struck_indices.append(idx)
	)

	# Full 2-swipe combo = 0.50 + 0.10 + 0.22 + 0.50 + 0.10 = 1.42 s; run 1.9 s.
	var max_ticks: int = int(ceil(1.9 / dt))
	for _tick: int in max_ticks:
		await _physics_frames(1)
		sim_clock[0] += dt
		if struck_indices.size() >= 2 and int(claw.call(&"get_state")) == ClawScript.State.RECOVERY:
			break

	var expected_tell: float = Tune.data.jackal_claw_swipe_tell_s
	for swipe_idx: int in [1, 2]:
		if not tell_durations.has(swipe_idx):
			fail("swipe %d cyan tell did not run" % swipe_idx)
		else:
			var dur: float = float(tell_durations[swipe_idx])
			if absf(dur - expected_tell) > 0.09:
				fail("swipe %d tell duration %.3fs outside expected %.3fs ±0.09s" % [swipe_idx, dur, expected_tell])
		if not bool(saw_parryable_during_tell.get(swipe_idx, false)):
			fail("swipe %d was not parryable / cyan tell active at tell start" % swipe_idx)

	if struck_indices != [1, 2]:
		fail("expected 2-swipe combo strikes [1, 2], got %s" % [struck_indices])

	var expected_dmg: float = Tune.data.jackal_claw_swipe_damage * 2.0
	if not is_equal_approx(target.damage_taken, expected_dmg):
		fail("expected target to take %.1f dmg from 2 swipes, got %.1f" % [expected_dmg, target.damage_taken])

	if bool(claw.call(&"has_attack_token")):
		fail("JackalClaw did not release melee token after completing 2-swipe combo")

	_cleanup(root)


func test_parry_interrupts_swipe_staggers_and_boosts_weakpoint() -> void:
	var root := _make_arena_root()
	var pool: AttackTokenPoolScript = root.get_node(^"AttackTokenPool") as AttackTokenPoolScript
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(target)

	var claw: Node3D = ClawScene.instantiate()
	claw.position = Vector3(0.0, 0.0, -2.4)
	root.add_child(claw)
	claw.call(&"set_attack_token_pool", pool)
	claw.call(&"set_target", target)

	var parried_stagger := [0.0]
	claw.connect(&"parried", func(_parrier: Node, stagger_s: float) -> void:
		parried_stagger[0] = stagger_s
	)

	for _tick: int in 15:
		await _physics_frames(1)
		if bool(claw.call(&"is_parryable")):
			break

	if not bool(claw.call(&"is_parryable")):
		fail("JackalClaw did not enter parryable swipe tell at melee range")
		_cleanup(root)
		return

	var ok: bool = bool(claw.call(&"try_parry", target))
	if not ok:
		fail("try_parry returned false during active cyan swipe tell")
	if not is_equal_approx(parried_stagger[0], Tune.data.parry_stagger_s):
		fail("expected parried stagger %.2fs, got %.2fs" % [Tune.data.parry_stagger_s, parried_stagger[0]])
	if not bool(claw.call(&"is_staggered")) or bool(claw.call(&"is_parryable")) or bool(claw.call(&"is_cyan_tell_active")) or bool(claw.call(&"is_parry_tell_active")):
		fail("parried JackalClaw should be staggered with cyan tell cleared")
	if bool(claw.call(&"has_attack_token")):
		fail("parried JackalClaw should release melee token immediately")

	# Weakpoint damage during parry stagger gets extra ×2 (×5 total: 10 * 2.5 * 2.0 = 50.0).
	var expected_stagger_wp: float = 10.0 * Tune.data.weakpoint_multiplier * Tune.data.parry_weakpoint_mult
	var preview: float = float(claw.call(&"damage_for", 10.0, true))
	if not is_equal_approx(preview, expected_stagger_wp):
		fail("expected parry-staggered weakpoint damage %.1f, got %.1f" % [expected_stagger_wp, preview])

	_cleanup(root)


## A player whose parry lands as the swipe connects: `apply_damage` parries the attacker (#1593).
class ParryingTarget:
	extends Node3D
	var parries: int = 0

	func apply_damage(_amount: float, source: Node = null) -> void:
		if source != null and source.has_method(&"try_parry") and bool(source.call(&"try_parry", self)):
			parries += 1


func test_parry_on_the_strike_tick_clears_the_cyan_arc() -> void:
	var root := _make_arena_root()
	var pool: AttackTokenPoolScript = root.get_node(^"AttackTokenPool") as AttackTokenPoolScript
	var target := ParryingTarget.new()
	root.add_child(target)
	var claw: Node3D = ClawScene.instantiate()
	claw.position = Vector3(0.0, 0.0, -1.6)
	root.add_child(claw)
	claw.call(&"set_attack_token_pool", pool)
	claw.call(&"set_target", target)
	var visual: Node = claw.get(&"_visual")
	for _tick: int in 240:
		await _physics_frames(1)
		if target.parries > 0:
			break
	if target.parries == 0:
		fail("setup: the swipe never reached the parrying target")
		_cleanup(root)
		return
	if not bool(claw.call(&"is_staggered")):
		fail("a parried Claw should be staggered")
	if bool(visual.call(&"is_tell_visible")):
		fail("a parried Claw kept its cyan slash arc on")
	claw.set(&"ai_enabled", false) # no fresh combo: any arc after the stagger is the stale one
	for _tick: int in int(ceil((Tune.data.parry_stagger_s + 0.2) * Engine.physics_ticks_per_second)):
		await _physics_frames(1)
		if not bool(claw.call(&"is_staggered")):
			break
	if bool(claw.call(&"is_staggered")):
		fail("setup: the parry stagger never ended")
	if bool(visual.call(&"is_tell_visible")):
		fail("the cyan arc came back after the stagger ended without a new tell")
	_cleanup(root)


func test_claw_below_a_ledge_does_not_start_a_swipe() -> void:
	for case: Dictionary in [{"y": 5.0, "should_attack": false}, {"y": 0.0, "should_attack": true}]:
		var root := _make_arena_root()
		var pool: AttackTokenPoolScript = root.get_node(^"AttackTokenPool") as AttackTokenPoolScript
		var target := DummyTarget.new()
		target.position = Vector3(0.0, float(case["y"]), 0.0)
		root.add_child(target)
		var claw: Node3D = ClawScene.instantiate()
		claw.position = Vector3(0.0, 0.0, -2.0)
		root.add_child(claw)
		claw.call(&"set_attack_token_pool", pool)
		claw.call(&"set_target", target)
		var told: bool = false
		var took_token: bool = false
		for _tick: int in 30:
			await _physics_frames(1)
			told = told or bool(claw.call(&"is_cyan_tell_active"))
			took_token = took_token or pool.active_count(AttackTokenPoolScript.AttackKind.MELEE) > 0
		if bool(case["should_attack"]):
			if not told or not took_token:
				fail("a Claw 2 m away at the same height should tell and take a token (told=%s token=%s)" % [told, took_token])
		elif told or took_token:
			fail("a Claw 5 m below its target started a swipe (told=%s token=%s)" % [told, took_token])
		_cleanup(root)


func _make_arena_root() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.process_frame


func _physics_frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
