extends RefCounted
## Headless tests for contract `player-airborne` (#524): `Player.airborne_cause()`, `launch(v, cause)`,
## `air_actions_used`, `Events.player_landed`.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _landings: Array = []
var _landed_cb: Callable


func fail(msg: String) -> void:
	_failed.append(msg)


func test_jump_reports_jump_then_ground() -> void:
	await _setup()
	_check(_player.airborne_cause() == &"ground", "standing player is not &\"ground\"")
	Input.action_press(&"jump")
	await _ticks(3)
	Input.action_release(&"jump")
	_check(_player.airborne_cause() == &"jump", "jump reported %s" % _player.airborne_cause())
	_player.air_actions_used[&"hang_time"] = true
	await _until_grounded()
	_check(_player.airborne_cause() == &"ground", "after landing cause was %s" % _player.airborne_cause())
	_check(_landings.size() == 1, "player_landed fired %d times for a jump" % _landings.size())
	if _landings.size() == 1:
		_check(_landings[0][0] == &"jump", "landing cause %s, expected jump" % _landings[0][0])
		_check(_landings[0][2] > 0.0, "landing air time was %f" % _landings[0][2])
	_check(_player.air_actions_used.is_empty(), "air_actions_used not cleared after landing")
	await _ticks(10)
	_check(_landings.size() == 1, "player_landed fired again while standing")
	_teardown()


func test_blast_launch_reports_blast() -> void:
	await _setup()
	_player.launch(Vector3(0.0, 9.0, 0.0), &"blast")
	await _ticks(3)
	_check(_player.airborne_cause() == &"blast", "blast launch reported %s" % _player.airborne_cause())
	await _until_grounded()
	_check(_landings.size() == 1 and _landings[0][0] == &"blast" and _landings[0][2] > 0.0,
			"blast landing wrong: %s" % str(_landings))
	_check(_player.airborne_cause() == &"ground", "not ground after blast landing")
	_teardown()


func test_satchel_blast_jump_reports_blast() -> void:
	await _setup()
	var satchel: Node = _player.get_node(^"Abilities/Satchel")
	_check(satchel.throw_charge(), "failed to throw satchel")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(Vector3(_player.global_position.x, 0.0, _player.global_position.z), Vector3.UP, null)
	await _ticks(2)
	_check(satchel.detonate(), "detonate failed")
	await _ticks(3)
	_check(_player.airborne_cause() == &"blast", "satchel blast reported %s" % _player.airborne_cause())
	await _until_grounded()
	_check(_landings.size() == 1 and _landings[0][0] == &"blast", "satchel landing wrong: %s" % str(_landings))
	_teardown()


func test_plain_launch_is_other() -> void:
	await _setup()
	_player.launch(Vector3(0.0, 6.0, 0.0))
	await _ticks(3)
	_check(_player.airborne_cause() == &"other", "default launch reported %s" % _player.airborne_cause())
	await _until_grounded()
	_check(_landings.size() == 1 and _landings[0][0] == &"other", "other landing wrong: %s" % str(_landings))
	_teardown()


func test_grapple_pull_and_release_arc_report_grapple() -> void:
	await _setup()
	var pt: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	pt.position = Vector3(0.0, 6.0, -10.0)
	_world.add_child(pt)
	var camera: Camera3D = _player.get_node(^"Camera") as Camera3D
	await _ticks(2)
	var to: Vector3 = (pt.global_position - camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))
	var grapple: Node = _player.get_node(^"Abilities/Grapple")
	grapple.refresh_target()
	_check(grapple.try_grapple(), "try_grapple failed")
	await _ticks(2)
	_check(_player.airborne_cause() == &"grapple", "pull reported %s" % _player.airborne_cause())
	var guard: int = 0
	while grapple.is_pulling() and guard < 600:
		_check(_player.airborne_cause() == &"grapple", "cause dropped to %s during pull" % _player.airborne_cause())
		await _ticks(1)
		guard += 1
	_check(not grapple.is_pulling(), "pull never finished")
	await _ticks(2)
	_check(_player.airborne_cause() == &"grapple", "release arc reported %s" % _player.airborne_cause())
	await _until_grounded()
	_check(_landings.size() == 1 and _landings[0][0] == &"grapple" and _landings[0][2] > 0.0,
			"grapple landing wrong: %s" % str(_landings))
	_check(_player.air_actions_used.is_empty(), "air_actions_used not cleared after grapple landing")
	_teardown()


func _until_grounded() -> void:
	var guard: int = 0
	while _player.airborne_cause() != &"ground" and guard < 900:
		await _ticks(1)
		guard += 1
	_check(guard < 900, "player never landed")
	await _ticks(2)


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_landings.clear()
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
	_landed_cb = func(cause: StringName, pos: Vector3, air: float) -> void: _landings.append([cause, pos, air])
	Events.player_landed.connect(_landed_cb)
	await _ticks(5)
	_landings.clear()


func _teardown() -> void:
	Input.action_release(&"jump")
	if Events.player_landed.is_connected(_landed_cb):
		Events.player_landed.disconnect(_landed_cb)
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
