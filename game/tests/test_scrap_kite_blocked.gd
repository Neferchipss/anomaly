extends RefCounted
## Headless tests for the Scrap Kite's no-progress rule (#698): a Kite boxed in under a solid roof
## picks a new orbit point after `kite_blocked_time_s`, falls back to a clear spot above its spawn
## after three failed picks, and a Kite that flies freely never re-picks.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const KiteScript := preload("res://enemies/scrap_kite/scrap_kite.gd")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_blocked_kite_picks_a_new_orbit_point_in_time() -> void:
	var root := _make_arena()
	var kite := _spawn_boxed_in(root)
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var frames: int = 0
	while kite.get_blocked_picks() == 0 and frames < 400:
		await _physics_frames(1)
		frames += 1
	var elapsed: float = float(frames) * dt
	if kite.get_blocked_picks() != 1:
		fail("a boxed-in Kite never picked a new orbit point")
	# a Kite that still drifts a little while it settles starts its clock a few frames late
	elif elapsed > kite.kite_blocked_time_s + 0.25:
		fail("re-pick took %.3f s, expected within %.2f s plus 0.25 s" % [elapsed, kite.kite_blocked_time_s])
	elif elapsed < kite.kite_blocked_time_s - dt * 2.0:
		fail("re-pick came early at %.3f s" % elapsed)
	if kite.get_orbit_goal().distance_to(kite.global_position) < 1.0:
		fail("the new orbit point should be somewhere else than where the Kite is stuck")
	_cleanup(root)


func test_three_failed_picks_fall_back_above_the_spawn() -> void:
	var root := _make_arena()
	var kite := _spawn_boxed_in(root)
	var spawn: Vector3 = kite.global_position
	var frames: int = 0
	while not kite.is_goal_fallback() and frames < 1200:
		await _physics_frames(1)
		frames += 1
	if not kite.is_goal_fallback():
		fail("the Kite never fell back to a clear spot (picks: %d)" % kite.get_blocked_picks())
	else:
		var goal: Vector3 = kite.get_orbit_goal()
		if absf(goal.x - spawn.x) > 0.01 or absf(goal.z - spawn.z) > 0.01 or goal.y < spawn.y - 0.01:
			fail("fallback %s is not above spawn %s" % [goal, spawn])
		if kite.get_blocked_picks() != KiteScript.MAX_ORBIT_REPICKS:
			fail("expected %d failed picks before the fallback, got %d" % [KiteScript.MAX_ORBIT_REPICKS, kite.get_blocked_picks()])
	_cleanup(root)


func test_fallback_goal_uses_spawn_x_and_z_after_add_child() -> void:
	var root := _make_arena()
	var spawn := Vector3(3.0, 8.0, 2.0)
	var kite := _spawn_boxed_in(root, spawn)
	var frames: int = 0
	while not kite.is_goal_fallback() and frames < 1200:
		await _physics_frames(1)
		frames += 1
	if not kite.is_goal_fallback():
		fail("the Kite never fell back to a clear spot (picks: %d)" % kite.get_blocked_picks())
	else:
		var goal: Vector3 = kite.get_orbit_goal()
		if absf(goal.x - spawn.x) > 0.01 or absf(goal.z - spawn.z) > 0.01:
			fail("fallback goal %s has the wrong x/z; the spawn is %s" % [goal, spawn])
		if goal.y < spawn.y - 0.01:
			fail("fallback goal %s is below spawn %s" % [goal, spawn])
	_cleanup(root)


func test_unblocked_kite_never_re_picks() -> void:
	var root := _make_arena()
	var target := Node3D.new()
	root.add_child(target)
	var kite: KiteScript = KiteScene.instantiate()
	kite.position = Vector3(0.0, 8.0, -10.0)
	root.add_child(kite)
	kite.set_target(target)
	var max_picks: int = 0
	var fell_back: bool = false
	for _i: int in 600:
		await _physics_frames(1)
		max_picks = maxi(max_picks, kite.get_blocked_picks())
		fell_back = fell_back or kite.is_goal_fallback()
	if max_picks != 0 or fell_back:
		fail("a free Kite re-picked (%d picks, fallback %s)" % [max_picks, fell_back])
	_cleanup(root)


## A Kite in a snug solid box (floor, roof and four walls) with the target 8 m below it.
func _spawn_boxed_in(root: Node3D, at: Vector3 = Vector3(0.0, 8.0, 0.0)) -> KiteScript:
	var target := Node3D.new()
	root.add_child(target)
	# Kite collision box spans x +-0.4, y -1.15..0.35, z +-0.75 around its origin at y = 8.
	var cage: Array[Array] = [
		[Vector3(0.0, 6.3, 0.0), Vector3(4.0, 1.0, 4.0)],
		[Vector3(0.0, 8.9, 0.0), Vector3(4.0, 1.0, 4.0)],
		[Vector3(0.95, 7.6, 0.0), Vector3(1.0, 3.0, 4.0)],
		[Vector3(-0.95, 7.6, 0.0), Vector3(1.0, 3.0, 4.0)],
		[Vector3(0.0, 7.6, 1.35), Vector3(4.0, 3.0, 1.0)],
		[Vector3(0.0, 7.6, -1.35), Vector3(4.0, 3.0, 1.0)],
	]
	for part: Array in cage:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[1]
		shape.shape = box
		body.position = part[0] + Vector3(at.x, 0.0, at.z)
		body.add_child(shape)
		root.add_child(body)
	var kite: KiteScript = KiteScene.instantiate()
	root.add_child(kite)
	# Set the position after add_child, as the spawners do (_ready runs inside add_child).
	kite.global_position = at
	kite.set_target(target)
	return kite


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
