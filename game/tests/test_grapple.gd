extends RefCounted
## Headless tests for Player/Abilities/Grapple (#146, DESIGN -> Grapple, D-002).

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const TICK := 1.0 / 60.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _camera: Camera3D
var _grapple: Node

var _target_events: Array = []
var _started_events: Array = []
var _ended_count: int = 0
var _ended_velocities: Array[Vector3] = []
var _ended_locks: Array[bool] = []

var _on_target_cb: Callable
var _on_started_cb: Callable
var _on_ended_cb: Callable

var _saved_cooldown: float = 0.0
var _saved_same_point_cd: float = 2.0
var _saved_exit_hop: float = 4.0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_target_selection_range_and_enabled() -> void:
	await _setup()
	var pt: Node3D = _add_point(Vector3(0.0, 1.7, -(Tune.data.grapple_range_m + 1.5)))
	await _ticks(2)
	_check(_grapple.current_target == null, "point beyond grapple_range_m was targeted")
	_check(not pt.call(&"is_highlighted"), "out-of-range point was highlighted")

	pt.global_position = Vector3(0.0, 1.7, -(Tune.data.grapple_range_m - 1.0))
	await _ticks(2)
	_check(_grapple.current_target == pt, "point inside grapple_range_m was not targeted")
	_check(pt.call(&"is_highlighted"), "in-range candidate was not highlighted")
	_check(_target_events.size() >= 1 and _target_events.back() == pt,
			"Events.grapple_target_changed did not emit candidate")

	pt.set(&"enabled", false)
	await _ticks(2)
	_check(_grapple.current_target == null, "disabled point remained targeted")
	_check(not pt.call(&"is_highlighted"), "disabled point remained highlighted")
	_check(_target_events.back() == null, "Events.grapple_target_changed(null) not emitted on disable")
	_teardown()


func test_target_selection_cone_and_gamepad_cone() -> void:
	await _setup()
	# Place point 15 deg off-center at 10 m ahead: outside 12 deg KB cone, inside 18 deg gamepad cone.
	var angle_15: float = deg_to_rad(15.0)
	var pt: Node3D = _add_point(Vector3(sin(angle_15) * 10.0, 1.7, -cos(angle_15) * 10.0))
	await _ticks(2)
	_check(_grapple.current_target == null, "15 deg point targeted with 12 deg mouse cone")

	var look_node: Node = _player.get_node(^"Look")
	look_node.set(&"using_gamepad", true)
	await _ticks(2)
	_check(_grapple.current_target == pt, "15 deg point not targeted with 18 deg gamepad cone")

	# 20 deg is outside even the gamepad cone.
	var angle_20: float = deg_to_rad(20.0)
	pt.global_position = Vector3(sin(angle_20) * 10.0, 1.7, -cos(angle_20) * 10.0)
	await _ticks(2)
	_check(_grapple.current_target == null, "20 deg point targeted outside gamepad cone")

	# 10 deg is inside mouse cone too.
	look_node.set(&"using_gamepad", false)
	var angle_10: float = deg_to_rad(10.0)
	pt.global_position = Vector3(sin(angle_10) * 10.0, 1.7, -cos(angle_10) * 10.0)
	await _ticks(2)
	_check(_grapple.current_target == pt, "10 deg point not targeted inside 12 deg mouse cone")
	_teardown()


func test_target_selection_line_of_sight() -> void:
	await _setup()
	var pt: Node3D = _add_point(Vector3(0.0, 1.7, -14.0))
	var wall: StaticBody3D = _add_wall(Vector3(0.0, 1.7, -7.0), Vector3(4.0, 4.0, 1.0))
	await _ticks(3)
	_check(_grapple.current_target == null, "occluded point behind wall was targeted")
	_check(not pt.call(&"is_highlighted"), "occluded point was highlighted")

	_world.remove_child(wall)
	wall.free()
	await _ticks(3)
	_check(_grapple.current_target == pt, "point not targeted once wall removed")
	_check(pt.call(&"is_highlighted"), "visible point was not highlighted")
	_teardown()


func test_target_selection_nearest_to_centre_wins() -> void:
	await _setup()
	# Closer point at 8 deg off-center vs farther point at 2 deg off-center: centre wins.
	var a_off: float = deg_to_rad(8.0)
	var b_off: float = deg_to_rad(2.0)
	var pt_close_off: Node3D = _add_point(Vector3(sin(a_off) * 8.0, 1.7, -cos(a_off) * 8.0))
	var pt_far_center: Node3D = _add_point(Vector3(sin(b_off) * 18.0, 1.7, -cos(b_off) * 18.0))
	await _ticks(2)
	_check(_grapple.current_target == pt_far_center, "nearest-to-centre point did not win")
	_check(pt_far_center.call(&"is_highlighted"), "winning candidate was not highlighted")
	_check(not pt_close_off.call(&"is_highlighted"), "losing candidate stayed highlighted")
	_teardown()


func test_cannot_target_enemies() -> void:
	await _setup()
	var dummy: Node3D = load("res://weapons/dev/target_dummy.tscn").instantiate()
	dummy.position = Vector3(0.0, 0.0, -8.0)
	_world.add_child(dummy)
	await _ticks(2)
	_check(_grapple.current_target == null, "enemy dummy was targeted by grapple")
	_check(not _grapple.try_grapple(), "grapple latched onto non-grapple enemy")

	# Even if an enemy node were erroneously tagged with the group, Damageable nodes are rejected.
	dummy.add_to_group(&"grapple_point")
	await _ticks(2)
	_check(_grapple.current_target == null, "enemy with Damageable was targeted even when grouped")
	_teardown()


func test_pull_arc_motion_lock_signals_and_exit_speed() -> void:
	await _setup()
	# Upward pull at 15 m so arrival_vel.y * scale naturally exceeds exit hop,
	# verifying exact 3D exit_speed == arrival_speed * grapple_exit_speed_scale.
	var target_pos := Vector3(0.0, 6.0, -13.7477)
	var pt: Node3D = _add_point(target_pos)
	_aim_at(target_pos)
	await _ticks(2)
	_check(_grapple.current_target == pt, "could not acquire upward target before pull")

	Input.action_press(&"grapple")
	await _ticks(2)
	Input.action_release(&"grapple")

	_check(_grapple.is_pulling(), "grapple action did not start pull")
	_check(_player.motion_locked, "motion_locked was not set during pull")
	_check(_started_events.size() == 1 and _started_events[0] == pt, "Events.grapple_started not emitted")
	_check(_ended_count == 0, "grapple ended on start frame")

	var max_above_chord: float = 0.0
	var start_pos := Vector3.ZERO
	var chord: Vector3 = target_pos - start_pos
	var pull_ticks: int = 0
	for i: int in 90:
		await _ticks(1)
		if _grapple.is_pulling():
			pull_ticks += 1
			var progress: float = clampf(
					(_player.global_position - start_pos).dot(chord) / chord.length_squared(), 0.0, 1.0)
			var chord_y: float = lerpf(start_pos.y, target_pos.y, progress)
			max_above_chord = maxf(max_above_chord, _player.global_position.y - chord_y)
		if _ended_count > 0:
			break

	_check(_ended_count == 1, "Events.grapple_ended was not emitted after pull")
	_check(not _player.motion_locked, "motion_locked was not released after pull")
	_check(_ended_locks.size() == 1 and not _ended_locks[0], "motion_locked still true when grapple_ended emitted")
	_check(max_above_chord > 0.5, "pull did not follow an upward arc (max lift %.3f m)" % max_above_chord)
	_check(_player.global_position.distance_to(target_pos) < 0.8,
			"player did not arrive near grapple point (pos=%s, target=%s)" % [_player.global_position, target_pos])

	var pull_time: float = float(pull_ticks) * TICK
	_check(pull_time >= Tune.data.grapple_min_pull_time_s - 0.05 and pull_time <= Tune.data.grapple_max_pull_time_s + 0.05,
			"pull duration %.3f s out of expected range" % pull_time)

	var arrival_vel: Vector3 = _grapple.last_arrival_velocity
	var exit_vel: Vector3 = _ended_velocities[0]
	var expected_speed: float = arrival_vel.length() * Tune.data.grapple_exit_speed_scale
	_check(absf(exit_vel.length() - expected_speed) < 0.05,
			"exit speed %.3f != arrival %.3f * scale %.2f (expected %.3f)" % [
				exit_vel.length(), arrival_vel.length(), Tune.data.grapple_exit_speed_scale, expected_speed])
	_check(exit_vel.is_equal_approx(arrival_vel * Tune.data.grapple_exit_speed_scale),
			"exit velocity %s != arrival * scale %s" % [exit_vel, arrival_vel * Tune.data.grapple_exit_speed_scale])
	_teardown()


func test_horizontal_pull_keeps_scaled_speed_and_small_hop() -> void:
	await _setup()
	var target_pos := Vector3(0.0, 1.0, -15.0)
	var pt: Node3D = _add_point(target_pos)
	_aim_at(target_pos)
	await _ticks(2)
	_check(_grapple.try_grapple(), "horizontal grapple did not start")
	for i: int in 80:
		await _ticks(1)
		if _ended_count > 0:
			break
	_check(_ended_count == 1, "horizontal pull did not finish")
	var arrival_xz: float = Vector2(_grapple.last_arrival_velocity.x, _grapple.last_arrival_velocity.z).length()
	var exit_vel: Vector3 = _ended_velocities[0]
	var exit_xz: float = Vector2(exit_vel.x, exit_vel.z).length()
	var expected_xz: float = arrival_xz * Tune.data.grapple_exit_speed_scale
	_check(absf(exit_xz - expected_xz) < 0.05,
			"horizontal exit speed %.3f != %.3f" % [exit_xz, expected_xz])
	_check(exit_vel.y >= Tune.data.grapple_exit_hop_mps - 0.01,
			"horizontal pull missing arrival hop (vy=%.3f, expected >= %.3f)" % [
				exit_vel.y, Tune.data.grapple_exit_hop_mps])
	_teardown()


func test_cooldown_same_point_lock_and_global_cooldown() -> void:
	await _setup()
	# Disable player physics gravity after pull so camera stays aimed for deterministic cooldown checks.
	var pt_a: Node3D = _add_point(Vector3(0.0, 4.0, -12.0))
	var pt_b: Node3D = _add_point(Vector3(0.0, 6.0, -24.0))
	_aim_at(pt_a.global_position)
	await _ticks(2)
	_check(_grapple.try_grapple(), "first grapple failed")
	for i: int in 80:
		await _ticks(1)
		if _ended_count == 1:
			break
	_check(_ended_count == 1, "first grapple did not complete")

	# Same point A is locked for grapple_same_point_cooldown_s (2.0 s).
	_check(_grapple.is_point_locked(pt_a), "same point was not locked after pull")
	_check(not _grapple.is_point_locked(pt_b), "different point should not be locked")

	# D-002: with grapple_cooldown_s == 0.0, chaining mid-air into different point B works immediately.
	_aim_at(pt_b.global_position)
	_grapple.refresh_target()
	_check(_grapple.current_target == pt_b, "could not target second point mid-air for chain")
	_check(_grapple.try_grapple(), "could not chain mid-air into second point")
	for i: int in 80:
		await _ticks(1)
		if _ended_count == 2:
			break
	_check(_ended_count == 2, "chained second grapple did not complete")

	# Verify global cooldown (grapple_cooldown_s) when set non-zero blocks all points until elapsed.
	Tune.data.grapple_cooldown_s = 1.0
	var pt_c: Node3D = _add_point(Vector3(0.0, 8.0, -36.0))
	var pt_d: Node3D = _add_point(Vector3(0.0, 10.0, -48.0))
	_aim_at(pt_c.global_position)
	_grapple.refresh_target()
	_check(_grapple.try_grapple(), "third grapple failed")
	for i: int in 80:
		await _ticks(1)
		if _ended_count == 3:
			break
	_check(_grapple.is_on_global_cooldown(), "global cooldown not active after pull")
	_aim_at(pt_d.global_position)
	_grapple.refresh_target()
	_check(_grapple.current_target == null, "point targeted during global cooldown")
	_check(not _grapple.try_grapple(), "grapple fired during global cooldown")

	# Advance past 1.0 s global cooldown using deterministic step.
	_grapple.set_physics_process(false)
	_player.set_physics_process(false)
	var left: float = Tune.data.grapple_cooldown_s + 0.05
	while left > 0.0:
		_grapple.step(minf(left, TICK))
		left -= TICK
	_check(not _grapple.is_on_global_cooldown(), "global cooldown did not expire")
	_aim_at(pt_d.global_position)
	_grapple.refresh_target()
	_check(_grapple.current_target == pt_d, "point not targetable after global cooldown expired")

	# Advance past same-point lock (2.0 s) on pt_c and verify pt_c unlocks.
	var lock_left: float = Tune.data.grapple_same_point_cooldown_s + 0.05
	while lock_left > 0.0:
		_grapple.step(minf(lock_left, TICK))
		lock_left -= TICK
	_check(not _grapple.is_point_locked(pt_c), "same-point lock did not expire after 2.0 s")
	_teardown()


func test_early_jump_release_and_wall_obstruction() -> void:
	await _setup()
	var pt: Node3D = _add_point(Vector3(0.0, 5.0, -18.0))
	_aim_at(pt.global_position)
	await _ticks(2)
	_check(_grapple.try_grapple(), "pull did not start for early release test")

	# Before grapple_early_release_min_s (0.15 s), jump release is refused.
	await _ticks(3)
	_check(not _grapple.release_early(), "early release succeeded before minimum time")
	_check(_grapple.is_pulling(), "pull ended prematurely before minimum time")

	# Past 0.15 s, jump releases early with velocity + upward lift.
	await _ticks(9)
	_check(_grapple.release_early(), "early release failed after minimum time")
	_check(not _grapple.is_pulling() and not _player.motion_locked,
			"early release did not unlock player motion")
	_check(_ended_count == 1, "early release did not emit grapple_ended")
	var expected_early: Vector3 = _grapple.last_arrival_velocity \
			+ Vector3.UP * Tune.data.grapple_early_release_lift_mps
	_check(_ended_velocities[0].is_equal_approx(expected_early),
			"early release vel %s != expected %s" % [_ended_velocities[0], expected_early])

	# Solid wall placed mid-pull blocks player rather than letting them clip through geometry.
	var pt2: Node3D = _add_point(Vector3(0.0, 1.7, -30.0))
	_player.global_position = Vector3(0.0, 0.0, -18.0)
	_player.velocity = Vector3.ZERO
	_aim_at(pt2.global_position)
	await _ticks(2)
	_check(_grapple.try_grapple(), "wall test pull did not start")
	_add_wall(Vector3(0.0, 2.0, -22.0), Vector3(8.0, 8.0, 1.0))
	for i: int in 60:
		await _ticks(1)
		if _ended_count == 2:
			break
	_check(_ended_count == 2 and not _player.motion_locked,
			"obstructed pull did not abort cleanly and unlock motion")
	_check(_player.global_position.z > -22.0,
			"player passed through solid wall (z=%.2f)" % _player.global_position.z)
	_teardown()


func test_grapple_demo_chains_two_points_in_test_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var demo: Node3D = load("res://player/dev/grapple_demo.tscn").instantiate() as Node3D
	tree.root.add_child(demo)
	demo.call(&"start_autoplay")

	var demo_player: Player = demo.get_node(^"Player") as Player
	var demo_grapple: Node = demo_player.get_node(^"Abilities/Grapple")
	var rope: Node3D = demo_grapple.get_node(^"GrappleRope") as Node3D
	var starts: Array[String] = []
	var ends: Array[Vector3] = []
	var chained_midair := [false]
	var rope_seen := [false]

	var on_start := func(pt: Node3D) -> void:
		starts.append(pt.name)
		if starts.size() == 2 and not demo_player.is_on_floor():
			chained_midair[0] = true
	var on_end := func() -> void:
		ends.append(demo_player.velocity)

	Events.grapple_started.connect(on_start)
	Events.grapple_ended.connect(on_end)

	for i: int in 180:
		await _ticks(1)
		if demo_grapple.call(&"is_pulling") and rope.visible:
			rope_seen[0] = true

	if Events.grapple_started.is_connected(on_start):
		Events.grapple_started.disconnect(on_start)
	if Events.grapple_ended.is_connected(on_end):
		Events.grapple_ended.disconnect(on_end)

	_check(starts.size() == 2, "expected 2 chained grapples in demo, got %d (%s)" % [starts.size(), str(starts)])
	_check(ends.size() == 2, "expected 2 completed grapples in demo, got %d" % ends.size())
	_check(chained_midair[0], "second grapple in demo did not chain mid-air")
	_check(rope_seen[0], "grapple rope mesh was never visible during pull")
	_check(not demo_player.motion_locked, "motion_locked stayed true after demo chain")
	if ends.size() == 2:
		var exit1_xz: float = Vector2(ends[0].x, ends[0].z).length()
		var exit2_xz: float = Vector2(ends[1].x, ends[1].z).length()
		_check(exit1_xz > Tune.data.player_run_speed,
				"first grapple exit speed %.2f <= run speed" % exit1_xz)
		_check(exit2_xz > Tune.data.player_run_speed,
				"second grapple exit speed %.2f <= run speed" % exit2_xz)

	demo.get_parent().remove_child(demo)
	demo.free()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_saved_cooldown = Tune.data.grapple_cooldown_s
	_saved_same_point_cd = Tune.data.grapple_same_point_cooldown_s
	_saved_exit_hop = Tune.data.grapple_exit_hop_mps

	_target_events.clear()
	_started_events.clear()
	_ended_count = 0
	_ended_velocities.clear()
	_ended_locks.clear()

	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(200.0, 1.0, 200.0)
	floor_col.shape = floor_box
	floor_body.add_child(floor_col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)

	_player = PLAYER_SCENE.instantiate() as Player
	_player.position = Vector3.ZERO
	_world.add_child(_player)
	tree.root.add_child(_world)

	_camera = _player.get_node(^"Camera") as Camera3D
	_grapple = _player.get_node(^"Abilities/Grapple")

	_on_target_cb = func(point: Node3D) -> void: _target_events.append(point)
	_on_started_cb = func(point: Node3D) -> void: _started_events.append(point)
	_on_ended_cb = func() -> void:
		_ended_count += 1
		_ended_velocities.append(_player.velocity)
		_ended_locks.append(_player.motion_locked)
	Events.grapple_target_changed.connect(_on_target_cb)
	Events.grapple_started.connect(_on_started_cb)
	Events.grapple_ended.connect(_on_ended_cb)
	await _ticks(3)


func _teardown() -> void:
	Input.action_release(&"grapple")
	Input.action_release(&"jump")
	if Events.grapple_target_changed.is_connected(_on_target_cb):
		Events.grapple_target_changed.disconnect(_on_target_cb)
	if Events.grapple_started.is_connected(_on_started_cb):
		Events.grapple_started.disconnect(_on_started_cb)
	if Events.grapple_ended.is_connected(_on_ended_cb):
		Events.grapple_ended.disconnect(_on_ended_cb)
	Tune.data.grapple_cooldown_s = _saved_cooldown
	Tune.data.grapple_same_point_cooldown_s = _saved_same_point_cd
	Tune.data.grapple_exit_hop_mps = _saved_exit_hop
	_world.get_parent().remove_child(_world)
	_world.free()


func _add_point(pos: Vector3) -> Node3D:
	var pt: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	pt.position = pos
	_world.add_child(pt)
	return pt


func _add_wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	wall.add_child(col)
	wall.position = pos
	_world.add_child(wall)
	return wall


func _aim_at(target_pos: Vector3) -> void:
	var to: Vector3 = (target_pos - _camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	_camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
