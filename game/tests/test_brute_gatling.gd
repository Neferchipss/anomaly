extends RefCounted
## Headless tests for the Brute's tracking gatling (Task #747): a stationary player at 15 m takes
## 20-35 damage per sweep, one strafing at 8 m/s takes 18 or less (#2253: it tracks harder), 2.2 m cover takes 0, the sweep
## lasts 2.0 s and the aim never turns faster than 30 deg/s. #1602: the drawn tracer tilts toward a
## target above the Brute and stays level on flat ground; the damage does not change.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var damage: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage += amount

	func launch(_v: Vector3) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func test_stationary_takes_20_to_35() -> void:
	var r: Dictionary = await _run_sweep(0.0, false)
	print("[gatling table] stationary 15 m: %s damage" % r.damage)
	if r.damage < 20.0 or r.damage > 35.0:
		fail("stationary player should take 20-35 per sweep, took %s" % r.damage)


func test_strafing_takes_less_than_standing() -> void:
	var worst: float = 0.0
	for speed: float in [8.0, -8.0]:
		var r: Dictionary = await _run_sweep(speed, false)
		print("[gatling table] strafing %s m/s: %s damage" % [speed, r.damage])
		worst = maxf(worst, r.damage)
	if worst > 18.0:
		fail("a player strafing at 8 m/s should take 18 or less, took %s" % worst)


func test_cover_takes_zero() -> void:
	var r: Dictionary = await _run_sweep(0.0, true)
	print("[gatling table] behind 2.2 m cover: %s damage" % r.damage)
	if r.damage != 0.0:
		fail("2.2 m cover should block everything, took %s" % r.damage)


func test_sweep_lasts_2s_and_aim_turns_at_most_30_deg_s() -> void:
	var r: Dictionary = await _run_sweep(0.0, false)
	if absf(r.duration - 2.0) > 0.1:
		fail("sweep should last 2.0 s, lasted %s" % r.duration)
	if r.max_rate_deg_s > 30.5:
		fail("aim turned at %s deg/s, limit is 30" % r.max_rate_deg_s)
	if r.ticks < 20:
		fail("sweep should fire about 28 ticks, fired %s" % r.ticks)


func test_tracer_points_at_a_target_6m_above_and_stays_level_on_flat_ground() -> void:
	var flat: Dictionary = await _run_sweep(0.0, false)
	var high: Dictionary = await _run_sweep(0.0, false, 6.0)
	print("[gatling tracer] flat: max pitch %.2f deg, %s damage; 6 m above muzzle: tracer off target height by %.2f-%.2f m, %s damage" % [
		flat.max_abs_pitch_deg, flat.damage, high.min_height_err, high.max_height_err, high.damage])
	if high.samples == 0 or flat.samples == 0:
		fail("no tracer was drawn during the sweep")
	if high.max_height_err > 1.0:
		fail("with the target 6 m above the muzzle the tracer passes %.2f m from its height at its distance (limit 1 m)" % high.max_height_err)
	if flat.max_abs_pitch_deg > 0.01:
		fail("on flat ground the tracer should be level, pitched %.2f deg" % flat.max_abs_pitch_deg)
	if high.damage != flat.damage:
		fail("damage per sweep changed with height: %s flat, %s from above" % [flat.damage, high.damage])


## Runs one sweep with the player 15 m ahead moving sideways at `strafe` m/s. With `above_muzzle_m`
## set, the player hangs that far above the muzzle (on a ledge or a grapple line).
func _run_sweep(strafe: float, with_cover: bool, above_muzzle_m: float = NAN) -> Dictionary:
	var root := _make_arena_root()
	if with_cover:
		_add_wall(root, Vector3(0.0, 1.1, -7.0), Vector3(4.0, 2.2, 1.0))
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, -15.0)
	root.add_child(target)
	var brute: Node3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	brute.set("_charge_cooldown_left", 999.0) # the gun alone: no opening charge (#2253)
	await _frames(2)
	if not is_nan(above_muzzle_m):
		target.global_position.y = (brute.call(&"get_muzzle_position") as Vector3).y + above_muzzle_m
	var tracer: Node3D = (brute.call(&"get_visual") as Node).get_node("Tracer") as Node3D
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var state: Dictionary = {
		"frame": 0, "last_yaw": NAN, "last_frame": 0, "max_rate": 0.0, "ticks": 0, "start": -1, "end": -1,
		"samples": 0, "max_err": 0.0, "min_err": INF, "max_pitch": 0.0,
	}
	brute.connect(&"gatling_sweep_started", func(_d: float) -> void: state.start = state.frame)
	brute.connect(&"gatling_sweep_ended", func() -> void: state.end = state.frame)
	brute.connect(&"gatling_fired", func(yaw: float, _h: bool) -> void:
		state.ticks += 1
		if not is_nan(state.last_yaw) and state.frame > state.last_frame:
			var dt: float = float(state.frame - state.last_frame) / 60.0
			var rate: float = rad_to_deg(absf(wrapf(yaw - state.last_yaw, -PI, PI))) / dt
			state.max_rate = maxf(state.max_rate, rate)
		state.last_yaw = yaw
		state.last_frame = state.frame
		if tracer.is_visible_in_tree():
			# Height of the drawn beam at the target's flat distance from the muzzle.
			var from: Vector3 = tracer.global_position
			var dir: Vector3 = -tracer.global_basis.z.normalized()
			var dir_flat: float = Vector2(dir.x, dir.z).length()
			var dist: float = Vector2(target.global_position.x - from.x, target.global_position.z - from.z).length()
			var err: float = absf(from.y + dir.y / dir_flat * dist - target.global_position.y)
			state.samples += 1
			state.max_err = maxf(state.max_err, err)
			state.min_err = minf(state.min_err, err)
			state.max_pitch = maxf(state.max_pitch, absf(rad_to_deg(asin(clampf(dir.y, -1.0, 1.0))))))
	brute.call(&"start_gatling_now")
	var guard: int = 0
	while state.end < 0 and guard < 60 * 8:
		await tree.physics_frame
		state.frame += 1
		guard += 1
		if state.start >= 0 and state.end < 0:
			target.position.x += strafe / 60.0
	var result: Dictionary = {
		"damage": target.damage, "duration": float(state.end - state.start) / 60.0,
		"max_rate_deg_s": state.max_rate, "ticks": state.ticks, "samples": state.samples,
		"max_height_err": state.max_err, "min_height_err": state.min_err, "max_abs_pitch_deg": state.max_pitch,
	}
	if state.end < 0:
		fail("the sweep never ended")
	_cleanup(root)
	return result


func _add_wall(root: Node3D, pos: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.position = pos
	wall.add_child(shape)
	root.add_child(wall)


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
