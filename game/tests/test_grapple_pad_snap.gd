extends RefCounted
## Headless tests for the grapple's controller snap cone (DESIGN -> Grapple: "nearest the crosshair
## inside a 12 deg cone (18 deg on gamepad)"; Controls: "Grapple points snap-target within a cone.").
## One hook sits 15 deg off the crosshair: outside the mouse cone, inside the gamepad cone.
## Setup mirrors test_grapple.gd (player scene, world floor, `Look.using_gamepad` as the device flag).

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const OFF_CENTRE_DEG := 15.0
const WIDE_OFF_CENTRE_DEG := 20.0
const HOOK_HEIGHT_M := 1.7
const NEAR_DIST_M := 10.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _grapple: Node
var _look: Node


func fail(msg: String) -> void:
	_failed.append(msg)


## Mouse cone (12 deg): a hook 15 deg off the crosshair is not targeted.
func test_mouse_does_not_snap_hook_15_deg_off() -> void:
	await _setup()
	_add_point_at(OFF_CENTRE_DEG, NEAR_DIST_M)
	await _ticks(2)
	_check(_grapple.current_target == null, "15 deg hook targeted with the mouse (12 deg cone)")
	_teardown()


## Gamepad cone (18 deg): the same hook 15 deg off is targeted once the last device is a pad.
func test_pad_snaps_hook_15_deg_off() -> void:
	await _setup()
	var pt: Node3D = _add_point_at(OFF_CENTRE_DEG, NEAR_DIST_M)
	_look.set(&"using_gamepad", true)
	await _ticks(2)
	_check(_grapple.current_target == pt, "15 deg hook not targeted with the pad (18 deg cone)")
	_check(pt.call(&"is_highlighted"), "pad-targeted hook was not highlighted")
	_teardown()


## 20 deg is outside both cones: not targeted with the mouse or with the pad.
func test_hook_20_deg_off_not_targeted_on_either_device() -> void:
	await _setup()
	var pt: Node3D = _add_point_at(WIDE_OFF_CENTRE_DEG, NEAR_DIST_M)
	await _ticks(2)
	_check(_grapple.current_target == null, "20 deg hook targeted with the mouse")
	_look.set(&"using_gamepad", true)
	await _ticks(2)
	_check(_grapple.current_target == null, "20 deg hook targeted with the pad (18 deg cone)")
	_check(not pt.call(&"is_highlighted"), "20 deg hook was highlighted on the pad")
	_teardown()


## The pad's wider cone does not lift the range limit: 15 deg off but beyond 25 m is not targeted.
func test_pad_does_not_snap_hook_beyond_range() -> void:
	await _setup()
	var range_m: float = Tune.data.grapple_range_m
	_check(is_equal_approx(range_m, 25.0), "grapple_range_m is %s, the design says 25 m" % range_m)
	_add_point_at(OFF_CENTRE_DEG, range_m + 1.0)
	_look.set(&"using_gamepad", true)
	await _ticks(2)
	_check(_grapple.current_target == null, "15 deg hook beyond 25 m targeted with the pad")
	_teardown()


## The pad's wider cone does not see through walls: 15 deg off behind a wall is not targeted.
func test_pad_does_not_snap_hook_behind_wall() -> void:
	await _setup()
	_add_point_at(OFF_CENTRE_DEG, NEAR_DIST_M)
	# the wall crosses the sight line at 5 m, where the ray is about 1.3 m off the centre line
	_add_wall(Vector3(0.0, HOOK_HEIGHT_M, -5.0), Vector3(4.0, 4.0, 1.0))
	_look.set(&"using_gamepad", true)
	await _ticks(2)
	_check(_grapple.current_target == null, "15 deg hook behind a wall targeted with the pad")
	_teardown()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_failed.clear()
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

	_grapple = _player.get_node(^"Abilities/Grapple")
	_look = _player.get_node(^"Look")
	await _ticks(3)


func _teardown() -> void:
	Input.action_release(&"grapple")
	Input.action_release(&"jump")
	_world.get_parent().remove_child(_world)
	_world.free()


## Places a hook `dist` metres ahead of the player, `off_deg` to the right of the crosshair.
func _add_point_at(off_deg: float, dist: float) -> Node3D:
	var a: float = deg_to_rad(off_deg)
	var pt: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	pt.position = Vector3(sin(a) * dist, HOOK_HEIGHT_M, -cos(a) * dist)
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


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
