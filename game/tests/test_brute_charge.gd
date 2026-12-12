extends RefCounted
## Headless tests for the Brute charge (Task #748): it always covers the trigger distance, a dodged
## charge skids for 1.5 s (rear tank exposed, no 2 s stun), a wall still stuns for 2 s, and the
## 0.8 s wind-up shows a dust streak on the floor that is gone afterwards.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1

	func launch(_v: Vector3) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_numbers() -> void:
	var t := Tune.data
	if not is_equal_approx(t.brute_charge_max_m, t.brute_charge_trigger_m + 4.0):
		fail("charge max should be trigger + 4 m, got %s" % t.brute_charge_max_m)
	if not is_equal_approx(t.brute_charge_windup_s, 0.8):
		fail("wind-up should be 0.8 s")


func test_charge_reaches_a_player_20m_away() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -20.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	await _break_drum(brute)
	var ended: Array = []
	brute.connect(&"charge_ended", func(w: bool, d: float) -> void: ended.append([w, d]))
	# The player slips aside as the run starts, so only the distance is measured.
	brute.connect(&"charge_started", func(_dir: Vector3) -> void: target.position = Vector3(30.0, 0.0, -20.0))
	brute.call(&"start_charge_now")
	brute.set("ai_enabled", true)
	await _wait_for(ended, 60 * 8)
	if ended.is_empty():
		fail("the charge never ended")
	elif float(ended[0][1]) < 20.0:
		fail("charge should cover at least 20 m in open floor, ran %s" % ended[0][1])
	_cleanup(root)


func test_dodged_charge_skids_for_1_5s_without_stun() -> void:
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
	brute.connect(&"charge_started", func(_dir: Vector3) -> void: target.position = Vector3(30.0, 0.0, -5.0))
	brute.call(&"start_charge_now")
	brute.set("ai_enabled", true)
	await _wait_for(ended, 60 * 8)
	if ended.is_empty():
		fail("the charge never ended")
		_cleanup(root)
		return
	if bool(ended[0][0]):
		fail("a dodged charge in open floor is not a wall hit")
	if not bool(brute.call(&"is_skidding")):
		fail("a dodged charge should enter the skid")
	var left: float = float(brute.call(&"get_stagger_remaining_s"))
	if left < 1.35 or left > 1.5:
		fail("skid should last 1.5 s (no 2 s wall stun), remaining %s" % left)
	if not is_equal_approx(float(brute.call(&"get_stagger_weakpoint_mult")), 1.0):
		fail("skid weakpoint multiplier should be x1.0")
	var tank: Node = brute.call(&"get_tank_hitbox")
	if not bool(tank.get(&"is_weakpoint")) or float(tank.call(&"hit", 60.0, null)) < 150.0 - 0.01:
		fail("the rear tank must be hittable (x2.5) during the skid")
	await _real_seconds(0.1)
	await _physics_frames(60 * 2)
	if bool(brute.call(&"is_skidding")) or bool(brute.call(&"is_staggered")):
		fail("the skid should be over after 1.5 s (skid %s, left %s, ts %s)" % [brute.call(&"is_skidding"), brute.call(&"get_stagger_remaining_s"), Engine.time_scale])
	_cleanup(root)


func test_wall_hit_still_stuns_for_2s() -> void:
	var root := _make_arena_root()
	_add_wall(root, Vector3(0.0, 1.1, -8.0), Vector3(12.0, 2.2, 1.0))
	var target := _add_target(root, Vector3(0.0, 0.0, -14.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	await _break_drum(brute)
	var ended: Array = []
	brute.connect(&"charge_ended", func(w: bool, d: float) -> void: ended.append([w, d]))
	brute.call(&"start_charge_now")
	brute.set("ai_enabled", true)
	await _wait_for(ended, 60 * 8)
	if ended.is_empty() or not bool(ended[0][0]):
		fail("the charge should end on the wall")
	else:
		var stun: float = float(brute.call(&"get_stagger_remaining_s"))
		if stun < 1.85 or stun > 2.0:
			fail("a wall hit should stun for 2 s, remaining %s" % stun)
		if bool(brute.call(&"is_skidding")):
			fail("a wall hit is a stun, not a skid")
	_cleanup(root)


func test_windup_is_0_8s_with_a_dust_streak_that_goes_away() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -14.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	await _break_drum(brute)
	var windup: Array[float] = [0.0]
	brute.connect(&"charge_windup_started", func(d: float) -> void: windup[0] = d)
	brute.call(&"start_charge_now")
	brute.set("ai_enabled", true)
	if absf(windup[0] - 0.8) > 0.001:
		fail("wind-up should be 0.8 s, got %s" % windup[0])
	var visual: Node = brute.get("_visual")
	# Early in the wind-up there is no streak yet; during the last 0.6 s it is on the floor.
	await _physics_frames(6)
	if visual.find_child("ChargeStreak", true, false) != null:
		fail("the streak should not appear before the last 0.6 s of the wind-up")
	await _physics_frames(30)
	if visual.find_child("ChargeStreak", true, false) == null:
		fail("the dust streak should exist during the wind-up")
	await _physics_frames(60)
	await _frames(2)
	if visual.find_child("ChargeStreak", true, false) != null:
		fail("the dust streak should be gone once the charge runs")
	_cleanup(root)


func _wait_for(list: Array, max_frames: int) -> void:
	var guard: int = 0
	while list.is_empty() and guard < max_frames:
		await _physics_frames(1)
		guard += 1


func _break_drum(brute: Node) -> void:
	var drum: Node = brute.call(&"get_drum_hitbox")
	for _i: int in 3:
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
