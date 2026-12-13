extends RefCounted
## Headless tests for the grapple's ledge mantle and no-lock-on-snag rule (#728).
## Pulls start on the floor 12 m out from a box; the hook marks the arrival line at 6 m and the
## box top (the lip) sits `lip` metres above that line.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const HOOK_HEIGHT_M := 6.0
const HOOK_DISTANCE_M := 12.0
## Long enough that the exit speed does not carry the player off the far side.
const BOX_DEPTH_M := 30.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _camera: Camera3D
var _grapple: Node
var _point: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pull_onto_box_edge_stands_on_top() -> void:
	await _setup(0.0)
	await _pull()
	_check_standing_on(HOOK_HEIGHT_M, "edge hook")
	_teardown()


func test_lip_above_arrival_line_mantles() -> void:
	for lip: float in [0.3, 0.6, 1.2]:
		await _setup(lip)
		await _pull()
		_check(_grapple.last_exit_velocity.y >= Tune.data.grapple_exit_hop_mps - 0.01,
				"lip %.1f: mantle skipped the exit hop (%s)" % [lip, _grapple.last_exit_velocity])
		_check(not _grapple.is_point_locked(_point), "lip %.1f: hook locked after a snag" % lip)
		await _settle()
		_check_standing_on(HOOK_HEIGHT_M + lip, "lip %.1f" % lip)
		_teardown()


func test_tall_lip_finishes_obstructed_without_lock() -> void:
	await _setup(1.6)
	await _pull()
	_check(_grapple.last_exit_velocity.is_equal_approx(
			_grapple.last_arrival_velocity * Tune.data.grapple_exit_speed_scale),
			"lip 1.6: obstructed finish added a hop or speed floor (%s)" % _grapple.last_exit_velocity)
	_check(not _grapple.is_point_locked(_point), "lip 1.6: hook locked after a snag")
	_check(_grapple.point_cooldown_left(_point) == 0.0, "lip 1.6: hook has a cooldown left")
	await _settle()
	_check(_player.global_position.y < HOOK_HEIGHT_M, "lip 1.6: player got onto the box")
	_teardown()


func test_early_obstruction_does_not_mantle_or_lock() -> void:
	await _setup(0.0)
	_add_box(Vector3(0.0, 4.0, -4.0), Vector3(8.0, 8.0, 0.5))
	_grapple.set_physics_process(false)
	_grapple._start_pull(_point) # the wall is in the way of the aim ray, so start directly
	_grapple.set_physics_process(true)
	await _wait_for_end()
	_check(not _grapple.is_point_locked(_point), "early wall hit locked the hook")
	_check(_player.global_position.z > -4.0, "early wall hit mantled through (z=%.2f)"
			% _player.global_position.z)
	_teardown()


func test_unobstructed_pull_still_locks() -> void:
	await _setup(0.0)
	await _pull()
	_check(_grapple.is_point_locked(_point), "unobstructed pull did not lock the hook")
	_check(absf(_grapple.point_cooldown_left(_point) - Tune.data.grapple_same_point_cooldown_s) < 0.05,
			"lock is %.2f s, not 2 s" % _grapple.point_cooldown_left(_point))
	_teardown()


func _setup(lip: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_add_box(Vector3(0.0, -0.5, 0.0), Vector3(200.0, 1.0, 200.0))
	var top: float = HOOK_HEIGHT_M + lip
	_add_box(Vector3(0.0, top * 0.5, -HOOK_DISTANCE_M - BOX_DEPTH_M * 0.5),
			Vector3(8.0, top, BOX_DEPTH_M))
	_point = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	# just proud of the face, so a tall lip does not hide the hook
	_point.position = Vector3(0.0, HOOK_HEIGHT_M, -HOOK_DISTANCE_M + (0.0 if lip <= 0.0 else 0.05))
	_world.add_child(_point)
	_player = PLAYER_SCENE.instantiate() as Player
	_world.add_child(_player)
	tree.root.add_child(_world)
	_camera = _player.get_node(^"Camera") as Camera3D
	_grapple = _player.get_node(^"Abilities/Grapple")
	await _ticks(3)


func _pull() -> void:
	var to: Vector3 = (_point.global_position - _camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	_camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))
	await _ticks(2)
	_check(_grapple.try_grapple(), "pull did not start")
	await _wait_for_end()


func _wait_for_end() -> void:
	for i: int in 90:
		await _ticks(1)
		if not _grapple.is_pulling():
			return
	fail("pull did not finish")


func _settle() -> void:
	await _ticks(120)


func _check_standing_on(top: float, label: String) -> void:
	_check(_player.is_on_floor(), "%s: player is not on a floor" % label)
	_check(absf(_player.global_position.y - top) < 0.1,
			"%s: feet at y=%.2f, box top %.2f" % [label, _player.global_position.y, top])


func _teardown() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


func _add_box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	body.position = pos
	_world.add_child(body)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
