extends RefCounted
## Headless tests for the Brute, part 2 (Task #395): no Charge before the drum breaks, a Charge into
## a wall stuns for 2 s (a miss ends after ~26 m), the backhand is parryable and the stomp is not,
## the rear tank detonates at ~300 weakpoint damage for ~25% HP and a 3 s stagger, and the gatling
## sweep is blocked by a pier or wall between the muzzle and the player.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0
	var launches: int = 0

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1

	func launch(_v: Vector3) -> void:
		launches += 1


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_charge_before_drum_breaks() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -12.0))
	var brute: Node3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	if bool(brute.call(&"start_charge_now")):
		fail("start_charge_now must refuse while the drum is intact")
	await _physics_frames(60 * 8)
	if int(brute.call(&"get_charges_started")) != 0:
		fail("the Brute charged before its drum broke")
	_cleanup(root)


func test_charge_into_wall_stuns_for_2s() -> void:
	var root := _make_arena_root()
	_add_wall(root, Vector3(0.0, 1.1, -8.0), Vector3(12.0, 2.2, 1.0))
	var target := _add_target(root, Vector3(0.0, 0.0, -14.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	await _break_drum(brute)
	var windup: Array[float] = [0.0]
	var ended: Array = []
	brute.connect(&"charge_windup_started", func(d: float) -> void: windup[0] = d)
	brute.connect(&"charge_ended", func(w: bool, d: float) -> void: ended.append([w, d]))
	if not bool(brute.call(&"start_charge_now")):
		fail("the Brute should be able to charge once the drum is broken")
		_cleanup(root)
		return
	brute.set("ai_enabled", true)
	var guard: int = 0
	while ended.is_empty() and guard < 60 * 6:
		await _physics_frames(1)
		guard += 1
	if absf(windup[0] - 0.9) > 0.05:
		fail("charge wind-up should be ~0.9 s, got %s" % windup[0])
	if ended.is_empty():
		fail("the charge never ended")
		_cleanup(root)
		return
	if not bool(ended[0][0]):
		fail("the charge should have ended on the wall")
	var stun: float = float(brute.call(&"get_stagger_remaining_s"))
	if not bool(brute.call(&"is_staggered")) or stun < 1.85 or stun > 2.0:
		fail("a wall hit should stun for 2 s, remaining %s" % stun)
	if float(brute.position.z) < -7.0:
		fail("the Brute got through the wall (z=%s)" % brute.position.z)
	await _physics_frames(60 * 2 + 10)
	if bool(brute.call(&"is_staggered")):
		fail("the stun should be over after 2 s")
	_cleanup(root)


func test_charge_that_misses_ends_after_about_26m() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -12.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	await _break_drum(brute)
	var ended: Array = []
	brute.connect(&"charge_ended", func(w: bool, d: float) -> void: ended.append([w, d]))
	# The player dodges aside the moment the Brute commits to the run.
	brute.connect(&"charge_started", func(_dir: Vector3) -> void: target.position = Vector3(30.0, 0.0, -5.0))
	brute.call(&"start_charge_now")
	brute.set("ai_enabled", true)
	var guard: int = 0
	while ended.is_empty() and guard < 60 * 6:
		await _physics_frames(1)
		guard += 1
	if ended.is_empty():
		fail("the charge never ended")
	else:
		if bool(ended[0][0]):
			fail("a charge across an empty arena should not report a wall hit")
		var d: float = float(ended[0][1])
		if d < 25.0 or d > 27.5:
			fail("a miss should end after ~26 m, ran %s" % d)
		if float(brute.call(&"get_stagger_remaining_s")) > 1.6:
			fail("a charge that hits nothing must not stun the Brute (only the 1.5 s skid)")
	_cleanup(root)


func test_backhand_is_parryable_and_stomp_is_not() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -2.4))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	if bool(brute.call(&"is_parryable")):
		fail("an idle Brute is not parryable")
	if not bool(brute.call(&"start_backhand_now")):
		fail("backhand should start with a melee token free")
		_cleanup(root)
		return
	if not bool(brute.call(&"is_parryable")) or not bool(brute.call(&"is_parry_tell_active")):
		fail("the backhand must show the cyan tell and be parryable")
	if not bool(brute.call(&"try_parry", null)):
		fail("try_parry should succeed during the backhand tell")
	var stagger: float = float(brute.call(&"get_stagger_remaining_s"))
	if not bool(brute.call(&"is_staggered")) or absf(stagger - 1.0) > 0.1:
		fail("a parried backhand should stagger ~1 s, got %s" % stagger)
	if bool(brute.call(&"is_parry_tell_active")):
		fail("the cyan tell must end on a parry")
	brute.call(&"end_stagger")

	# An unparried backhand lands.
	brute.set("ai_enabled", true)
	if not bool(brute.call(&"start_backhand_now")):
		fail("second backhand should start")
	var guard: int = 0
	while target.hits == 0 and guard < 60 * 2:
		await _physics_frames(1)
		guard += 1
	if target.hits != 1:
		fail("an unparried backhand should hit once, hits=%s" % target.hits)

	# Stomp: ring tell, never parryable, knocks back.
	await _physics_frames(60)
	brute.set("ai_enabled", false)
	target.position = Vector3(0.0, 0.0, 2.5)
	brute.set("_melee_cooldown_left", 0.0)
	var tell_s: Array[float] = [0.0]
	brute.connect(&"stomp_tell_started", func(d: float) -> void: tell_s[0] = d)
	var hits_before: int = target.hits
	if not bool(brute.call(&"start_stomp_now")):
		fail("stomp should start")
		_cleanup(root)
		return
	brute.set("ai_enabled", true)
	if absf(tell_s[0] - 0.9) > 0.05:
		fail("stomp tell should be ~0.9 s, got %s" % tell_s[0])
	if bool(brute.call(&"is_parryable")) or bool(brute.call(&"is_parry_tell_active")):
		fail("the stomp must not be parryable or cyan")
	if bool(brute.call(&"try_parry", null)):
		fail("try_parry must fail on the stomp")
	guard = 0
	while target.hits == hits_before and guard < 60 * 2:
		await _physics_frames(1)
		guard += 1
	if target.hits != hits_before + 1 or target.launches < 1:
		fail("the stomp should hit and knock the player back (hits +%s, launches %s)" % [
			target.hits - hits_before, target.launches
		])
	_cleanup(root)


func test_rear_tank_detonates_at_390() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -12.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	var tank: Node = brute.call(&"get_tank_hitbox")
	if not bool(tank.get(&"is_weakpoint")):
		fail("the rear tank must be a weakpoint")
	var blasts: Array[float] = []
	brute.connect(&"tank_detonated", func(d: float) -> void: blasts.append(d))
	var d1: float = float(tank.call(&"hit", 60.0, null))
	await _real_seconds(0.08)
	if not is_equal_approx(d1, 150.0):
		fail("tank hits should be x2.5 (150 from 60), got %s" % d1)
	if not blasts.is_empty() or bool(brute.call(&"is_tank_detonated")):
		fail("the tank went off early")
	var max_hp: float = float(brute.get("max_health"))
	tank.call(&"hit", 60.0, null)
	await _real_seconds(0.08)
	if not blasts.is_empty():
		fail("the tank went off at 300")
	tank.call(&"hit", 36.0, null)
	await _real_seconds(0.08)
	if not bool(brute.call(&"is_tank_detonated")) or blasts.size() != 1:
		fail("the tank should detonate at 390 weakpoint damage (taken %s)" % tank.get(&"weakpoint_damage_taken"))
	else:
		if absf(blasts[0] - max_hp * 0.25) > 1.0:
			fail("the blast should be ~25%% of max HP (%s), got %s" % [max_hp * 0.25, blasts[0]])
		var health: float = float(brute.get("health"))
		if absf(health - (max_hp - 390.0 - blasts[0])) > 1.0:
			fail("health should be %s after 390 + blast, got %s" % [max_hp - 390.0 - blasts[0], health])
	var stagger: float = float(brute.call(&"get_stagger_remaining_s"))
	if stagger < 2.85 or stagger > 3.0:
		fail("the detonation should stagger ~3 s, got %s" % stagger)
	brute.call(&"end_stagger")
	if not bool(tank.get(&"is_weakpoint")):
		fail("the tank stump must stay a weakpoint")
	var after: float = float(tank.call(&"hit", 10.0, null))
	await _real_seconds(0.08)
	if not is_equal_approx(after, 25.0):
		fail("the stump should still take x2.5 (25 from 10), got %s" % after)
	if blasts.size() != 1:
		fail("the tank must only detonate once, got %s blasts" % blasts.size())
	_cleanup(root)


func test_13_pistol_weakpoint_hits_break_drum_then_tank_and_kill() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -12.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	var drum: Node = brute.call(&"get_drum_hitbox")
	var tank: Node = brute.call(&"get_tank_hitbox")
	var shot: float = Tune.data.pistol_damage
	for i in 6:
		drum.call(&"hit", shot, null)
		await _real_seconds(0.08)
	if bool(brute.call(&"is_drum_broken")):
		fail("the drum should survive 6 pistol hits")
	drum.call(&"hit", shot, null)
	await _real_seconds(0.08)
	if not bool(brute.call(&"is_drum_broken")):
		fail("the 7th pistol hit should break the drum")
	if float(brute.get("health")) <= 0.0:
		fail("the Brute should be alive after the drum breaks")
	brute.call(&"end_stagger")
	for i in 5:
		tank.call(&"hit", shot, null)
		await _real_seconds(0.08)
	if bool(brute.call(&"is_tank_detonated")) or float(brute.get("health")) <= 0.0:
		fail("after 5 tank hits the tank should be intact and the Brute alive")
	tank.call(&"hit", shot, null)
	await _real_seconds(0.08)
	if not bool(brute.call(&"is_tank_detonated")):
		fail("the 6th pistol hit should detonate the tank")
	if float(brute.get("health")) > 0.0:
		fail("the tank blast should kill the Brute (health %s)" % brute.get("health"))
	_cleanup(root)


func test_gatling_is_blocked_by_cover() -> void:
	# Control: open ground, the sweep hits.
	var open_hits: int = await _count_gatling_hits(false)
	if open_hits < 1:
		fail("control: the gatling should hit an exposed player, hits=%s" % open_hits)
	# A 2.2 m pier between the Brute and the player blocks every tick.
	var cover_hits: int = await _count_gatling_hits(true)
	if cover_hits != 0:
		fail("a 2.2 m pier should block the gatling, but %s ticks landed" % cover_hits)


func _count_gatling_hits(with_pier: bool) -> int:
	var root := _make_arena_root()
	if with_pier:
		_add_wall(root, Vector3(0.0, 1.1, -7.0), Vector3(3.0, 2.2, 1.0))
	var target := _add_target(root, Vector3(0.0, 0.0, -12.0))
	var brute: Node3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	var fired: Array[int] = [0]
	brute.connect(&"gatling_fired", func(_y: float, _h: bool) -> void: fired[0] += 1)
	for _f: int in 60 * 6:
		await _physics_frames(1)
	if fired[0] < 5:
		fail("the sweep should have fired ticks (with_pier=%s), fired %s" % [with_pier, fired[0]])
	var hits: int = target.hits
	_cleanup(root)
	return hits


func _break_drum(brute: Node) -> void:
	var drum: Node = brute.call(&"get_drum_hitbox")
	for _i: int in 4:
		drum.call(&"hit", 60.0, null)
		await _real_seconds(0.06)
	if not bool(brute.call(&"is_drum_broken")):
		fail("test setup: drum should be broken")
	brute.call(&"end_stagger")


func _add_wall(root: Node3D, pos: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.position = pos
	wall.add_child(shape)
	root.add_child(wall)


func _add_target(root: Node3D, pos: Vector3) -> DummyTarget:
	var target := DummyTarget.new()
	target.position = pos
	root.add_child(target)
	return target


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
	box.size = Vector3(120.0, 1.0, 120.0)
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
