extends "res://levels/cinematics/film/s05_shot.gd"
## s05b: seen from knee height past a black wreck: the pack staggered from very near to far, all facing us,
## the Brute over them, the Herald high on a pile of cars with cables running out. One lightning strike, and
## for a moment they are all black against white.

const BruteVisual := preload("res://enemies/brute/brute_visual.gd")
const HeraldVisual := preload("res://enemies/herald/herald_visual.gd")
const TRUCK := preload("res://art/props/sam3d/wreck_truck.tscn")
const BUS := preload("res://art/props/sam3d/wreck_bus.tscn")
## [spot, yaw, has bottles]: near to far, facing the lens (+Z).
const PACK: Array = [
	[Vector3(1.6, 0.0, 2.0), PI + 0.3, true], [Vector3(-0.7, 0.0, 0.4), PI - 0.2, false],
	[Vector3(0.75, 0.0, -2.2), PI + 0.1, true], [Vector3(3.6, 0.0, -2.8), PI + 0.45, false],
	[Vector3(-4.6, 0.0, -2.0), PI - 0.6, true], [Vector3(5.6, 0.0, -7.0), PI + 0.55, true],
]
const PILE_AT := Vector3(2.6, 0.0, -11.0)
## [prop, x, z, yaw, size, tilt].
const YARD: Array = [
	["wreck_bus", -12.0, -15.0, 0.9, 1.2, 0.08], ["dead_tree", -8.0, -19.0, 1.0, 1.7], ["wreck_truck", 11.5, -15.0, 2.1, 1.1],
	["dead_tree", 14.0, -24.0, 3.4, 2.0], ["scrap_pile", 7.6, -13.0, 0.4, 1.3], ["water_tank", -19.0, -30.0, 0.0, 2.4],
	["scrap_pile", -6.4, -9.5, 2.0, 1.0], ["tyre_stack", 4.6, -0.6, 0.3, 0.7],
	["rubble_pile", -5.8, -4.0, 0.0, 0.7], ["wreck_truck", 19.0, -33.0, 0.4, 1.3],
]
const STRIKE_S := 1.35
const HORIZON := Color("8a4a45")

var _pack: Array[Node3D] = []
var _brute: Node3D
var _herald: Node3D
var _cables: Array[ImmediateMesh] = []
var _env: Environment
var _sky: ShaderMaterial
var _lights: Array[DirectionalLight3D] = []
var _energies: Array[float] = []
var _posed: bool = false


func _build() -> void:
	_env = Kit.environment(self, Color.BLACK, Color.BLACK, Color("4a3458"), 0.22, Color("2c1c2c"), 0.012)
	_sky = Kit.storm(_env)
	_env.sky_rotation = Vector3(deg_to_rad(-2.0), 0.0, 0.0)
	Kit.ground(self, Color("4a2c28"), false)
	# The yard they came out of, dark behind them.
	Kit.Desert.place(self, YARD, func(_x: float, _z: float) -> float: return 0.0)
	var feet := PackedVector3Array()
	for i: int in 9:
		feet.append(Vector3(-34.0 + i * 8.0, 0.0, -24.0 - 3.0 * absf(i - 4.0)))
	Kit.Desert.telegraph(self, feet, 7.0, Kit.comic(Color("140e13")), 8)
	# Low light from behind and one side: the pack reads as shapes with a bright edge.
	_lights = [Kit.sun(self, Vector3(-18.0, 148.0, 0.0), Color("ffa070"), 1.6),
			Kit.sun(self, Vector3(-24.0, 40.0, 0.0), Color("b4a6e8"), 0.45, false)]
	for light: DirectionalLight3D in _lights:
		_energies.append(light.light_energy)
	for spot: Array in PACK:
		var jackal: Node3D = Kit.pouncer(self) if spot[2] else Kit.claw(self)
		jackal.position = spot[0]
		jackal.rotation.y = spot[1]
		_pack.append(jackal)
	_brute = BruteVisual.new()
	add_child(_brute)
	_brute.process_mode = Node.PROCESS_MODE_DISABLED
	_brute.position = Vector3(-3.0, 0.0, -4.4)
	_brute.rotation.y = PI - 0.15
	_brute.scale = Vector3.ONE * 1.38
	var black := Kit.comic(Color("140e13"))
	# The car pile the Herald stands on: a bus, a truck across it, another on top.
	var top: float = _stack(BUS, PILE_AT, 0.4, 1.0, black)
	top = _stack(TRUCK, Vector3(PILE_AT.x - 0.3, top - 0.25, PILE_AT.z), -0.5, 1.0, black)
	top = _stack(TRUCK, Vector3(PILE_AT.x, top - 0.35, PILE_AT.z), 2.7, 0.75, black)
	_stack(TRUCK, PILE_AT + Vector3(3.4, -0.3, 1.0), 1.9, 0.9, black)
	_stack(TRUCK, PILE_AT + Vector3(-3.2, -0.3, 0.8), -2.3, 0.85, black)
	_herald = HeraldVisual.new()
	add_child(_herald)
	_herald.process_mode = Node.PROCESS_MODE_DISABLED
	_herald.position = Vector3(PILE_AT.x, top - 0.1, PILE_AT.z)
	_herald.rotation.y = PI
	for i: int in _pack.size():
		var cable := ImmediateMesh.new()
		Kit.mesh(self, cable, black)
		_cables.append(cable)
	# The wreck close to the lens, black and soft.
	_stack(TRUCK, Vector3(-2.6, -0.22, 2.3), 0.9, 0.62, Kit.glow(Color("060406"), 0.0))
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_near_enabled = true
	lens.dof_blur_near_distance = 2.6
	lens.dof_blur_near_transition = 0.8
	lens.dof_blur_amount = 0.09
	camera.attributes = lens


## Sets a wreck down at `at`, painted `mat`, and returns the height of its top.
func _stack(scene: PackedScene, at: Vector3, yaw: float, size: float, mat: Material) -> float:
	var prop := scene.instantiate() as Node3D
	add_child(prop)
	prop.position = at
	prop.rotation.y = yaw
	prop.scale = Vector3.ONE * size
	var top: float = at.y
	for found: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var piece := found as MeshInstance3D
		piece.material_override = mat
		var box: AABB = (global_transform.affine_inverse() * piece.global_transform) * piece.get_aabb()
		top = maxf(top, box.end.y)
	return top


func _show(time: float, step: float) -> void:
	# One strike: white sky, every light on the pack gone.
	var since: float = time - STRIKE_S
	var bolt: float = 0.0
	if since >= 0.0:
		bolt = 1.0 if since < 0.16 else exp(-(since - 0.16) * 11.0)
		if since > 0.06 and since < 0.09:
			bolt = 0.25
	var dark: float = 1.0 - clampf(bolt, 0.0, 1.0)
	for i: int in _lights.size():
		_lights[i].light_energy = _energies[i] * dark
	_env.ambient_light_energy = 0.22 * dark
	_env.fog_light_color = Color("2c1c2c").lerp(Color("b8b4d8"), bolt)
	_sky.set_shader_parameter(&"horizon", HORIZON.lerp(Color("f4f0ff"), bolt))
	_sky.set_shader_parameter(&"mid", Color("2c2438").lerp(Color("d8d4f4"), bolt))
	_sky.set_shader_parameter(&"top", Color("0b0a12").lerp(Color("9a96c0"), bolt))
	_sky.set_shader_parameter(&"cloud", Color("17121f").lerp(Color("b0acd0"), bolt))
	_sky.set_shader_parameter(&"drift", time * 0.1)
	for i: int in _pack.size():
		# Out of step with each other from the first frame.
		_pack[i].call(&"update_pose", step + (0.0 if _posed else 0.41 * i), 0.0)
		if (PACK[i] as Array)[2]:
			var beat: float = pow(maxf(0.0, sin((time * 0.9 - i * 0.13) * TAU)), 8.0)
			Kit.glow_tank(_pack[i], (0.55 + 0.7 * beat) * dark)
	_posed = true
	_brute.call(&"update_pose", step, 0.0)
	_herald.call(&"update_pose", step, 0.0)
	var here: Transform3D = global_transform.affine_inverse()
	var crown: Vector3 = here * (_herald.call(&"get_crown_world_position") as Vector3)
	for i: int in _pack.size():
		var back: Vector3 = (PACK[i] as Array)[0] + Vector3(0.0, 1.25, -0.2)
		var points := PackedVector3Array()
		for k: int in 19:
			var u: float = k / 18.0
			var at: Vector3 = crown.lerp(back, u)
			at.y = maxf(0.05, at.y - sin(u * PI) * (1.1 + 0.2 * i))
			points.append(at)
		Kit.tube(_cables[i], points, 0.04)
	var k: float = smoothstep(0.0, 3.0, time)
	aim(Vector3(0.35, 0.62, 5.6).lerp(Vector3(0.1, 0.56, 5.0), k), Vector3(0.1, 2.0, -4.0), 52.0)
