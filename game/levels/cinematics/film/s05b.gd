extends "res://levels/cinematics/film/s05_shot.gd"
## s05b: the pack, the Brute behind it, the Herald above, cables running out to them. Storm light.

const BruteVisual := preload("res://enemies/brute/brute_visual.gd")
const HeraldVisual := preload("res://enemies/herald/herald_visual.gd")
## [spot, yaw]: the Jackals face the camera (+Z), a wedge with the lead one forward.
const PACK: Array = [
	[Vector3(0.0, 0.0, 0.0), PI + 0.75], [Vector3(-2.1, 0.0, -1.5), PI - 0.85], [Vector3(2.2, 0.0, -1.3), PI + 0.85],
	[Vector3(-4.3, 0.0, -3.2), PI - 0.95], [Vector3(4.6, 0.0, -3.0), PI + 0.95],
]
const HERALD_AT := Vector3(0.9, 4.3, -9.5)

var _pack: Array[Node3D] = []
var _brute: Node3D
var _herald: Node3D
var _cables: Array[ImmediateMesh] = []
var _sky: Environment
var _bolt: DirectionalLight3D
var _was: float = 0.0


func _build() -> void:
	_sky = Kit.environment(self, Color("17121f"), Color("8d5560"), Color("5a4668"), 0.25, Color("3b2233"), 0.014)
	Kit.ground(self, Color("694238"))
	# Low light from behind and one side: the pack reads as shapes with a bright edge.
	Kit.sun(self, Vector3(-20.0, 152.0, 0.0), Color("ffb47e"), 1.7)
	Kit.sun(self, Vector3(-28.0, 55.0, 0.0), Color("b4a6e8"), 0.55, false)
	_bolt = Kit.sun(self, Vector3(-55.0, -150.0, 0.0), Color("cfd2ff"), 0.0, false)
	for spot: Array in PACK:
		var jackal: Node3D = Kit.jackal(self, 2.2)
		jackal.position = spot[0]
		jackal.rotation.y = spot[1]
		_pack.append(jackal)
	_brute = BruteVisual.new()
	add_child(_brute)
	_brute.process_mode = Node.PROCESS_MODE_DISABLED
	_brute.position = Vector3(-2.3, 0.0, -5.4)
	_brute.rotation.y = PI - 0.15
	# The rock the Herald stands on.
	var rock := Kit.comic(Color("3d2830"))
	for part: Array in [[2.8, 4.4, 2.2, Vector3.ZERO], [1.5, 2.6, 1.3, Vector3(1.9, -0.9, 0.9)],
			[1.3, 2.0, 1.2, Vector3(-1.8, -1.2, 0.6)]]:
		var shape := CylinderMesh.new()
		shape.bottom_radius = part[0]
		shape.height = part[1]
		shape.top_radius = part[2] * 0.6
		shape.radial_segments = 7
		var at: Vector3 = part[3]
		Kit.mesh(self, shape, rock, Vector3(HERALD_AT.x + at.x, float(part[1]) * 0.5 - 0.1, HERALD_AT.z + at.z))
	_herald = HeraldVisual.new()
	add_child(_herald)
	_herald.process_mode = Node.PROCESS_MODE_DISABLED
	_herald.position = HERALD_AT
	_herald.rotation.y = PI
	var black := Kit.comic(Color("1a1216"))
	for i: int in _pack.size():
		var cable := ImmediateMesh.new()
		var node := MeshInstance3D.new()
		node.mesh = cable
		node.material_override = black
		add_child(node)
		_cables.append(cable)


func _show(time: float, step: float) -> void:
	for i: int in _pack.size():
		_pack[i].call(&"update_pose", step + (0.37 * i if _was == 0.0 else 0.0), 0.0)
	_was = 1.0
	_brute.call(&"update_pose", step, 0.0)
	_herald.call(&"update_pose", step, 0.0)
	var crown: Vector3 = _herald.call(&"get_crown_world_position")
	crown = global_transform.affine_inverse() * crown
	for i: int in _pack.size():
		var tank: Vector3 = global_transform.affine_inverse() \
				* (_pack[i].get_meta(&"tank") as Node3D).global_position
		var points := PackedVector3Array()
		for k: int in 17:
			var u: float = k / 16.0
			var at: Vector3 = crown.lerp(tank, u)
			at.y -= sin(u * PI) * (0.8 + 0.25 * i)
			points.append(at)
		Kit.tube(_cables[i], points, 0.05)
		var pulse: float = 1.0 + 0.5 * pow(maxf(0.0, sin((time * 0.9 - i * 0.13) * TAU)), 8.0)
		(_pack[i].get_meta(&"tank_glow") as StandardMaterial3D).emission_energy_multiplier = 1.8 * pulse
	# Two lightning strikes.
	var bolt: float = 0.0
	for at_s: float in [0.45, 2.1]:
		if time >= at_s:
			bolt = maxf(bolt, exp(-(time - at_s) * 9.0))
	_bolt.light_energy = 2.2 * bolt
	(_sky.sky.sky_material as ProceduralSkyMaterial).sky_horizon_color = Color("8d5560").lerp(Color("c9b6e0"), bolt)
	var k: float = smoothstep(0.0, 3.0, time)
	aim(Vector3(1.5, 0.75, 6.2).lerp(Vector3(0.7, 0.95, 5.2), k), Vector3(0.0, 2.35, -3.0), 52.0)
