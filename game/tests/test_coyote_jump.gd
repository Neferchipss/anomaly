extends RefCounted
## Coyote time and jump buffer (#696): forgiving jumps, never a double jump.

const SCENE := "res://player/player.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_coyote_jump_succeeds_at_005_fails_at_015() -> void:
	for case: Array in [[1, true], [7, false]]:
		var world: Node3D = await _world(0.05)
		var player: Player = world.get_node("Player") as Player
		_floor_shape(world).disabled = true  # the ledge is gone
		await _ticks(case[0])
		await _tap_jump()
		await _ticks(1)  # the press is read one physics tick after it is made
		if (player.velocity.y > 0.0) != case[1]:
			fail("jump %d ticks after leaving the ledge: rising=%s, expected %s (vy %.2f)" % [case[0], player.velocity.y > 0.0, case[1], player.velocity.y])
		await _done(world)


func test_buffered_jump_fires_on_landing_not_too_early() -> void:
	var landing: int = await _drop_landing_tick()
	if landing < 20:
		fail("drop landed implausibly early (tick %d)" % landing)
		return
	# 5 ticks (~0.083 s) before landing fires; 12 ticks (~0.2 s) does not
	for case: Array in [[5, true], [12, false]]:
		var world: Node3D = await _world(3.0)
		var player: Player = world.get_node("Player") as Player
		await _ticks(landing - case[0])
		await _tap_jump()
		var rose: bool = false
		for i: int in case[0] + 6:
			await _ticks(1)
			if player.velocity.y > 1.0:
				rose = true
		if rose != case[1]:
			fail("jump pressed %d ticks before landing: fired=%s, expected %s" % [case[0], rose, case[1]])
		await _done(world)


func test_no_double_jump_in_mid_air() -> void:
	var world: Node3D = await _world(0.05)
	var player: Player = world.get_node("Player") as Player
	await _tap_jump()
	await _ticks(10)  # well past the buffer window from the first press, still rising or falling
	var before: float = player.velocity.y
	await _tap_jump()
	await _ticks(1)
	if player.velocity.y > before:
		fail("second jump in mid-air changed vertical speed %.2f -> %.2f" % [before, player.velocity.y])
	await _done(world)


func test_launch_cancels_coyote() -> void:
	var world: Node3D = await _world(0.05)
	var player: Player = world.get_node("Player") as Player
	player.launch(Vector3(0.0, 2.0, 0.0), &"blast")
	await _ticks(2)
	var before: float = player.velocity.y
	await _tap_jump()
	await _ticks(1)
	if player.velocity.y > before:
		fail("jump fired right after a blast launch")
	await _done(world)


func _drop_landing_tick() -> int:
	var world: Node3D = await _world(3.0)
	var player: Player = world.get_node("Player") as Player
	var n: int = 0
	while not player.is_on_floor() and n < 200:
		await _ticks(1)
		n += 1
	await _done(world)
	return n


func _tap_jump() -> void:
	Input.action_press(&"jump")
	await _ticks(1)
	Input.action_release(&"jump")


func _floor_shape(world: Node3D) -> CollisionShape3D:
	return world.get_child(0).get_child(0) as CollisionShape3D


func _world(start_y: float) -> Node3D:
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
	player.position.y = 0.05 if start_y < 1.0 else start_y
	world.add_child(player)
	tree.root.add_child(world)
	if start_y < 1.0:
		await _ticks(10)  # settle on the floor
	return world


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _done(world: Node3D) -> void:
	await _ticks(3)  # let a late-read press pass before the next world exists
	Input.action_release(&"jump")
	world.get_parent().remove_child(world)
	world.free()
