extends RefCounted

const SCENE := "res://player/player.tscn"
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump",
	&"look_up", &"look_down", &"look_left", &"look_right"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_contract_surface_and_tuning_field() -> void:
	if not is_equal_approx(Tune.data.player_momentum_ground_decay_s, 0.35):
		fail("expected player_momentum_ground_decay_s == 0.35, got %s" % Tune.data.player_momentum_ground_decay_s)
	var world: Node3D = await _world()
	if world == null:
		return
	var player: Player = world.get_node("Player") as Player
	if player == null:
		fail("Player root is not class Player")
		_done(world)
		return
	if player.get_node_or_null("Abilities") == null:
		fail("Player is missing child node Abilities")
	if player.motion_locked:
		fail("motion_locked should default to false")
	if not player.has_method("launch"):
		fail("Player is missing launch(velocity: Vector3)")
	_done(world)


func test_vertical_launch_leaves_floor_and_matches_apex() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: Player = world.get_node("Player") as Player
	if not player.is_on_floor():
		fail("expected player on floor before launch")
	var start_y: float = player.position.y
	var launch_vy: float = 14.0
	var expected_apex: float = (launch_vy * launch_vy) / (2.0 * Tune.data.player_gravity_mps2)
	player.launch(Vector3(0.0, launch_vy, 0.0))
	await _ticks(1)
	if player.is_on_floor():
		fail("upward launch did not leave the floor on the first frame")
	if player.position.y <= start_y:
		fail("upward launch did not rise on the first frame (y=%.3f)" % player.position.y)
	var apex: float = player.position.y
	for i: int in 120:
		await _ticks(1)
		apex = maxf(apex, player.position.y)
		if player.is_on_floor():
			break
	var gained: float = apex - start_y
	if absf(gained - expected_apex) > 0.08:
		fail("vertical launch apex %.3f m, expected %.3f +/- 0.08" % [gained, expected_apex])
	if not player.is_on_floor():
		fail("player did not land after vertical launch")
	_done(world)


func test_airborne_horizontal_launch_preserves_speed_and_steers() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: Player = world.get_node("Player") as Player
	var launch_speed: float = 22.0
	player.launch(Vector3(0.0, 14.0, -launch_speed))
	if not player.velocity.is_equal_approx(Vector3(0.0, 14.0, -launch_speed)):
		fail("launch() did not set velocity directly: %s" % player.velocity)
	# Coast in the air with no input: speed above run_speed must stay intact.
	for i: int in 10:
		await _ticks(1)
		if player.is_on_floor():
			fail("landed prematurely during airborne coast check at tick %d" % i)
			break
		if absf(_speed(player) - launch_speed) > 0.15:
			fail("airborne coast speed %.3f at tick %d, expected %.3f" % [_speed(player), i, launch_speed])
			break
	# Steer sideways with air control: direction curves toward +X without bleeding launch speed.
	Input.action_press(&"move_right")
	for i: int in 10:
		await _ticks(1)
		if player.is_on_floor():
			fail("landed prematurely during air steer check at tick %d" % i)
			break
		if absf(_speed(player) - launch_speed) > 0.15:
			fail("air steering bled speed to %.3f at tick %d, expected %.3f" % [_speed(player), i, launch_speed])
			break
	Input.action_release(&"move_right")
	if player.velocity.x <= 3.0:
		fail("air control did not steer sideways: velocity=%s" % player.velocity)
	# launch() replaces velocity rather than adding to it.
	player.launch(Vector3(0.0, 8.0, -16.0))
	if not player.velocity.is_equal_approx(Vector3(0.0, 8.0, -16.0)):
		fail("second launch() did not replace velocity: %s" % player.velocity)
	_done(world)


func test_landing_decays_excess_speed_smoothly_over_ground_decay() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: Player = world.get_node("Player") as Player
	var run_speed: float = Tune.data.player_run_speed
	var decay_s: float = Tune.data.player_momentum_ground_decay_s
	var launch_speed: float = 22.0
	Input.action_press(&"move_forward")
	player.launch(Vector3(0.0, 7.0, -launch_speed))
	var landed: bool = false
	for i: int in 90:
		await _ticks(1)
		if player.is_on_floor():
			landed = true
			break
	if not landed:
		fail("player did not land during ground decay test")
		_done(world)
		return
	var landing_speed: float = _speed(player)
	if landing_speed < launch_speed - 0.5:
		fail("excess speed dropped before ground decay started: %.3f" % landing_speed)
	var decay_ticks: int = maxi(4, roundi(decay_s * float(Engine.physics_ticks_per_second)))
	var half_tick: int = decay_ticks / 2
	var prev_speed: float = landing_speed
	var mid_speed: float = -1.0
	for tick: int in range(1, decay_ticks + 3):
		await _ticks(1)
		var cur_speed: float = _speed(player)
		if cur_speed > prev_speed + 0.05:
			fail("ground decay speed increased at tick %d: %.3f -> %.3f" % [tick, prev_speed, cur_speed])
		prev_speed = cur_speed
		if tick == half_tick:
			mid_speed = cur_speed
	var expected_mid: float = lerpf(landing_speed, run_speed, float(half_tick) / float(decay_ticks))
	if absf(mid_speed - expected_mid) > 1.5:
		fail("halfway ground decay speed %.3f, expected smooth decay near %.3f" % [mid_speed, expected_mid])
	var final_speed: float = _speed(player)
	if absf(final_speed - run_speed) > 0.15:
		fail("after decay window speed was %.3f, expected run speed %.3f" % [final_speed, run_speed])
	_done(world)


func test_motion_locked_suspends_wasd_and_gravity_while_look_works() -> void:
	var world: Node3D = await _world()
	if world == null:
		return
	var player: Player = world.get_node("Player") as Player
	var camera: Camera3D = player.find_children("*", "Camera3D")[0]
	# Lift off the floor so gravity would pull the player down if unlocked.
	player.launch(Vector3(0.0, 8.0, 0.0))
	await _ticks(4)
	if player.is_on_floor():
		fail("expected player airborne before locking motion")
	player.motion_locked = true
	player.velocity = Vector3.ZERO
	var locked_pos: Vector3 = player.position
	var start_yaw: float = player.rotation.y
	var start_pitch: float = camera.rotation.x

	Input.action_press(&"move_forward")
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	Input.action_press(&"look_right")
	Input.action_press(&"look_up")
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in 12:
		await tree.physics_frame
		await tree.process_frame
	if not player.velocity.is_equal_approx(Vector3.ZERO):
		fail("motion_locked did not suspend WASD/gravity: velocity=%s" % player.velocity)
	if not player.position.is_equal_approx(locked_pos):
		fail("motion_locked player moved from %s to %s" % [locked_pos, player.position])
	if player.rotation.y >= start_yaw:
		fail("look yaw stopped working while motion_locked: %.3f -> %.3f" % [start_yaw, player.rotation.y])
	if camera.rotation.x <= start_pitch:
		fail("look pitch stopped working while motion_locked: %.3f -> %.3f" % [start_pitch, camera.rotation.x])

	Input.action_release(&"move_forward")
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	Input.action_release(&"look_right")
	Input.action_release(&"look_up")

	# Unlocking restores gravity cleanly.
	player.motion_locked = false
	await _ticks(10)
	if player.velocity.y >= -1.0 or player.position.y >= locked_pos.y:
		fail("gravity did not resume after clearing motion_locked: vel=%s pos=%s" % [player.velocity, player.position])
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


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _speed(body: CharacterBody3D) -> float:
	return Vector2(body.velocity.x, body.velocity.z).length()


func _done(world: Node3D) -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	world.get_parent().remove_child(world)
	world.free()
