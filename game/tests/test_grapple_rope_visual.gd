extends RefCounted
## #731: the grapple rope shoots out, latches with a ring burst, thins mid-pull and retracts.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const BURST_NAME := "GrappleLatchBurst"
const ROPE_RADIUS_M := 0.022

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _camera: Camera3D
var _grapple: Node
var _point: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_values() -> void:
	_check(is_equal_approx(_tune(&"grapple_rope_shoot_s"), 0.06), "shoot time is not 0.06 s")
	_check(is_equal_approx(_tune(&"grapple_rope_latch_s"), 0.08), "latch time is not 0.08 s")
	_check(is_equal_approx(_tune(&"grapple_rope_retract_s"), 0.08), "retract time is not 0.08 s")
	_check(is_equal_approx(_tune(&"grapple_rope_thin_pct"), 4.0), "thinning is not 4 %")


func test_shoot_out_and_latch_burst() -> void:
	await _setup()
	var rope: MeshInstance3D = _start_pull_frozen()
	_step(rope, 0.03)
	var full: float = _full_length()
	_check(absf(_length(rope) / full - 0.5) < 0.05,
			"at 0.03 s the rope is %.2f of full length, not half" % (_length(rope) / full))
	_check(_bursts().is_empty(), "latch burst before the rope arrived")
	_step(rope, 0.03)
	_check(absf(_length(rope) - full) < 0.01,
			"at 0.06 s the rope is %.2f m, the point is %.2f m away" % [_length(rope), full])
	_check(_bursts().size() == 1, "no latch burst when the end arrived")
	if _bursts().size() == 1:
		var burst: Node3D = _bursts()[0]
		_check(burst.global_position.distance_to(_point.global_position) < 0.4,
				"latch burst is not at the point")
		_step(rope, 0.07)
		# the point is 14 m away: a fixed 0.6 m ring vanishes behind the hook's own marker
		_check(burst.global_basis.x.length() > 1.0,
				"latch ring is only %.2f m across its radius at 14 m" % burst.global_basis.x.length())
		_check(is_instance_valid(burst) and not burst.is_queued_for_deletion(),
				"latch burst gone before 0.08 s")
		_step(rope, 0.02)
		_check(not is_instance_valid(burst) or burst.is_queued_for_deletion(),
				"latch burst not freed after 0.08 s")
	_teardown()


func test_thins_4_percent_at_mid_pull() -> void:
	await _setup()
	var rope: MeshInstance3D = _start_pull_frozen()
	_step(rope, 0.06)
	var hand: Vector3 = _hand()
	rope.call(&"feed", hand, _point.global_position, 0.5)
	_step(rope, 0.0)
	_check(absf(_radius(rope) - ROPE_RADIUS_M * 0.96) < 0.00005,
			"mid-pull radius %.5f, expected %.5f" % [_radius(rope), ROPE_RADIUS_M * 0.96])
	rope.call(&"feed", hand, _point.global_position, 1.0)
	_step(rope, 0.0)
	_check(absf(_radius(rope) - ROPE_RADIUS_M) < 0.00005,
			"radius at arrival %.5f, expected %.3f" % [_radius(rope), ROPE_RADIUS_M])
	_teardown()


func test_retracts_on_cut_and_new_press_restarts_the_shot() -> void:
	await _setup()
	var rope: MeshInstance3D = _start_pull_frozen()
	_step(rope, 0.06)
	var full: float = _length(rope)
	_grapple.call(&"cut_rope")
	_step(rope, 0.04)
	_check(rope.visible and absf(_length(rope) / full - 0.5) < 0.08,
			"0.04 s after grapple_ended the rope is not half retracted (%s, %.2f)"
			% [rope.visible, _length(rope) / full])
	_step(rope, 0.05)
	_check(not rope.visible, "rope still shown 0.09 s after grapple_ended")

	# a new press during a retract starts a fresh shoot-out
	Tune.data.grapple_same_point_cooldown_s = 0.0
	_grapple.call(&"reset")
	_check(_grapple.call(&"try_grapple"), "second pull did not start")
	_step(rope, 0.06)
	_grapple.call(&"cut_rope")
	_step(rope, 0.02)
	_grapple.call(&"reset")
	_check(_grapple.call(&"try_grapple"), "third pull did not start")
	_step(rope, 0.015)
	_check(rope.visible and absf(_length(rope) / _full_length() - 0.25) < 0.05,
			"a press during a retract did not start a fresh shot (%.2f)"
			% (_length(rope) / _full_length()))
	_teardown()


func test_early_release_and_arrival_retract() -> void:
	await _setup()
	var rope: MeshInstance3D = _grapple.get_node(^"GrappleRope") as MeshInstance3D
	_check(_grapple.call(&"try_grapple"), "pull did not start")
	await _ticks(12)
	_check(_grapple.call(&"release_early"), "early release refused")
	_check(rope.visible, "rope popped out on early release")
	await _ticks(12)
	_check(not rope.visible, "rope still shown after early release")

	Tune.data.grapple_same_point_cooldown_s = 0.0
	_grapple.call(&"reset")
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	await _ticks(3)
	_check(_grapple.call(&"try_grapple"), "second pull did not start")
	for i: int in 90:
		await _ticks(1)
		if not _grapple.call(&"is_pulling"):
			break
	_check(rope.visible, "rope popped out on arrival")
	await _ticks(12)
	_check(not rope.visible, "rope still shown after arrival")
	_teardown()


func test_pull_timing_is_the_same_without_the_rope() -> void:
	var with_rope: Array = await _timed_pull(false)
	var without: Array = await _timed_pull(true)
	_check(is_equal_approx(with_rope[0], without[0]),
			"pull duration %.4f with rope, %.4f without" % [with_rope[0], without[0]])
	_check(with_rope[1] == without[1] and with_rope[1] > 0,
			"arrival tick %d with rope, %d without" % [with_rope[1], without[1]])


func _timed_pull(remove_rope: bool) -> Array:
	await _setup()
	if remove_rope:
		var rope: Node = _grapple.get_node(^"GrappleRope")
		rope.free()
		_grapple.set(&"_rope", null)
	_check(_grapple.call(&"try_grapple"), "timed pull did not start")
	var duration: float = _grapple.get(&"_pull_duration")
	var ticks: int = 0
	while _grapple.call(&"is_pulling") and ticks < 120:
		await _ticks(1)
		ticks += 1
	_teardown()
	return [duration, ticks]


## Starts a pull and stops the rope's own clock and the pull, so the test alone moves time.
func _start_pull_frozen() -> MeshInstance3D:
	var rope: MeshInstance3D = _grapple.get_node(^"GrappleRope") as MeshInstance3D
	_grapple.set_process(false)
	_grapple.set_physics_process(false)
	rope.set_process(false)
	_check(_grapple.call(&"try_grapple"), "pull did not start")
	return rope


func _step(rope: MeshInstance3D, seconds: float) -> void:
	rope.call(&"step", seconds)


func _length(rope: MeshInstance3D) -> float:
	return rope.global_basis.y.length() if rope.visible else 0.0


func _radius(rope: MeshInstance3D) -> float:
	return (rope.mesh as CylinderMesh).top_radius * rope.global_basis.x.length()


func _hand() -> Vector3:
	return _camera.global_transform * Vector3(-0.34, -0.24, -0.45)


func _full_length() -> float:
	return _hand().distance_to(_point.global_position)


func _bursts() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in _grapple.find_children(BURST_NAME + "*", "Node3D", true, false):
		if not node.is_queued_for_deletion():
			found.append(node as Node3D)
	return found


func _tune(field: StringName) -> float:
	var value: Variant = Tune.data.get(field)
	return float(value) if value != null else -1.0


var _saved_cd: float = 2.0


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_saved_cd = Tune.data.grapple_same_point_cooldown_s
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
	_point = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	_point.position = Vector3(0.0, 1.7, -14.0)
	_world.add_child(_point)
	tree.root.add_child(_world)
	_camera = _player.get_node(^"Camera") as Camera3D
	_grapple = _player.get_node(^"Abilities/Grapple")
	await _ticks(3)


func _teardown() -> void:
	Tune.data.grapple_same_point_cooldown_s = _saved_cd
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
