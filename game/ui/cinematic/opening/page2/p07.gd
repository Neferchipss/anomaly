extends "res://ui/cinematic/opening/page2/panel_kit.gd"
## Panel 7, "It managed one step." (4 s): the lab goes over. The horizon stands upright in the window,
## tables and bottles fall across the frame, a gloved hand tears your strap open, then white.

const OutsideShader := preload("res://ui/cinematic/opening/page2/outside.gdshader")
const GRIP := Vector3(0.03, -0.235, -0.95)
const TEAR := 2.55

var _outside: ShaderMaterial
var _falling: Array[Dictionary] = []
var _hand: MeshInstance3D
var _sleeve := Node3D.new()
var _straps: Array[MeshInstance3D] = []
var _white: ColorRect
var _shards := Node3D.new()


func _length() -> float:
	return 4.0


func _build() -> void:
	_build_wall()
	_build_falling()
	_build_bed()
	_build_hand()
	key_light(Vector3(-0.55, 0.65, 0.35), Color(0.92, 0.94, 0.96), 1.35, 8.0)
	omni(Vector3(0.4, 0.7, -2.9), Color(0.75, 0.8, 0.85), 1.1, 3.5)
	_build_shards()
	_white = wash(Color(1, 1, 1, 0))


func _build_wall() -> void:
	var rust := comic(Color(0.17, 0.11, 0.09), Color(0.025, 0.02, 0.035))
	var plate := comic(Color(0.19, 0.21, 0.22), Color(0.03, 0.035, 0.055))
	_outside = ShaderMaterial.new()
	_outside.shader = OutsideShader
	var view := QuadMesh.new()
	view.size = Vector2(4.6, 2.7)
	part(view, Vector3(0.1, -0.1, -4.3), _outside)
	# the wall around the opening (x -1.55..1.75, y -1.20..1.05)
	box(Vector3(2.4, 4.0, 0.14), Vector3(-2.75, 0.3, -3.6), plate)
	box(Vector3(2.4, 4.0, 0.14), Vector3(2.95, 0.3, -3.6), plate)
	box(Vector3(3.3, 1.6, 0.14), Vector3(0.1, 1.85, -3.6), plate)
	box(Vector3(3.3, 1.6, 0.14), Vector3(0.1, -2.0, -3.6), plate)
	for x: float in [-1.55, -0.5, 1.75]:
		box(Vector3(0.09, 2.3, 0.1), Vector3(x, -0.07, -3.5), flat(INK))
	for y: float in [-1.20, 1.05]:
		box(Vector3(3.4, 0.09, 0.1), Vector3(0.1, y, -3.5), flat(INK))
	# the machine's ribs, now lying level
	for rib: Array in [[1.45, 0.16], [-1.65, 0.13]]:
		var points := PackedVector3Array()
		for j in 17:
			var x := lerpf(-3.2, 3.2, j / 16.0)
			points.append(Vector3(x, rib[0] + 0.22 * cos(x * 0.6), -3.35 + absf(x) * 0.22))
		part(tube_mesh(points, rib[1], 10), Vector3.ZERO, rust)
	# the old floor is a wall now, on the side everything slides to
	var tile := comic(Color(0.25, 0.27, 0.27), Color(0.03, 0.035, 0.055))
	for row in 9:
		for col in 8:
			box(Vector3(0.05, 0.34, 0.34), Vector3(2.55, -1.3 + row * 0.355, -3.3 + col * 0.355), tile)


func _build_falling() -> void:
	var steel := comic(Color(0.22, 0.25, 0.27), Color(0.025, 0.03, 0.05))
	var sheet := comic(Color(0.55, 0.55, 0.52), Color(0.07, 0.07, 0.11))
	var dark := comic(Color(0.07, 0.06, 0.07), Color(0.01, 0.01, 0.02))
	# start, velocity, start spin (deg), spin speed (deg/s)
	for table: Array in [[Vector3(-0.55, 0.55, -2.6), Vector3(0.30, -0.04, 0.0), Vector3(14, 25, 62), Vector3(9, 8, 17), true],
			[Vector3(-2.3, -0.15, -2.9), Vector3(0.62, -0.08, 0.05), Vector3(10, -30, 40), Vector3(12, 14, 36), false],
			[Vector3(0.95, -0.05, -2.4), Vector3(0.34, -0.09, 0.02), Vector3(20, 40, -55), Vector3(10, -20, 30), false]]:
		var node := Node3D.new()
		add_child(node)
		box(Vector3(0.95, 0.06, 0.44), Vector3.ZERO, steel, node)
		for x: float in [-0.43, 0.43]:
			for z: float in [-0.18, 0.18]:
				cylinder(0.022, 0.46, Vector3(x, -0.26, z), dark, node)
		box(Vector3(0.86, 0.025, 0.02), Vector3(0, -0.34, 0.18), dark, node)
		if table[4]:
			var shape := CapsuleMesh.new()
			shape.radius = 0.11
			shape.height = 0.66
			var body := part(shape, Vector3(-0.08, 0.09, 0), sheet, node)
			body.rotation_degrees.z = 90.0
			body.scale = Vector3(0.75, 1.0, 1.25)
			ball(0.078, Vector3(0.33, 0.10, 0), sheet, node)
		_falling.append({"node": node, "at": table[0], "vel": table[1], "rot": table[2], "spin": table[3]})
	# amber bottles trailing their hoses
	var rng := RandomNumberGenerator.new()
	rng.seed = 2036
	for i in 11:
		var node := Node3D.new()
		add_child(node)
		cylinder(0.038, 0.13, Vector3.ZERO, glow(AMBER, 1.15), node)
		cylinder(0.042, 0.025, Vector3(0, 0.075, 0), dark, node)
		cylinder(0.016, 0.04, Vector3(0, 0.105, 0), dark, node)
		cylinder(0.042, 0.015, Vector3(0, -0.068, 0), dark, node)
		var hose := PackedVector3Array()
		for j in 9:
			hose.append(Vector3(-j * 0.028, 0.12 + sin(j * 0.8 + i) * 0.03, 0))
		part(tube_mesh(hose, 0.007, 6), Vector3.ZERO, dark, node)
		var at := Vector3(rng.randf_range(-2.4, 0.9), rng.randf_range(-0.15, 0.95), rng.randf_range(-2.9, -1.7))
		var vel := Vector3(rng.randf_range(0.35, 0.75), rng.randf_range(-0.18, 0.04), 0.0)
		var spin := Vector3(rng.randf_range(-90, 90), 0, rng.randf_range(-160, 160))
		var rot := Vector3(rng.randf_range(0, 360), 0, rng.randf_range(0, 360))
		_falling.append({"node": node, "at": at, "vel": vel, "rot": rot, "spin": spin})
	# loose pages
	for i in 14:
		var node := Node3D.new()
		add_child(node)
		box(Vector3(0.10, 0.14, 0.003), Vector3.ZERO, sheet, node)
		var at := Vector3(rng.randf_range(-2.6, 0.8), rng.randf_range(-0.3, 1.1), rng.randf_range(-3.1, -1.9))
		var rot := Vector3(rng.randf_range(0, 360), rng.randf_range(0, 360), rng.randf_range(0, 360))
		_falling.append({"node": node, "at": at, "vel": Vector3(rng.randf_range(0.4, 0.9), -0.1, 0), "rot": rot,
			"spin": Vector3(120, 90, 60)})


## The window's glass, all of it at once, in the last half second.
func _build_shards() -> void:
	add_child(_shards)
	var bright := glow(Color(0.75, 0.85, 0.95), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		var mesh := PrismMesh.new()
		mesh.size = Vector3(rng.randf_range(0.05, 0.2), rng.randf_range(0.08, 0.3), 0.004)
		mesh.left_to_right = rng.randf()
		var at := Vector3(rng.randf_range(-1.45, 1.65), rng.randf_range(-1.1, 0.95), -3.45)
		var shard := part(mesh, at, bright, _shards)
		shard.set_meta(&"at", at)
		shard.set_meta(&"vel", Vector3(rng.randf_range(-0.6, 2.2), rng.randf_range(-0.9, 0.9), rng.randf_range(1.2, 4.0)))
		shard.set_meta(&"spin", Vector3(rng.randf_range(-9, 9), rng.randf_range(-9, 9), rng.randf_range(-9, 9)))


## Your own chest under the sheet, lying towards the camera.
func _build_bed() -> void:
	var sheet := comic(Color(0.36, 0.37, 0.36), Color(0.045, 0.045, 0.08))
	var chest := ball(0.3, Vector3(0.0, -0.58, -0.95), sheet)
	chest.scale = Vector3(1.25, 0.9, 1.7)
	for side: float in [-1.0, 1.0]:
		var leg := ball(0.12, Vector3(side * 0.14, -0.62, -1.75), sheet)
		leg.scale = Vector3(0.8, 0.8, 2.8)
	var steel := comic(Color(0.24, 0.26, 0.28), Color(0.025, 0.03, 0.05))
	for side: float in [-1.0, 1.0]:
		cylinder(0.022, 1.7, Vector3(side * 0.52, -0.56, -1.35), steel).rotation_degrees.x = 90.0
	var leather := comic(Color(0.13, 0.08, 0.05), Color(0.03, 0.02, 0.03))
	for side in 2:
		_straps.append(part(null, Vector3.ZERO, leather))
	var metal := comic(Color(0.45, 0.43, 0.38))
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.07, 0.09, 0.09), Vector3(side * 0.52, -0.55, -0.95), metal)


func _build_hand() -> void:
	var glove := comic(Color(0.075, 0.07, 0.085), Color(0.008, 0.008, 0.014))
	glove.set_shader_parameter(&"specular_strength", 1.6)
	glove.set_shader_parameter(&"specular_threshold", 0.55)
	glove.set_shader_parameter(&"specular_color", Color(0.45, 0.5, 0.6))
	_hand = hand_arm(glove)
	var coat := comic(Color(0.17, 0.14, 0.11), Color(0.022, 0.018, 0.028))
	add_child(_sleeve)
	var points := PackedVector3Array([Vector3(-0.75, 0.0, 0), Vector3(-0.45, 0.005, 0), Vector3(-0.2, 0.0, 0),
		Vector3(0.02, 0.0, 0), Vector3(0.11, 0.0, 0)])
	part(tube_mesh(points, 0.072, 18, 0.9), Vector3.ZERO, coat, _sleeve)
	cylinder(0.078, 0.04, Vector3(0.11, 0, 0), coat, _sleeve).rotation_degrees.z = 90.0


## One half of the strap: from the bed's rail to where the glove holds it, or its torn end.
func _strap_half(side: float, end: Vector3, torn: float) -> ArrayMesh:
	var rail := Vector3(side * 0.52, -0.55, -0.95)
	var mid := Vector3(side * 0.27, lerpf(-0.265, -0.33, torn), -0.93)
	var points := PackedVector3Array()
	for i in 17:
		var h := i / 16.0
		points.append(rail.bezier_interpolate(mid, mid, end, h))
	return tube_mesh(points, 0.052, 12, 0.14)


func _pose(_time: float) -> void:
	# the lab goes over: everything slides to the right, faster and faster
	var fall := t + t * t * 0.16
	for f: Dictionary in _falling:
		var node: Node3D = f["node"]
		node.position = f["at"] + f["vel"] * fall
		node.rotation_degrees = f["rot"] + f["spin"] * fall
	var burst := maxf(t - 3.3, 0.0)
	_shards.visible = burst > 0.0
	for shard: Node3D in _shards.get_children():
		shard.position = shard.get_meta(&"at") + shard.get_meta(&"vel") * burst
		shard.rotation = shard.get_meta(&"spin") * burst
	_outside.set_shader_parameter(&"slide", sin(t * 7.0) * 0.006 * ramp(1.5, 3.0))

	# the hand reaches in, closes on the strap, heaves and tears it open
	var reach := ramp(0.35, 1.45)
	var heave := ramp(1.9, TEAR)
	var yank := ramp(TEAR, TEAR + 0.22)
	var fingers := Vector3(0.50, -0.80, -0.33).normalized()
	var palm := Vector3(0.1, -0.25, -1.0)
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	var basis := Basis(fingers, palm, fingers.cross(palm)).scaled(Vector3.ONE * 1.12)
	var pull := Vector3(-0.015, 0.05, 0.015) * heave + Vector3(-0.17, 0.17, 0.04) * yank
	var grip_at := Vector3(-0.45, 0.45, 0.0).lerp(Vector3.ZERO, reach) + GRIP + pull
	grip_at += Vector3(sin(t * 47.0), sin(t * 39.0), 0) * 0.006 * heave * (1.0 - yank)
	_hand.transform = Transform3D(basis, grip_at - basis * Vector3(0.285, 0.035, 0.0))
	_sleeve.transform = _hand.transform
	pose_hand(_hand, 0.5 * (1.0 - ramp(1.0, 1.45)), ramp(1.15, 1.6))

	var torn := ramp(TEAR, TEAR + 0.18)
	var held := GRIP.lerp(grip_at, ramp(1.45, 1.6))
	if t < TEAR:
		_straps[0].mesh = _strap_half(-1.0, held, 0.0)
		_straps[1].mesh = _strap_half(1.0, held, 0.0)
	else:
		# one half leaves with the glove, the other whips back
		_straps[0].mesh = _strap_half(-1.0, held, 0.0)
		_straps[1].mesh = _strap_half(1.0, GRIP.lerp(Vector3(0.40, -0.42, -0.80), torn), torn)

	var tilt := deg_to_rad(lerpf(2.0, 13.0, ramp(0.0, 4.0)))
	var rumble := (0.004 + 0.012 * ramp(2.4, 3.8)) + 0.012 * exp(-absf(t - TEAR) * 8.0)
	var jolt := Vector3(sin(t * 57.0), sin(t * 43.0), 0) * rumble
	aim(Vector3(0, 0.02, 0.02) + breathe(0.008) + jolt, Vector3(0.02, -0.06, -2.0) + jolt, tilt)
	shot.fov = lerpf(58.0, 54.0, ramp(0.0, 4.0))
	_white.color.a = ramp(3.6, 4.0)
