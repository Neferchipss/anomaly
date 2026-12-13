extends RefCounted
## #1826: a satchel going off under you mid-pull or mid-dash keeps the movement running and gives
## the blast jump (~8 m up) when it ends.

const PLAYER_SCENE := preload("res://player/player.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_blast_mid_pull_launches_when_the_pull_finishes() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var grapple: Node = player.get_node(^"Abilities/Grapple")
	await _start_pull(world, player, grapple)

	_detonate_at(player, player.global_position)
	_check(grapple.is_pulling() and player.motion_locked, "the blast ended the pull")
	await _wait_until(func() -> bool: return not grapple.is_pulling())
	_check_blast_jump(player, "pull finished")
	_teardown(world)


func test_blast_mid_pull_launches_on_jump_release() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var grapple: Node = player.get_node(^"Abilities/Grapple")
	await _start_pull(world, player, grapple)

	_detonate_at(player, player.global_position)
	await _ticks(ceili(Tune.data.grapple_early_release_min_s * Engine.physics_ticks_per_second) + 1)
	_check(grapple.release_early(), "setup: early release")
	_check_blast_jump(player, "released with jump")
	_teardown(world)


func test_blast_mid_dash_launches_when_the_dash_finishes() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var dash: Node = player.get_node(^"Abilities/RageDash")
	dash.rage_active = true
	_check(dash.try_dash(), "setup: dash")

	_detonate_at(player, player.global_position)
	_check(dash.is_dashing() and player.motion_locked, "the blast ended the dash")
	await _wait_until(func() -> bool: return not dash.is_dashing())
	_check_blast_jump(player, "dash finished")
	_teardown(world)


func test_blast_survives_a_dash_cutting_the_rope() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var grapple: Node = player.get_node(^"Abilities/Grapple")
	var dash: Node = player.get_node(^"Abilities/RageDash")
	await _start_pull(world, player, grapple)

	_detonate_at(player, player.global_position)
	dash.rage_active = true
	dash.rearm()
	_check(dash.try_dash(), "setup: dash cuts the rope")
	_check(not grapple.is_pulling() and dash.is_dashing(), "setup: rope cut, dash running")
	await _wait_until(func() -> bool: return not dash.is_dashing())
	_check_blast_jump(player, "rope cut by a dash")
	_teardown(world)


func test_blast_out_of_reach_changes_nothing() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var grapple: Node = player.get_node(^"Abilities/Grapple")
	await _start_pull(world, player, grapple)

	_detonate_at(player, player.global_position + Vector3(Tune.data.satchel_radius_m + 3.0, 0.0, 0.0))
	await _wait_until(func() -> bool: return not grapple.is_pulling())
	_check(player.velocity.is_equal_approx(grapple.last_exit_velocity),
			"a far blast changed the exit: %s vs %s" % [player.velocity, grapple.last_exit_velocity])
	_teardown(world)


func test_held_blast_is_dropped_on_arena_restart() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	var grapple: Node = player.get_node(^"Abilities/Grapple")
	await _start_pull(world, player, grapple)

	_detonate_at(player, player.global_position)
	player.get_node(^"Health").restart_alive()
	await _ticks(8)
	await _start_pull(world, player, grapple)
	await _wait_until(func() -> bool: return not grapple.is_pulling())
	_check(player.velocity.is_equal_approx(grapple.last_exit_velocity),
			"a held blast survived the restart: vy %.2f" % player.velocity.y)
	_teardown(world)


func _start_pull(world: Node3D, player: Player, grapple: Node) -> void:
	var point := Node3D.new()
	world.add_child(point)
	point.global_position = player.global_position + Vector3(0.0, 6.0, -12.0)
	grapple._start_pull(point)
	await _ticks(3)
	_check(grapple.is_pulling(), "setup: the pull is running")


## The upward speed of a blast jump of `satchel_blast_jump_m` (8 m).
func _check_blast_jump(player: Player, how: String) -> void:
	var up: float = sqrt(2.0 * Tune.data.player_gravity_mps2 * Tune.data.satchel_blast_jump_m)
	_check(player.velocity.y >= up - 0.05,
			"%s: vy %.2f, expected a blast jump of %.2f" % [how, player.velocity.y, up])
	_check(player.airborne_cause() == &"blast", "%s: cause %s" % [how, player.airborne_cause()])


func _detonate_at(player: Player, at: Vector3) -> void:
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	_check(satchel.throw_charge(), "failed to throw satchel")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(at, Vector3.UP, null)
	charge.global_position = at
	_check(satchel.detonate(), "detonate() failed")


## Returns on the tick the movement ends, before gravity has taken much off the speed.
func _wait_until(done: Callable) -> void:
	for i: int in 120:
		if done.call():
			return
		await _ticks(1)
	fail("the movement never ended")


func _make_world() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)
	var player: Node3D = PLAYER_SCENE.instantiate()
	player.position = Vector3(0.0, 0.05, 0.0)
	world.add_child(player)
	tree.root.add_child(world)
	await _ticks(8)
	return world


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _teardown(world: Node3D) -> void:
	world.get_parent().remove_child(world)
	world.free()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
