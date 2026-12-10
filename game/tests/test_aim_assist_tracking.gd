extends RefCounted

const Look := preload("res://player/look/controller_look.gd")
const Assist := preload("res://player/look/aim_assist.gd")
const FakeHurtbox := preload("res://player/look/dev/fake_hurtbox.gd")
const PLAYER := "res://player/player.tscn"
const FRAME := 1.0 / 60.0
const RANGE_M := 10.0
const CROSS_DEG_S := 47.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Table of degrees per second added, per strength and mode (shown in the test log).
func test_tracking_table() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var assist: Assist = player.get_node("Look/AimAssist")
	var camera := player.get_node("Camera") as Camera3D
	var saved: float = Tune.data.aim_assist_strength
	var rows: Array[String] = ["strength mode   added deg/s"]
	var by_strength: Dictionary = {}
	for strength: float in [0.0, 0.5, 1.0]:
		for mode: StringName in [&"pistol", &"volley"]:
			Tune.data.aim_assist_strength = strength
			assist.weapon_mode = mode
			var added: float = await _cross(world, player, assist, camera, mode)
			rows.append("%.1f      %-7s %.1f" % [strength, mode, added])
			by_strength[[strength, mode]] = added
	Tune.data.aim_assist_strength = saved
	print("\n".join(rows))
	if by_strength[[1.0, &"pistol"]] < 25.0 or by_strength[[1.0, &"volley"]] < 25.0:
		fail("full strength adds under 25 deg/s: %s" % [rows])
	if by_strength[[0.0, &"pistol"]] != 0.0 or by_strength[[0.0, &"volley"]] != 0.0:
		fail("strength 0 added something: %s" % [rows])
	_done(world)


func test_mode_picks_pull_point() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var assist: Assist = player.get_node("Look/AimAssist")
	var camera := player.get_node("Camera") as Camera3D
	var cam_y: float = camera.global_position.y
	var weak: CollisionObject3D = _add_box(world, Vector3(0.0, cam_y + 0.3, -RANGE_M), true, 0.1)
	var body: CollisionObject3D = _add_box(world, Vector3(0.0, cam_y - 0.3, -RANGE_M), false, 0.3)
	await _ticks(2)
	assist.weapon_mode = &"pistol"
	assist.scan(camera, player)
	if assist.target != weak:
		fail("pistol should pull toward the weakpoint")
	assist.weapon_mode = &"rifle"
	assist.scan(camera, player)
	if assist.target != weak:
		fail("rifle should pull toward the weakpoint")
	assist.weapon_mode = &"volley"
	assist.scan(camera, player)
	if assist.target != body:
		fail("volley should pull toward the body centre")
	_done(world)


func test_nothing_without_target_in_cone() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var assist: Assist = player.get_node("Look/AimAssist")
	var camera := player.get_node("Camera") as Camera3D
	var cam_y: float = camera.global_position.y
	# 5 degrees right: inside the pull cone (6) but outside the tracking cone (4)
	var box: CollisionObject3D = _add_box(world, Vector3(RANGE_M * tan(deg_to_rad(5.0)), cam_y, -RANGE_M), true, 0.2)
	await _ticks(2)
	for i: int in 3:
		assist.scan(camera, player)
		box.position.x += 0.5
		await _ticks(1)
		if assist.track_target != null or assist.track_delta != Vector2.ZERO:
			fail("tracked a target outside the cone")
	var lone := Assist.new()
	if lone.pull(camera, FRAME) != Vector2.ZERO:
		fail("pulled with no target at all")
	lone.free()
	_done(world)


func test_slowdown_at_half_strength() -> void:
	var world: Node3D = await _world()
	var player: Player = world.get_node("Player")
	var assist: Assist = player.get_node("Look/AimAssist")
	var camera := player.get_node("Camera") as Camera3D
	_add_box(world, Vector3(0.0, camera.global_position.y, -RANGE_M), false)
	await _ticks(2)
	var saved: float = Tune.data.aim_assist_strength
	Tune.data.aim_assist_strength = 0.5
	assist.scan(camera, player)
	if absf(assist.look_scale() - 0.85) > 0.001:
		fail("slowdown at 50%% strength should be 0.85, got %s" % assist.look_scale())
	Tune.data.aim_assist_strength = saved
	_done(world)


## Moves a dummy across the view at CROSS_DEG_S for a second, the reticle within 4 degrees of it;
## returns the mean deg/s the assist adds toward it.
func _cross(world: Node3D, player: Player, assist: Assist, camera: Camera3D, mode: StringName) -> float:
	var cam_y: float = camera.global_position.y
	var weak: bool = mode != &"volley"
	var box: CollisionObject3D = _add_box(world, Vector3(0.0, cam_y, -RANGE_M), weak, 0.3)
	var other: CollisionObject3D = _add_box(world, Vector3(0.0, cam_y + 50.0, -RANGE_M), not weak, 0.3)
	player.rotation.y = 0.0
	await _ticks(2)
	var total: float = 0.0
	var frames: int = 30
	var angle: float = 0.0
	for i: int in frames + 1:
		# the reticle trails the dummy by 1 degree, as when the stick lags
		box.position.x = RANGE_M * tan(deg_to_rad(angle))
		player.rotation.y = -deg_to_rad(angle - 1.0)
		await _ticks(1)
		assist.scan(camera, player)
		if i > 0:
			total += assist.pull(camera, FRAME).x
		angle += CROSS_DEG_S * FRAME
	box.queue_free()
	other.queue_free()
	await _ticks(2)
	assist.clear()
	return total / (frames * FRAME)


func _world() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	world.add_child(player)
	tree.root.add_child(world)
	player.set_physics_process(false)
	player.get_node("Look").set_process(false)
	await _ticks(1)
	return world


func _add_box(world: Node3D, at: Vector3, weak: bool, size := 1.0) -> CollisionObject3D:
	var box := FakeHurtbox.new()
	box.is_weakpoint = weak
	var shape := CollisionShape3D.new()
	var mesh := BoxShape3D.new()
	mesh.size = Vector3.ONE * size
	shape.shape = mesh
	box.add_child(shape)
	box.position = at
	world.add_child(box)
	return box


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _done(world: Node3D) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(world)
	world.free()
