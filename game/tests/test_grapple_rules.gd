extends RefCounted
## Pins the grapple's can'ts and its Rage-dash rules (#1397, DESIGN -> Grapple): it grabs only a
## `grapple_point` (no enemies, pickups or bare walls) with a clear line of sight, it never pulls
## through geometry, a mid-air grapple re-arms the Rage dash, the player can still fight while pulled,
## and a dash cuts the rope. The numbers are pinned in test_grapple.gd (#1155), invulnerability elsewhere.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const DUMMY_SCENE := preload("res://weapons/dev/target_dummy.tscn")
const PICKUP_SCENE := preload("res://pickups/health_small.tscn")

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _camera: Camera3D
var _grapple: Node
var _dash: Node


func fail(msg: String) -> void:
	_failed.append(msg)


## (a) An enemy, a pickup and a plain wall in the crosshair are not targets; only a grapple_point is.
func test_only_a_grapple_point_is_a_target() -> void:
	await _setup()
	var dummy: Node3D = DUMMY_SCENE.instantiate() as Node3D
	dummy.position = Vector3(0.0, 0.0, -7.0)
	_world.add_child(dummy)
	var pickup: Node3D = PICKUP_SCENE.instantiate() as Node3D
	pickup.position = Vector3(0.0, 1.5, -9.0)
	_world.add_child(pickup)
	var wall: StaticBody3D = _add_wall(Vector3(0.0, 2.0, -13.0), Vector3(10.0, 6.0, 1.0))
	_aim_at(Vector3(0.0, 1.7, -7.0))
	await _ticks(3)
	_check(_grapple.current_target == null, "an enemy, pickup or bare wall was a grapple target")
	_aim_at(Vector3(0.0, 1.5, -9.0))
	await _ticks(3)
	_check(_grapple.current_target == null, "a pickup in the crosshair was a grapple target")
	_aim_at(Vector3(0.0, 2.0, -12.4))
	await _ticks(3)
	_check(_grapple.current_target == null, "a bare wall in the crosshair was a grapple target")
	_check(not _grapple.try_grapple() and not _grapple.is_pulling(), "the grapple latched onto a non-hook")
	# control: the same view with the blockers gone targets a real hook
	dummy.free()
	pickup.free()
	wall.free()
	var pt: Node3D = _add_point(Vector3(0.0, 3.0, -11.0))
	_aim_at(pt.global_position)
	await _ticks(3)
	_check(_grapple.current_target == pt, "a grapple_point was not a target (control)")
	_teardown()


## (b) A hook behind a wall (no line of sight) is not a target and can't be grappled.
func test_a_hook_behind_a_wall_is_not_a_target() -> void:
	await _setup()
	var pt: Node3D = _add_point(Vector3(0.0, 2.0, -15.0))
	var wall: StaticBody3D = _add_wall(Vector3(0.0, 2.0, -8.0), Vector3(6.0, 6.0, 0.5))
	_aim_at(pt.global_position)
	await _ticks(3)
	_check(_grapple.current_target == null, "a hook behind a wall was targeted")
	_check(not _grapple.try_grapple() and not _grapple.is_pulling(), "grappled a hook through a wall")
	wall.free()
	await _ticks(3)
	_check(_grapple.current_target == pt, "the hook was not targeted once the wall was gone (control)")
	_teardown()


## (c) A pull that would pass through a collider stops at it and does not tunnel.
func test_a_pull_stops_at_a_collider_and_does_not_tunnel() -> void:
	await _setup()
	var pt: Node3D = _add_point(Vector3(0.0, 1.7, -24.0))
	_aim_at(pt.global_position)
	await _ticks(3)
	_check(_grapple.try_grapple(), "the pull did not start")
	# a thin wall appears across the path, as a door or a falling slab would
	var wall_z: float = -10.0
	var wall: StaticBody3D = _add_wall(Vector3(0.0, 2.0, wall_z), Vector3(10.0, 8.0, 0.2))
	var lowest_z: float = 0.0
	for i: int in 120:
		await _ticks(1)
		lowest_z = minf(lowest_z, _player.global_position.z)
		if not _grapple.is_pulling():
			break
	_check(not _grapple.is_pulling(), "the pull never ended against the wall")
	_check(not _player.motion_locked, "motion stayed locked after the blocked pull")
	_check(lowest_z > wall_z, "the player tunnelled through the wall (z reached %.2f)" % lowest_z)
	_check(wall.is_inside_tree(), "the test wall vanished")
	_teardown()


## (d) A grapple while airborne after a Rage dash re-arms the dash.
func test_a_grapple_after_a_rage_dash_rearms_it() -> void:
	await _setup()
	Events.rage_activated.emit()
	_player.global_position = Vector3(0.0, 6.0, 0.0)
	await _ticks(2)
	_check(_dash.try_dash(), "the Rage dash did not start")
	var guard: int = 0
	while _dash.is_dashing() and guard < 60:
		await _ticks(1)
		guard += 1
	_check(not _player.is_on_floor(), "the player was not airborne after the dash")
	_check(not _dash.can_dash(), "the dash was ready straight after use (no cooldown to re-arm)")
	var pt: Node3D = _add_point(_player.global_position + Vector3(0.0, 3.0, -12.0))
	_aim_at(pt.global_position)
	_grapple.refresh_target()
	_check(_grapple.try_grapple(), "no grapple after the dash")
	_check(_grapple.is_pulling(), "the grapple did not pull after the dash")
	_check(_dash.can_dash(), "the mid-air grapple did not re-arm the Rage dash")
	_grapple.reset()
	_teardown()


## (e) While pulled the player can shoot, switch, reload, parry and detonate a satchel.
func test_the_player_can_fight_while_pulled() -> void:
	await _setup()
	var gun: Node = _camera.get_node(^"MultiF")
	var parry: Node = _player.get_node(^"Abilities/Parry")
	var satchel: Node = _player.get_node(^"Abilities/Satchel")
	satchel.add_satchels(2)
	var swings: Array[int] = [0]
	parry.swing_started.connect(func() -> void: swings[0] += 1)
	var blasts: Array[int] = [0]
	satchel.detonated.connect(func(_at: Vector3, _r: float) -> void: blasts[0] += 1)

	var pt: Node3D = _add_point(Vector3(0.0, 8.0, -24.0))
	_aim_at(pt.global_position)
	await _ticks(3)
	_check(_grapple.try_grapple(), "the pull did not start")

	var mode: StringName = gun.current_mode()
	var mag_before: int = gun.in_mag(mode)
	Input.action_press(&"fire")
	await _ticks(2)
	Input.action_release(&"fire")
	_check(gun.in_mag(mode) < mag_before, "could not fire while pulled")
	_check(_grapple.is_pulling(), "the pull ended early (fire)")

	gun.reload()
	_check(gun.is_reloading(), "could not reload while pulled")
	gun.switch_mode(&"rifle")
	_check(gun.current_mode() == &"rifle", "could not switch mode while pulled")
	_check(not gun.is_reloading(), "switching did not cancel the reload")

	_check(parry.press(), "could not parry while pulled")
	_check(swings[0] == 1, "the parry did not swing while pulled")

	_check(satchel.throw_charge(), "could not throw a satchel while pulled")
	_check(satchel.detonate() and blasts[0] == 1, "could not detonate a satchel while pulled")
	_check(_grapple.is_pulling(), "the pull ended early (fight actions)")
	_grapple.reset()
	_teardown()


## (f) A dash during the pull cuts the rope.
func test_a_dash_during_the_pull_cuts_the_rope() -> void:
	await _setup()
	var pt: Node3D = _add_point(Vector3(0.0, 6.0, -20.0))
	_aim_at(pt.global_position)
	await _ticks(3)
	Events.rage_activated.emit()
	_check(_grapple.try_grapple(), "the pull did not start")
	await _ticks(3)
	_check(_grapple.is_pulling(), "the pull ended before the dash")
	_check(_dash.try_dash(), "no dash out of a pull")
	_check(not _grapple.is_pulling(), "the dash did not cut the rope")
	_check(_grapple.active_point == null, "the rope still holds a point after the dash")
	_check(_dash.is_dashing() and _player.motion_locked, "the dash did not take the player over")
	_grapple.reset()
	_teardown()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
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
	tree.root.add_child(_world)
	_camera = _player.get_node(^"Camera") as Camera3D
	_grapple = _player.get_node(^"Abilities/Grapple")
	_dash = _player.get_node(^"Abilities/RageDash")
	await _ticks(3)


func _teardown() -> void:
	for action: StringName in [&"grapple", &"jump", &"fire", &"dash", &"parry", &"satchel"]:
		Input.action_release(action)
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
