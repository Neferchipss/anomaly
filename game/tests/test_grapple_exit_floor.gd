extends RefCounted
## Headless tests for the grapple exit speed floor (#727): an arrival never leaves the player
## slower than `grapple_exit_speed_min_mps` (13 m/s) horizontally.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const HEIGHT_M := 20.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _grapple: Node
var _exits: Array[Vector3] = []
var _on_ended_cb: Callable


func fail(msg: String) -> void:
	_failed.append(msg)


func test_short_5m_pull_exits_at_the_floor() -> void:
	var exit_vel: Vector3 = await _pull(Vector3(0.0, 0.0, -5.0))
	_check_xz(exit_vel, 13.0, "5 m pull")
	_check(exit_vel.x == 0.0 and exit_vel.z < 0.0, "floor changed the exit direction: %s" % exit_vel)
	_check(is_equal_approx(exit_vel.y, Tune.data.grapple_exit_hop_mps),
			"floor changed the hop: vy=%.3f" % exit_vel.y)


func test_12m_pull_is_unchanged() -> void:
	_check_xz(await _pull(Vector3(0.0, 0.0, -12.0)), 14.4, "12 m pull")


func test_25m_pull_is_unchanged() -> void:
	_check_xz(await _pull(Vector3(0.0, 0.0, -25.0)), 18.46, "25 m pull")


func test_vertical_pull_is_unchanged() -> void:
	var exit_vel: Vector3 = await _pull(Vector3(0.0, 5.0, 0.0))
	_check_xz(exit_vel, 0.0, "vertical pull")
	var expected: Vector3 = _grapple.last_arrival_velocity * Tune.data.grapple_exit_speed_scale
	expected.y = maxf(expected.y, Tune.data.grapple_exit_hop_mps)
	_check(exit_vel.is_equal_approx(expected), "vertical exit %s != %s" % [exit_vel, expected])
	_teardown()


func test_early_release_keeps_its_own_velocity() -> void:
	await _setup(Vector3(0.0, 0.0, -5.0))
	await _ticks(10)
	_check(_grapple.release_early(), "early release refused")
	var expected: Vector3 = _grapple.last_arrival_velocity \
			+ Vector3.UP * Tune.data.grapple_early_release_lift_mps
	_check(_exits.size() == 1 and _exits[0].is_equal_approx(expected),
			"early release velocity changed: %s != %s" % [_exits, expected])
	_teardown()


## Runs one full pull to a hook at `offset` from the player's feet and returns the exit velocity.
## The vertical case leaves the world up so the caller can read the grapple.
func _pull(offset: Vector3) -> Vector3:
	await _setup(offset)
	for i: int in 80:
		await _ticks(1)
		if not _exits.is_empty():
			break
	var exit_vel: Vector3 = _exits[0] if not _exits.is_empty() else Vector3.ZERO
	_check(not _exits.is_empty(), "pull to %s did not finish" % offset)
	if offset.z != 0.0:
		_teardown()
	return exit_vel


## Player in open air (no floor to disturb the level pull), already pulling toward the hook.
func _setup(offset: Vector3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_exits.clear()
	_world = Node3D.new()
	_player = PLAYER_SCENE.instantiate() as Player
	_player.position = Vector3(0.0, HEIGHT_M, 0.0)
	_world.add_child(_player)
	var point: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	point.position = _player.position + offset
	_world.add_child(point)
	tree.root.add_child(_world)
	_player.set_physics_process(false) # no falling; the pull moves the body itself
	_grapple = _player.get_node(^"Abilities/Grapple")
	_on_ended_cb = func() -> void: _exits.append(_player.velocity)
	Events.grapple_ended.connect(_on_ended_cb)
	await _ticks(2)
	# started directly: aim and range are test_grapple.gd's job, and 25 m from the feet is
	# just past 25 m from the eyes
	_grapple.call(&"_start_pull", point)


func _teardown() -> void:
	Events.grapple_ended.disconnect(_on_ended_cb)
	_world.get_parent().remove_child(_world)
	_world.free()


func _check_xz(vel: Vector3, expected: float, what: String) -> void:
	var speed: float = Vector2(vel.x, vel.z).length()
	_check(absf(speed - expected) < 0.05,
			"%s horizontal exit %.2f m/s, expected %.2f" % [what, speed, expected])


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
