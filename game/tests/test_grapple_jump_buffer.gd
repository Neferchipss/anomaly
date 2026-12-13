extends RefCounted
## #729: a jump pressed early in a grapple pull is held until early release is allowed.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const TICK := 1.0 / 60.0
## Far enough for the longest pull, so arrival is well after every press below.
const HOOK := Vector3(0.0, 6.0, -20.0)

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _grapple: Node
var _ended: Array[float] = []  # pull seconds elapsed at each `grapple_ended`
var _on_ended_cb: Callable
var _saved_cooldown: float = 0.0
var _saved_same_point_cd: float = 0.0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_early_press_releases_at_the_early_release_minimum() -> void:
	await _setup()
	await _pull_and_press_at(0.05)
	_check(_grapple.is_pulling(), "released before the early release minimum")
	await _run_until_end()
	var min_s: float = Tune.data.grapple_early_release_min_s
	_check(_ended.size() == 1 and _ended[0] >= min_s - 0.001 and _ended[0] <= min_s + TICK,
			"buffered jump should release at %.2f s, pull ended at %s" % [min_s, _ended])
	_teardown()


func test_late_press_releases_at_once() -> void:
	await _setup()
	await _pull_and_press_at(0.3)
	_check(not _grapple.is_pulling(), "a jump at 0.3 s did not release at once")
	_check(_ended.size() == 1 and _ended[0] <= 0.3 + TICK, "release was late: %s" % [_ended])
	_teardown()


func test_no_jump_means_no_release() -> void:
	await _setup()
	_check(_grapple.try_grapple(), "grapple did not start")
	await _run_until_end()
	_check_arrived("a pull without a jump")
	_teardown()


func test_press_does_not_release_the_next_pull() -> void:
	await _setup()
	await _pull_and_press_at(0.05)
	_grapple.cut_rope()  # ends the pull before the buffered jump could fire
	_restart()
	_check(_grapple.try_grapple(), "second grapple did not start")
	await _run_until_end()
	_check_arrived("the pull after a cut one")
	_teardown()


func test_buffer_is_cleared_by_an_early_release() -> void:
	await _setup()
	await _pull_and_press_at(0.05)
	await _run_until_end()
	_restart()
	await _ticks(1)
	_check(_grapple.try_grapple(), "second grapple did not start")
	await _run_until_end()
	_check_arrived("the pull after an early release")
	_teardown()


func test_buffer_is_cleared_by_a_reset() -> void:
	await _setup()
	await _pull_and_press_at(0.05)
	_grapple.reset()  # death or respawn mid-pull
	_restart()
	_check(_grapple.try_grapple(), "second grapple did not start")
	await _run_until_end()
	_check_arrived("the pull after a reset one")
	_teardown()


func test_buffer_is_cleared_after_arrival() -> void:
	await _setup()
	var saved_min: float = Tune.data.grapple_early_release_min_s
	Tune.data.grapple_early_release_min_s = 1.0  # no early release: the pull arrives holding the press
	await _pull_and_press_at(0.05)
	await _run_until_end()
	_check_arrived("a pull with release disabled")
	Tune.data.grapple_early_release_min_s = saved_min
	_restart()
	_check(_grapple.try_grapple(), "second grapple did not start")
	await _run_until_end()
	_check_arrived("the pull after arrival")
	_teardown()


func _pull_and_press_at(seconds: float) -> void:
	_check(_grapple.try_grapple(), "grapple did not start")
	while _grapple.is_pulling() and _grapple._pull_elapsed < seconds - 0.001:
		await _ticks(1)
	Input.action_press(&"jump")
	await _ticks(2)  # the first signal can precede the physics step that sees the press
	Input.action_release(&"jump")


func _run_until_end() -> void:
	for i: int in 90:
		if not _grapple.is_pulling():
			return
		await _ticks(1)


func _check_arrived(what: String) -> void:
	_check(not _ended.is_empty() and _ended.back() >= _grapple._pull_duration - 0.001,
			"%s was released early (%s of %.3f s)" % [what, _ended, _grapple._pull_duration])


## Back to the start for another pull. Not `grapple.reset()`: that clears the jump buffer itself.
func _restart() -> void:
	_ended.clear()
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	_aim()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_saved_cooldown = Tune.data.grapple_cooldown_s
	_saved_same_point_cd = Tune.data.grapple_same_point_cooldown_s
	Tune.data.grapple_cooldown_s = 0.0
	Tune.data.grapple_same_point_cooldown_s = 0.0
	_ended.clear()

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
	_world.add_child(_player)
	var point := GRAPPLE_POINT_SCENE.instantiate() as Node3D
	point.position = HOOK
	_world.add_child(point)
	tree.root.add_child(_world)

	_grapple = _player.get_node(^"Abilities/Grapple")
	_on_ended_cb = func() -> void: _ended.append(_grapple._pull_elapsed)
	Events.grapple_ended.connect(_on_ended_cb)
	await _ticks(3)
	_aim()


func _aim() -> void:
	var camera := _player.get_node(^"Camera") as Camera3D
	var to: Vector3 = (HOOK - camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))


func _teardown() -> void:
	Input.action_release(&"jump")
	Events.grapple_ended.disconnect(_on_ended_cb)
	Tune.data.grapple_cooldown_s = _saved_cooldown
	Tune.data.grapple_same_point_cooldown_s = _saved_same_point_cd
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
