extends RefCounted
## Headless tests for the grapple queue (#724): the next hook lights up during a pull and a press
## made mid-pull is held until arrival.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const TICK := 1.0 / 60.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _camera: Camera3D
var _grapple: Node

var _target_events: Array = []
var _started_ticks: Array[int] = []
var _started_points: Array = []
var _ended_ticks: Array[int] = []
var _tick: int = 0

var _on_target_cb: Callable
var _on_started_cb: Callable
var _on_ended_cb: Callable
var _saved_same_point_cd: float = 2.0


func fail(msg: String) -> void:
	_failed.append(msg)


## Point A is 19.5 m dead ahead (0.65 s pull); point B is the next hook, in the cone during the pull.
func _chain() -> Array[Node3D]:
	var a: Node3D = _add_point(Vector3(0.0, 1.0, -19.5))
	var b: Node3D = _add_point(Vector3(0.0, 1.0, -28.0))
	_aim_at(a.position)
	return [a, b]


func test_next_hook_lights_up_during_pull() -> void:
	await _setup()
	var pts: Array[Node3D] = _chain()
	var a: Node3D = pts[0]
	var b: Node3D = pts[1]
	# B is out of range (28 m) from the start, so it can only light up once the player is closer.
	await _ticks(2)
	_check(_grapple.try_grapple(), "first pull did not start")
	_check(_grapple.active_point == a, "pull did not head for A")
	await _ticks(20)
	_check(_grapple.is_pulling(), "pull ended too early")
	_check(b.call(&"is_highlighted"), "next hook was not highlighted during the pull")
	_check(_target_events.has(b), "grapple_target_changed did not fire with the next hook")
	_check(not a.call(&"is_highlighted"), "active_point was highlighted as its own next target")
	_check(_grapple.current_target != a, "active_point became current_target")
	_teardown()


func test_press_before_arrival_starts_second_pull() -> void:
	await _setup()
	var pts: Array[Node3D] = _chain()
	var b: Node3D = pts[1]
	await _ticks(2)
	_check(_grapple.try_grapple(), "first pull did not start")
	# wait until about 0.4 s before arrival, then press
	await _ticks(int((0.65 - 0.4) / TICK))
	_check(_grapple.queued_point == null, "queue set before any press")
	Input.action_press(&"grapple")
	await _ticks(2)
	Input.action_release(&"grapple")
	_check(_grapple.queued_point == b, "press with a highlighted next hook was not queued")
	_check(b.call(&"is_queued"), "queued hook did not show the queued look")
	for i: int in 90:
		await _ticks(1)
		if _ended_ticks.size() > 0 and _started_ticks.size() > 1:
			break
	_check(_ended_ticks.size() >= 1 and _started_ticks.size() >= 2,
			"second pull did not start from the queued press")
	if _ended_ticks.size() >= 1 and _started_ticks.size() >= 2:
		_check(_started_ticks[1] - _ended_ticks[0] <= 2,
				"second pull started %d ticks after arrival" % (_started_ticks[1] - _ended_ticks[0]))
		_check(_started_points[1] == b, "second pull did not go to the queued hook")
	_check(_grapple.queued_point == null, "queue not cleared once consumed")
	_check(not b.call(&"is_queued"), "queued look not cleared once consumed")
	_teardown()


func test_press_with_no_next_hook_does_nothing() -> void:
	await _setup()
	var a: Node3D = _add_point(Vector3(0.0, 1.0, -19.5))
	_aim_at(a.position)
	await _ticks(2)
	_check(_grapple.try_grapple(), "first pull did not start")
	await _ticks(10)
	Input.action_press(&"grapple")
	await _ticks(2)
	Input.action_release(&"grapple")
	_check(_grapple.queued_point == null, "press with no next hook was queued")
	for i: int in 90:
		await _ticks(1)
		if _ended_ticks.size() > 0:
			break
	await _ticks(10)
	_check(_started_ticks.size() == 1, "a second pull started with no next hook")
	_teardown()


func test_queue_dropped_on_early_release() -> void:
	await _setup()
	var pts: Array[Node3D] = _chain()
	var b: Node3D = pts[1]
	await _ticks(2)
	_check(_grapple.try_grapple(), "first pull did not start")
	await _ticks(20)
	Input.action_press(&"grapple")
	await _ticks(2)
	Input.action_release(&"grapple")
	_check(_grapple.queued_point == b, "press was not queued")
	_check(_grapple.release_early(), "early release refused")
	_check(_grapple.queued_point == null, "queue survived the early release")
	_check(not b.call(&"is_queued"), "queued look survived the early release")
	await _ticks(10)
	_check(_started_ticks.size() == 1, "a second pull started after the early release")
	_teardown()


func test_queue_dropped_when_hook_disabled_mid_pull() -> void:
	await _setup()
	var pts: Array[Node3D] = _chain()
	var b: Node3D = pts[1]
	await _ticks(2)
	_check(_grapple.try_grapple(), "first pull did not start")
	await _ticks(20)
	Input.action_press(&"grapple")
	await _ticks(2)
	Input.action_release(&"grapple")
	_check(_grapple.queued_point == b, "press was not queued")
	b.set(&"enabled", false)
	await _ticks(2)
	_check(_grapple.queued_point == null, "queue survived the hook being disabled")
	for i: int in 90:
		await _ticks(1)
		if _ended_ticks.size() > 0:
			break
	await _ticks(10)
	_check(_started_ticks.size() == 1, "a second pull started toward a disabled hook")
	_teardown()


func test_queue_dropped_on_cut_rope() -> void:
	await _setup()
	var pts: Array[Node3D] = _chain()
	var b: Node3D = pts[1]
	await _ticks(2)
	_check(_grapple.try_grapple(), "first pull did not start")
	await _ticks(20)
	Input.action_press(&"grapple")
	await _ticks(2)
	Input.action_release(&"grapple")
	_check(_grapple.queued_point == b, "press was not queued")
	_grapple.cut_rope()
	_check(_grapple.queued_point == null, "queue survived the rope being cut")
	await _ticks(10)
	_check(_started_ticks.size() == 1, "a second pull started after the cut")
	_teardown()


func test_demo_chains_three_hooks_with_early_presses() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var starts: Array[String] = []
	var start_ticks: Array[int] = []
	var end_ticks: Array[int] = []
	var tick := [0]
	var on_start := func(point: Node3D) -> void:
		starts.append(String(point.name))
		start_ticks.append(tick[0])
	var on_end := func() -> void: end_ticks.append(tick[0])
	var demo: Node3D = load("res://player/dev/grapple_demo.tscn").instantiate() as Node3D
	tree.root.add_child(demo)
	Events.grapple_started.connect(on_start)
	Events.grapple_ended.connect(on_end)
	demo.call(&"start_chain3")
	var grapple: Node = demo.get_node(^"Player/Abilities/Grapple")
	var queued: Array[String] = []
	var queued_ticks: int = 0
	for i: int in 180:
		await tree.physics_frame
		tick[0] += 1
		var next: Node3D = grapple.queued_point
		if next != null:
			queued_ticks += 1
			if not queued.has(String(next.name)):
				queued.append(String(next.name))
	_check(queued == ["GrappleFarPlatform", "GrappleHighVantage"] and queued_ticks >= 12,
			"demo presses were not held mid-pull: %s for %d ticks" % [str(queued), queued_ticks])
	Events.grapple_started.disconnect(on_start)
	Events.grapple_ended.disconnect(on_end)
	_check(starts == ["GrappleMidSwing", "GrappleFarPlatform", "GrappleHighVantage"],
			"demo did not chain the three hooks, got %s" % str(starts))
	if start_ticks.size() == 3 and end_ticks.size() >= 2:
		for i: int in 2:
			_check(start_ticks[i + 1] - end_ticks[i] <= 2,
					"hook %d did not start on arrival from the queued press" % (i + 2))
	demo.get_parent().remove_child(demo)
	demo.free()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_saved_same_point_cd = Tune.data.grapple_same_point_cooldown_s
	_target_events.clear()
	_started_ticks.clear()
	_started_points.clear()
	_ended_ticks.clear()
	_tick = 0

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
	_on_started_cb = func(point: Node3D) -> void:
		_started_ticks.append(_tick)
		_started_points.append(point)
	_on_ended_cb = func() -> void: _ended_ticks.append(_tick)
	Events.grapple_target_changed.connect(_on_target_cb)
	Events.grapple_started.connect(_on_started_cb)
	Events.grapple_ended.connect(_on_ended_cb)
	await _ticks(3)
	_tick = 0


func _teardown() -> void:
	Input.action_release(&"grapple")
	Input.action_release(&"jump")
	if Events.grapple_target_changed.is_connected(_on_target_cb):
		Events.grapple_target_changed.disconnect(_on_target_cb)
	if Events.grapple_started.is_connected(_on_started_cb):
		Events.grapple_started.disconnect(_on_started_cb)
	if Events.grapple_ended.is_connected(_on_ended_cb):
		Events.grapple_ended.disconnect(_on_ended_cb)
	Tune.data.grapple_same_point_cooldown_s = _saved_same_point_cd
	_world.get_parent().remove_child(_world)
	_world.free()


func _add_point(pos: Vector3) -> Node3D:
	var pt: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	pt.position = pos
	_world.add_child(pt)
	return pt


func _aim_at(target_pos: Vector3) -> void:
	var to: Vector3 = (target_pos - _camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	_camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
		_tick += 1


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
