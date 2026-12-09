extends RefCounted

const Look := preload("res://player/look/controller_look.gd")
const Assist := preload("res://player/look/aim_assist.gd")
const FakeHurtbox := preload("res://player/look/dev/fake_hurtbox.gd")
const PLAYER := "res://player/player.tscn"
const FRAME := 1.0 / 60.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_deadzones() -> void:
	_expect_near(_shape(Vector2(0.1, 0.0), Look.ResponseCurve.LINEAR).length(), 0.0, "inside the inner deadzone")
	_expect_near(_shape(Vector2(0.96, 0.0), Look.ResponseCurve.LINEAR).x, 1.0, "inside the outer rim")
	_expect_near(_shape(Vector2(0.55, 0.0), Look.ResponseCurve.LINEAR).x, 0.5, "half way between the deadzones")
	_expect_near(_shape(Vector2(1.0, 1.0), Look.ResponseCurve.LINEAR).length(), 1.0, "diagonal is capped at full speed")
	# radial: two small axes that are inside the circle together stay ignored
	_expect_near(_shape(Vector2(0.1, 0.1), Look.ResponseCurve.LINEAR).length(), 0.0, "radial deadzone")


func test_response_curves() -> void:
	var linear: Vector2 = _shape(Vector2(0.0, -0.55), Look.ResponseCurve.LINEAR)
	var expo: Vector2 = _shape(Vector2(0.0, -0.55), Look.ResponseCurve.EXPONENTIAL)
	_expect_near(linear.y, -0.5, "linear keeps the deflection and direction")
	_expect_near(expo.y, -0.25, "exponent 2 squares it")
	_expect_near(_shape(Vector2(1.0, 0.0), Look.ResponseCurve.EXPONENTIAL).x, 1.0, "full deflection stays full")


func test_pull_bounded_by_cone() -> void:
	var forward := Vector3.FORWARD
	var inside: Vector3 = forward.rotated(Vector3.UP, deg_to_rad(-4.0))
	var outside: Vector3 = forward.rotated(Vector3.UP, deg_to_rad(-8.0))
	if Assist.pull_step(forward, outside, 6.0, 1.0) != Vector2.ZERO:
		fail("pulled toward a target outside the cone")
	var step: Vector2 = Assist.pull_step(forward, inside, 6.0, 1.0)
	_expect_near(step.x, 1.0, "step is capped, turning right")
	_expect_near(step.y, 0.0, "no vertical for a level target")
	_expect_near(Assist.pull_step(forward, inside, 6.0, 90.0).x, 4.0, "never past the target")
	var up: Vector3 = forward.rotated(Vector3.RIGHT, deg_to_rad(3.0))
	_expect_near(Assist.pull_step(forward, up, 6.0, 90.0).y, 3.0, "pulls up")


func test_device_tracking() -> void:
	var world: Node3D = await _world()
	var look: Look = world.get_node("Player/Look")
	if look.using_gamepad:
		fail("should start on mouse and keyboard")
	look._input(_axis(0.1))
	if look.using_gamepad:
		fail("stick drift switched to the gamepad")
	look._input(_axis(0.8))
	if not look.using_gamepad:
		fail("a pushed stick should switch to the gamepad")
	look._input(InputEventMouseMotion.new())
	if look.using_gamepad:
		fail("mouse movement should switch back")
	var button := InputEventJoypadButton.new()
	button.pressed = true
	look._input(button)
	if not look.using_gamepad:
		fail("a gamepad button should switch to the gamepad")
	look._input(InputEventKey.new())
	if look.using_gamepad:
		fail("a key should switch back")
	_done(world)


func test_slowdown_only_over_a_target() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var look: Look = player.get_node("Look")
	var assist: Assist = look.get_node("AimAssist")
	_add_box(world, Vector3(0.0, 1.7, -8.0), false)
	await _ticks(2)
	look.using_gamepad = true
	Input.action_press(&"look_right", 1.0)

	var on_target: float = _turn(player, look)
	if not assist.over_target:
		fail("crosshair is on the hurtbox but over_target is false")
	player.rotation.y = deg_to_rad(40.0)
	var off_target: float = _turn(player, look)
	if assist.over_target:
		fail("over_target while looking away")
	_expect_near(off_target, Tune.data.player_stick_look_speed_deg * FRAME, "full speed off target")
	_expect_near(on_target, off_target * lerpf(1.0, Tune.data.aim_assist_slowdown, Tune.data.aim_assist_strength),
			"slowed on target")

	var strength: float = Tune.data.aim_assist_strength
	Tune.data.aim_assist_strength = 0.0
	player.rotation.y = 0.0
	_expect_near(_turn(player, look), off_target, "strength 0 turns the assist off")
	Tune.data.aim_assist_strength = strength
	_done(world)


func test_wall_blocks_the_assist() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var assist: Assist = player.get_node("Look/AimAssist")
	_add_box(world, Vector3(0.0, 1.7, -8.0), true)
	var wall: StaticBody3D = _body(StaticBody3D.new(), Vector3(4.0, 4.0, 0.2))
	wall.position = Vector3(0.0, 1.7, -4.0)
	world.add_child(wall)
	await _ticks(2)
	assist.scan(player.get_node("Camera") as Camera3D, player)
	if assist.over_target or assist.target != null:
		fail("assisted through a wall")
	_done(world)


func test_pull_toward_weakpoint_gamepad_only() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var look: Look = player.get_node("Look")
	var assist: Assist = look.get_node("AimAssist")
	# 3 degrees right of the crosshair at 10 m
	var box: CollisionObject3D = _add_box(world, Vector3(10.0 * tan(deg_to_rad(3.0)), 1.7, -10.0), true, 0.2)
	await _ticks(2)
	Input.action_press(&"move_forward")

	look.using_gamepad = false
	look.update(FRAME)
	if not is_zero_approx(player.rotation.y) or assist.over_target or assist.target != null:
		fail("aim assist acted on mouse")

	look.using_gamepad = true
	look.update(FRAME)
	var turned: float = -rad_to_deg(player.rotation.y)
	_expect_near(turned, Tune.data.aim_assist_pull_deg_s * Tune.data.aim_assist_strength * FRAME,
			"pulled right at strength-scaled speed")
	if assist.target != box:
		fail("weakpoint was not picked as the target")

	Input.action_release(&"move_forward")
	var yaw: float = player.rotation.y
	look.update(FRAME)
	if player.rotation.y != yaw:
		fail("aim moved with no input")

	Input.action_press(&"move_forward")
	player.rotation.y = deg_to_rad(10.0) # 13 degrees off: outside the cone
	look.update(FRAME)
	_expect_near(rad_to_deg(player.rotation.y), 10.0, "no pull outside the cone")
	_done(world)


func test_no_pull_once_collision_is_off() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var assist: Assist = player.get_node("Look/AimAssist")
	var box: CollisionObject3D = _add_box(world, Vector3(0.0, 1.7, -10.0), true, 0.2)
	await _ticks(2)
	var camera := player.get_node("Camera") as Camera3D
	assist.scan(camera, player)
	if assist.target != box:
		fail("living weakpoint was not targeted")
	# how a dead enemy's weakpoint is left: still in the tree, nothing to hit
	box.collision_layer = 0
	await _ticks(2)
	assist.scan(camera, player)
	if assist.target != null or assist.over_target:
		fail("assisted toward a weakpoint with its collision off")
	_done(world)


func test_vibration_follows_events_on_gamepad_only() -> void:
	var added: bool = not Events.has_signal(&"parry_succeeded")
	if added:
		Events.add_user_signal(&"parry_succeeded")
	var world: Node3D = await _world()
	var look: Look = world.get_node("Player/Look")
	var vibration: Node = look.get_node("Vibration")
	var got: Array[StringName] = []
	vibration.connect(&"rumbled", func(preset: StringName) -> void: got.append(preset))

	Events.rage_activated.emit()
	if not got.is_empty():
		fail("vibrated on mouse")
	look.using_gamepad = true
	Events.hit_landed.emit(world, Vector3.ZERO, Vector3.UP, 0.0, false, false)
	if not got.is_empty():
		fail("vibrated for a wall hit")
	Events.hit_landed.emit(world, Vector3.ZERO, Vector3.UP, 12.0, false, false)
	Events.emit_signal(&"parry_succeeded", world)
	Events.rage_activated.emit()
	# a hit right after a strong rumble must not cut it short
	Events.hit_landed.emit(world, Vector3.ZERO, Vector3.UP, 12.0, false, false)
	var want: Array[StringName] = [&"short", &"strong", &"strong"]
	if got != want:
		fail("expected short, strong, strong; got %s" % [got])
	_done(world)
	if added:
		Events.remove_user_signal(&"parry_succeeded")


class FakeEnemy extends Node3D:
	signal stomp_landed(hit_target: bool)
	signal blast_fired(hit_target: bool)


class FakeKite extends Node3D:
	signal harpoon_thrown(harpoon: Node3D)


func test_rumble_events() -> void:
	var world: Node3D = await _world()
	var look: Look = world.get_node("Player/Look")
	look.using_gamepad = true
	var vibration: Node = look.get_node("Vibration")
	var got: Array[StringName] = []
	vibration.connect(&"rumbled", func(preset: StringName) -> void: got.append(preset))
	var player: Node3D = world.get_node("Player")
	var near: Vector3 = player.global_position
	var enemy := FakeEnemy.new()
	enemy.add_to_group(&"enemies")
	world.add_child(enemy)
	var reach := 5.0 + 4.0

	Events.explosion.emit(near + Vector3(reach - 0.5, 0.0, 0.0), 5.0, 10.0, null)
	_expect_rumbles(got, [&"strong"], "explosion inside radius + 4 m")
	await _clear(got, vibration)
	Events.explosion.emit(near + Vector3(reach + 0.5, 0.0, 0.0), 5.0, 10.0, null)
	_expect_rumbles(got, [], "far explosion")
	enemy.stomp_landed.emit(false)
	enemy.blast_fired.emit(false)
	_expect_rumbles(got, [], "stomp and blast that missed")
	enemy.stomp_landed.emit(true)
	_expect_rumbles(got, [&"strong"], "stomp that hit")
	await _clear(got, vibration)
	enemy.blast_fired.emit(true)
	_expect_rumbles(got, [&"strong"], "blast that hit")
	await _clear(got, vibration)
	# the damage arrives just before the stomp signal: still one rumble
	Events.player_damaged.emit(25.0, 75.0, enemy)
	enemy.stomp_landed.emit(true)
	await _ticks(2)
	_expect_rumbles(got, [&"strong"], "stomp damage plus signal")
	await _clear(got, vibration)
	Events.player_damaged.emit(10.0, 90.0, enemy)
	await _ticks(2)
	_expect_rumbles(got, [], "small non-harpoon hit")
	Events.player_damaged.emit(10.0, 90.0, FakeKite.new())
	await _ticks(2)
	_expect_rumbles(got, [&"short"], "harpoon hit")
	await _clear(got, vibration)
	Events.player_damaged.emit(20.0, 70.0, null)
	await _ticks(2)
	_expect_rumbles(got, [&"short"], "big hit")
	await _clear(got, vibration)
	# a late enemy is hooked too
	var late := FakeEnemy.new()
	world.add_child(late)
	late.stomp_landed.emit(true)
	_expect_rumbles(got, [&"strong"], "enemy added later")
	await _clear(got, vibration)

	var old_strength: float = Tune.data.vibration_strength
	Tune.data.vibration_strength = 0.0
	Events.explosion.emit(near, 5.0, 10.0, null)
	enemy.stomp_landed.emit(true)
	Events.player_damaged.emit(30.0, 70.0, null)
	await _ticks(2)
	_expect_rumbles(got, [], "strength 0")
	Tune.data.vibration_strength = old_strength
	_done(world)


func _clear(got: Array[StringName], vibration: Node) -> void:
	await _ticks(2)
	got.clear()
	# so a short rumble is not swallowed by the strong one just before
	vibration._strong_until_ms = 0


func _expect_rumbles(got: Array[StringName], want: Array[StringName], what: String) -> void:
	if got != want:
		fail("%s: expected %s, got %s" % [what, want, got])
	got.clear()


func _shape(raw: Vector2, curve: int) -> Vector2:
	return Look.shape_stick(raw, 0.15, 0.05, curve, 2.0)


func _axis(value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis_value = value
	return event


## Degrees turned right by one frame of look.
func _turn(player: Player, look: Look) -> float:
	var before: float = player.rotation.y
	look.update(FRAME)
	return rad_to_deg(wrapf(before - player.rotation.y, -PI, PI))


func _world() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	world.add_child(player)
	tree.root.add_child(world)
	# the tests drive the look by hand; no falling either
	player.set_physics_process(false)
	player.get_node("Look").set_process(false)
	await _ticks(1)
	return world


func _add_box(world: Node3D, at: Vector3, weak: bool, size := 1.0) -> CollisionObject3D:
	var box := FakeHurtbox.new()
	box.is_weakpoint = weak
	_body(box, Vector3.ONE * size)
	box.position = at
	world.add_child(box)
	return box


func _body(body: StaticBody3D, size: Vector3) -> StaticBody3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _done(world: Node3D) -> void:
	for action: StringName in [&"look_right", &"move_forward"]:
		Input.action_release(action)
	(Engine.get_main_loop() as SceneTree).root.remove_child(world)
	world.free()


func _expect_near(got: float, want: float, what: String) -> void:
	if absf(got - want) > 0.01:
		fail("%s: expected %.3f, got %.3f" % [what, want, got])
