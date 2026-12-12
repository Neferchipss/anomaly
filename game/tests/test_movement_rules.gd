extends RefCounted
const BANNED: Array[StringName] = [&"sprint", &"run", &"crouch_sprint"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_movement_numbers_match_design() -> void:
	var t: Tuning = Tune.data
	for pair: Array in [["player_run_speed", 10.5], ["player_jump_height_m", 1.6], ["player_air_control", 0.7]]:
		if not is_equal_approx(t.get(pair[0]), pair[1]):
			fail("%s is %s, design says %s" % [pair[0], t.get(pair[0]), pair[1]])


func test_no_sprint_action() -> void:
	for action: StringName in BANNED:
		if InputMap.has_action(action):
			fail("InputMap has banned action '%s': the design has no sprint" % action)


func test_no_second_jump_after_jump() -> void:
	var world: Node3D = await _world(false)
	await _press_jump()
	await _second_press_gains_nothing(world.get_node("Player") as Player, "after a jump")
	await _done(world)


func test_no_second_jump_after_coyote_walk_off() -> void:
	var world: Node3D = await _world(true)
	await _press_jump()  # the one allowed coyote jump
	await _second_press_gains_nothing(world.get_node("Player") as Player, "after a coyote jump")
	await _done(world)


func test_no_jump_after_coyote_expired() -> void:
	var world: Node3D = await _world(true)
	await _ticks(int(Tune.data.coyote_time_s * 60.0) + 20)
	await _second_press_gains_nothing(world.get_node("Player") as Player, "after coyote time ran out")
	await _done(world)


func _second_press_gains_nothing(player: Player, label: String) -> void:
	await _ticks(6)
	var before: float = player.velocity.y
	Input.action_press(&"jump")
	await _ticks(1)
	if player.velocity.y > before + 0.01:
		fail("jump pressed in the air %s added upward speed (%.2f -> %.2f)" % [label, before, player.velocity.y])
	Input.action_release(&"jump")


func _press_jump() -> void:
	Input.action_press(&"jump")
	await _ticks(2)
	Input.action_release(&"jump")


func _world(walk_off: bool) -> Node3D:
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.scale = Vector3(200, 1, 200)
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var player: Node3D = (load("res://player/player.tscn") as PackedScene).instantiate()
	player.position.y = 0.05
	world.add_child(player)
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	await _ticks(10)
	if walk_off:
		floor_body.position.x += 1000.0  # the ground is gone: a walk-off
		await _ticks(3)
	return world


func _ticks(count: int) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).physics_frame


func _done(world: Node3D) -> void:
	await _ticks(3)
	Input.action_release(&"jump")
	world.get_parent().remove_child(world)
	world.free()
