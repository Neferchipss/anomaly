extends RefCounted

const SCENE := "res://player/player.tscn"
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump",
	&"look_up", &"look_down", &"look_left", &"look_right"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_shape_and_eye_height() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.find_children("*", "Camera3D")[0]
	if not is_equal_approx(camera.position.y, Tune.data.player_eye_height_m):
		fail("camera at %s m, expected eye height" % camera.position.y)
	var shape: CollisionShape3D = player.find_children("*", "CollisionShape3D")[0]
	var capsule := shape.shape as CapsuleShape3D
	if capsule == null or not is_equal_approx(capsule.height, 1.8) or not is_equal_approx(shape.position.y, 0.9):
		fail("expected a 1.8 m capsule standing on the origin")
	_done(world)


func test_run_speed_reached_and_stops() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: CharacterBody3D = world.get_node("Player")
	Input.action_press(&"move_forward")
	await _ticks(6) # 0.1 s
	_expect_speed(player, 10.5, "after 0.1 s of forward input")
	await _ticks(6)
	_expect_speed(player, 10.5, "after 0.2 s of forward input")
	if player.velocity.z >= 0.0:
		fail("forward should be -Z, velocity is %s" % player.velocity)
	Input.action_release(&"move_forward")
	await _ticks(6)
	_expect_speed(player, 0.0, "0.1 s after releasing")
	_done(world)


func test_jump_apex() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: CharacterBody3D = world.get_node("Player")
	var start: float = player.position.y
	Input.action_press(&"jump")
	var apex: float = start
	for i: int in 90:
		await _ticks(1)
		apex = maxf(apex, player.position.y)
	if absf(apex - start - 1.6) > 0.05:
		fail("jump apex %.3f m, expected 1.6 +/- 0.05" % (apex - start))
	if not player.is_on_floor():
		fail("did not land")
	_done(world)


func test_can_jump_onto_a_1_6_m_step() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: CharacterBody3D = world.get_node("Player")
	var step := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 1.6, 5)
	shape.shape = box
	step.add_child(shape)
	step.position = Vector3(0, 0.8, -8) # near face at z = -5.5
	world.add_child(step)
	Input.action_press(&"move_forward")
	var jumped := false
	for i: int in 120:
		await _ticks(1)
		if not jumped and player.position.z < -1.6:
			Input.action_press(&"jump")
			jumped = true
		if player.is_on_floor() and player.position.y > 1.5:
			break
	if absf(player.position.y - 1.6) > 0.05:
		fail("did not get onto the step, at %s" % player.position)
	_done(world)


func test_air_control_is_a_fraction_and_momentum_is_kept() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: CharacterBody3D = world.get_node("Player")
	Input.action_press(&"jump")
	await _ticks(2)
	Input.action_press(&"move_forward")
	await _ticks(2)
	var ground_gain: float = Tune.data.player_run_speed / Tune.data.player_accel_s * 2.0 / 60.0
	_expect_speed(player, ground_gain * 0.7, "after 2 ticks of air input")
	await _ticks(15)
	Input.action_release(&"move_forward")
	await _ticks(5)
	_expect_speed(player, 10.5, "in the air with no input")
	Input.action_press(&"move_forward")
	player.velocity.z = -18.0 # as if thrown by a grapple or satchel
	await _ticks(2)
	_expect_speed(player, 18.0, "overspeed while steering in the air")
	for i: int in 90:
		await _ticks(1)
		if player.is_on_floor():
			break
	if _speed(player) < 10.4:
		fail("lost momentum on landing: %.2f" % _speed(player))
	_done(world)


func test_look_and_pitch_clamp() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.find_children("*", "Camera3D")[0]
	player.call("look", Vector2(0.0, 500.0))
	if not is_equal_approx(camera.rotation_degrees.x, 89.0):
		fail("pitch up not clamped at 89: %s" % camera.rotation_degrees.x)
	player.call("look", Vector2(0.0, -500.0))
	if not is_equal_approx(camera.rotation_degrees.x, -89.0):
		fail("pitch down not clamped at -89: %s" % camera.rotation_degrees.x)
	Input.action_press(&"look_right")
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in 10:
		await tree.process_frame
	if player.rotation.y >= 0.0:
		fail("right stick did not turn right: yaw %s" % player.rotation.y)
	Input.action_release(&"look_right")
	# forward follows where you look
	player.rotation.y = deg_to_rad(90.0)
	Input.action_press(&"move_forward")
	await _ticks(12)
	if player.velocity.x > -10.4:
		fail("movement ignores facing: %s" % player.velocity)
	_done(world)


func _world() -> Node3D:
	if not ResourceLoader.exists(SCENE):
		fail("%s does not exist" % SCENE)
		return null
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var player: Node3D = (load(SCENE) as PackedScene).instantiate()
	player.position.y = 0.05
	world.add_child(player)
	tree.root.add_child(world)
	await _ticks(10)
	return world


## Returns at the start of a physics step, after `count` full steps have run.
func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _speed(body: CharacterBody3D) -> float:
	return Vector2(body.velocity.x, body.velocity.z).length()


func _expect_speed(body: CharacterBody3D, expected: float, when: String) -> void:
	if absf(_speed(body) - expected) > 0.1:
		fail("speed %.3f %s, expected %.3f" % [_speed(body), when, expected])


func _done(world: Node3D) -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	world.get_parent().remove_child(world)
	world.free()
