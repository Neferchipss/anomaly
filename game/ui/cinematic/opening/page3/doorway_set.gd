extends "res://ui/cinematic/opening/page3/panel.gd"
## Panels 10 and 11: the doorway and the chair, with the man on it or gone. One scene, one camera.
## Panel 11 (6 s): nothing for 2 s, the hand comes in, slows at the cup, goes past it, closes on the gun.

const Hand := preload("res://ui/cinematic/opening/page3/hand.gd")
const CUP: PackedScene = preload("res://art/props/remnants/tin_cup.tscn")
const SEAT_Y := 0.55
const CUP_AT := Vector3(0.21, SEAT_Y, -0.06)
const GUN_AT := Vector3(-0.02, SEAT_Y + 0.028, 0.08)
## Wrist position and heading (degrees, 0 = away from the camera, 90 = to the left).
const HAND_OFF := Vector4(0.95, 0.8, 0.9, 40.0)
const HAND_CUP := Vector4(0.41, 0.79, 0.19, 50.0)
const HAND_OVER := Vector4(0.3, 0.77, 0.21, 66.0)
const HAND_GUN := Vector4(0.235, 0.648, 0.2, 80.0)

@export var man_present := false

var _reels: Array[Node3D] = []
var _head: Node3D
var _chest: Node3D
var _tank: ShaderMaterial
var _tank_light: OmniLight3D
var _hand: Node3D
var _gun: Node3D


func _build() -> void:
	Kit.environment(self, 60.0, 600.0)
	_build_room()
	_build_outside()
	_build_chair()
	if man_present:
		_build_man()
	else:
		_build_seat_things()
		_build_footprints()
		_hand = Node3D.new()
		_hand.set_script(Hand)
		add_child(_hand)
		_hand.scale = Vector3.ONE * 1.25
	Kit.sun(self, Vector3(0.22, -0.5, 1.0), Color(1.0, 0.72, 0.52), 1.5, 30.0)
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.9, 0.8)
	key.light_energy = 3.6
	key.spot_range = 5.0
	key.spot_angle = 31.0
	key.spot_angle_attenuation = 0.3
	key.shadow_enabled = true
	add_child(key)
	key.look_at_from_position(Vector3(-1.3, 2.3, 0.75), Vector3(0.05, 0.55, 0.0))
	if man_present:
		# The man stays a shape against the dusk.
		key.light_energy = 0.7


func _build_room() -> void:
	var wall := Kit.mat(Color("4a3a36"), Color(0.09, 0.065, 0.09))
	var frame := Kit.mat(Color("6e4a36"), Color(0.14, 0.09, 0.1))
	var floor_mat := Kit.mat(Color("5e463c"), Color(0.1, 0.075, 0.11))
	Kit.box(self, Vector3(6.0, 0.2, 4.6), floor_mat, Vector3(0.0, -0.1, 0.7))
	for side: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(3.0, 3.0, 0.25), wall, Vector3(side * 2.45, 1.5, -1.6))
		Kit.box(self, Vector3(0.12, 1.75, 0.32), frame, Vector3(side * 0.95, 0.87, -1.6), Vector3(0, 0, side * 0.8))
		Kit.box(self, Vector3(0.25, 3.0, 4.8), wall, Vector3(side * 3.0, 1.5, 0.7))
		# Planks give the dark wall its lines.
		for i: int in 5:
			Kit.box(self, Vector3(0.025, 3.0, 0.02), Kit.mat(Kit.INK, Kit.INK, false),
					Vector3(side * (1.3 + 0.37 * i), 1.5, -1.47), Vector3(0, 0, sin(i * 2.7 + side) * 1.2))
	Kit.box(self, Vector3(1.9, 1.4, 0.25), wall, Vector3(0.0, 2.45, -1.6))
	Kit.box(self, Vector3(2.15, 0.12, 0.32), frame, Vector3(0.0, 1.73, -1.6), Vector3(0, 0, -0.6))
	Kit.box(self, Vector3(6.0, 0.2, 4.6), wall, Vector3(0.0, 3.1, 0.7))
	Kit.box(self, Vector3(6.0, 3.0, 0.25), wall, Vector3(0.0, 1.5, 3.0))


func _build_outside() -> void:
	var sand := Kit.mat(Color("e8c493"), Color(0.5, 0.33, 0.28), false)
	Kit.box(self, Vector3(900.0, 0.2, 900.0), sand, Vector3(0.0, -0.12, -451.5))
	Kit.wreck(self, 230.0, 0.15, 17.0)


func _build_chair() -> void:
	var wood := Kit.mat(Color("8d5f3e"), Color(0.16, 0.09, 0.09))
	var chair := Kit.pivot(self, Vector3.ZERO, Vector3(0.0, 6.0, 0.0))
	for i: int in 4:
		Kit.box(chair, Vector3(0.82, 0.05, 0.128), wood, Vector3(0.0, SEAT_Y - 0.026, -0.2 + i * 0.134))
	for x: float in [-0.37, 0.37]:
		Kit.box(chair, Vector3(0.06, 0.53, 0.06), wood, Vector3(x, 0.265, 0.21))
		Kit.box(chair, Vector3(0.065, 1.22, 0.06), wood, Vector3(x, 0.61, -0.29), Vector3(-2.0, 0.0, 0.0))
		Kit.box(chair, Vector3(0.035, 0.035, 0.48), wood, Vector3(x, 0.2, -0.04))
	Kit.box(chair, Vector3(0.8, 0.11, 0.035), wood, Vector3(0.0, 1.14, -0.31))
	Kit.box(chair, Vector3(0.74, 0.06, 0.03), wood, Vector3(0.0, 0.86, -0.3))


func _build_recorder(parent: Node3D, pos: Vector3, rot: Vector3, size: float) -> void:
	var at := Kit.pivot(parent, pos, rot)
	at.scale = Vector3.ONE * size
	var body := Kit.mat(Color("6f7268"), Color(0.14, 0.13, 0.17))
	var deck := Kit.mat(Color("b9b4a4"), Color(0.2, 0.18, 0.2))
	var dark := Kit.mat(Kit.INK, Kit.INK, false)
	Kit.box(at, Vector3(0.33, 0.085, 0.24), body, Vector3(0.0, 0.043, 0.0))
	Kit.box(at, Vector3(0.31, 0.008, 0.17), deck, Vector3(0.0, 0.089, -0.025))
	for x: float in [-0.076, 0.076]:
		var reel := Kit.pivot(at, Vector3(x, 0.1, -0.035))
		Kit.cyl(reel, 0.068, 0.012, dark)
		Kit.cyl(reel, 0.02, 0.018, deck)
		for s: int in 3:
			var spoke := Kit.pivot(reel, Vector3.ZERO, Vector3(0.0, 120.0 * s, 0.0))
			Kit.box(spoke, Vector3(0.022, 0.004, 0.045), deck, Vector3(0.0, 0.007, 0.038))
		_reels.append(reel)
	Kit.box(at, Vector3(0.22, 0.004, 0.006), dark, Vector3(0.0, 0.095, 0.028))
	for i: int in 4:
		Kit.box(at, Vector3(0.042, 0.022, 0.04), deck if i != 0 else dark, Vector3(-0.08 + i * 0.053, 0.097, 0.088))


func _build_seat_things() -> void:
	_build_recorder(self, Vector3(-0.235, SEAT_Y + 0.004, -0.09), Vector3(14.0, 16.0, 0.0), 0.95)

	var cup: Node3D = CUP.instantiate()
	cup.position = CUP_AT
	cup.rotation_degrees.y = 150.0
	cup.scale = Vector3.ONE * 1.3
	add_child(cup)
	var tin := Kit.mat(Color("aeb2b0"), Color(0.2, 0.2, 0.26))
	tin.set_shader_parameter("specular_strength", 0.7)
	for node: Node in [cup] + cup.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			(node as MeshInstance3D).material_override = tin
	var water := Kit.mat(Color("8fc4cc"), Color(0.22, 0.34, 0.4), false)
	water.set_shader_parameter("specular_strength", 1.2)
	Kit.cyl(self, 0.05, 0.004, water, CUP_AT + Vector3(0.0, 0.115, 0.0))

	_gun = Kit.pivot(self, GUN_AT, Vector3(16.0, -8.0, 0.0))
	var steel := Kit.mat(Color("7d8490"), Color(0.11, 0.1, 0.16), false)
	steel.set_shader_parameter("specular_strength", 0.9)
	var grip := Kit.mat(Color("3a2c2a"), Color(0.09, 0.06, 0.08), false)
	var ink := Kit.mat(Kit.INK, Kit.INK, false)
	# Side profile, barrel to the left; laid on the seat with the grip towards the camera.
	_slab([Vector2(-0.19, 0.0), Vector2(-0.19, 0.055), Vector2(-0.175, 0.068), Vector2(0.1, 0.068),
			Vector2(0.11, 0.055), Vector2(0.11, 0.0)], 0.04, steel)
	_slab([Vector2(-0.17, 0.0), Vector2(0.1, 0.0), Vector2(0.095, -0.025), Vector2(-0.165, -0.022)], 0.032, steel)
	_slab([Vector2(0.025, -0.022), Vector2(0.095, -0.022), Vector2(0.14, -0.135), Vector2(0.07, -0.15)],
			0.046, grip)
	_slab([Vector2(-0.05, -0.022), Vector2(-0.038, -0.022), Vector2(-0.026, -0.068), Vector2(0.05, -0.068),
			Vector2(0.048, -0.08), Vector2(-0.036, -0.08)], 0.016, steel)
	_slab([Vector2(0.002, -0.022), Vector2(0.016, -0.022), Vector2(0.008, -0.056), Vector2(-0.002, -0.054)],
			0.012, ink)
	for i: int in 4:
		Kit.box(_gun, Vector3(0.008, 0.002, 0.048), ink, Vector3(0.05 + i * 0.014, 0.021, -0.036))


## One flat piece of the pistol: a profile in the seat's plane (x along the barrel, y away from the grip).
func _slab(profile: Array, thickness: float, material: Material) -> void:
	var shape := CSGPolygon3D.new()
	shape.polygon = PackedVector2Array(profile)
	shape.depth = thickness
	shape.material = material
	shape.rotation_degrees.x = -90.0
	shape.position.y = thickness * 0.5
	_gun.add_child(shape)


func _build_footprints() -> void:
	var print_mat := Kit.mat(Color("46291f"), Color(0.12, 0.07, 0.09), false)
	for i: int in 16:
		var z: float = -0.55 - i * 0.62
		var x: float = 0.42 + sin(i * 0.33) * 0.22 + (0.13 if i % 2 == 0 else -0.13)
		var at := Kit.pivot(self, Vector3(x, 0.004, z), Vector3(0.0, -6.0 if i % 2 == 0 else 6.0, 0.0))
		Kit.cyl(at, 0.09, 0.006, print_mat, Vector3(0.0, 0.0, -0.07)).scale = Vector3(1.0, 1.0, 1.5)
		Kit.cyl(at, 0.068, 0.006, print_mat, Vector3(0.0, 0.0, 0.11))


func _build_man() -> void:
	var coat := Kit.mat(Color("1c1519"), Color(0.045, 0.03, 0.05), false)
	coat.set_shader_parameter("specular_strength", 0.0)
	Kit.tube(self, [Vector3(0.0, 0.62, -0.08), Vector3(0.0, 0.86, -0.15), Vector3(0.0, 1.07, -0.13),
			Vector3(0.0, 1.16, -0.11)], [0.2, 0.18, 0.21, 0.12], coat, 20)
	_chest = Kit.pivot(self, Vector3(0.0, 1.09, -0.12))
	Kit.tube(_chest, [Vector3(-0.26, -0.03, 0.0), Vector3(0.0, 0.04, 0.0), Vector3(0.26, -0.03, 0.0)],
			[0.11, 0.13, 0.11], coat)
	for s: float in [-1.0, 1.0]:
		Kit.tube(self, [Vector3(s * 0.25, 1.07, -0.12), Vector3(s * 0.33, 0.8, -0.03),
				Vector3(s * 0.1, 0.74, 0.2)], [0.075, 0.06, 0.04], coat)
		Kit.ball(self, 0.045, coat, Vector3(s * 0.08, 0.735, 0.23))
		Kit.tube(self, [Vector3(s * 0.11, 0.62, -0.1), Vector3(s * 0.21, 0.63, 0.29),
				Vector3(s * 0.23, 0.08, 0.34), Vector3(s * 0.24, 0.05, 0.45)], [0.1, 0.085, 0.065, 0.06], coat)
		# The coat's skirt hangs over the front of the seat.
		Kit.tube(self, [Vector3(s * 0.16, 0.62, -0.02), Vector3(s * 0.33, 0.5, 0.2),
				Vector3(s * 0.38, 0.24, 0.24)], [0.11, 0.07, 0.025], coat)
	_build_recorder(self, Vector3(0.0, 0.73, 0.23), Vector3(38.0, 0.0, 0.0), 0.62)
	_head = Kit.pivot(self, Vector3(0.0, 1.17, -0.11))
	Kit.tube(_head, [Vector3.ZERO, Vector3(0.0, 0.09, 0.01)], [0.065, 0.055], coat)
	Kit.ball(_head, 0.105, coat, Vector3(0.0, 0.17, 0.02), Vector3(0.92, 1.12, 1.0))

	# The tank on his back, high enough to show past his shoulder.
	_tank = Kit.glow(1.6)
	var iron := Kit.mat(Color("2a2024"), Color(0.06, 0.04, 0.06), false)
	var tank := Kit.pivot(self, Vector3(0.31, 1.24, -0.26), Vector3(0.0, 0.0, -13.0))
	Kit.cyl(tank, 0.095, 0.34, _tank, Vector3(0.0, 0.06, 0.0))
	for y: float in [-0.12, 0.06, 0.24]:
		Kit.cyl(tank, 0.104, 0.036, iron, Vector3(0.0, y, 0.0))
	Kit.cyl(tank, 0.035, 0.06, iron, Vector3(0.0, 0.28, 0.0))
	Kit.tube(self, [Vector3(0.36, 1.53, -0.26), Vector3(0.24, 1.57, -0.2), Vector3(0.09, 1.33, -0.13),
			Vector3(0.05, 1.23, -0.09)], [0.018, 0.018, 0.018, 0.018], iron, 8)
	Kit.tube(self, [Vector3(0.2, 1.21, -0.1), Vector3(0.13, 1.14, 0.02), Vector3(-0.05, 0.92, 0.07),
			Vector3(-0.2, 0.8, -0.05)], [0.016, 0.016, 0.016, 0.016], iron, 8)
	_tank_light = OmniLight3D.new()
	_tank_light.light_color = Kit.AMBER
	_tank_light.omni_range = 0.9
	_tank_light.position = Vector3(0.34, 1.25, -0.02)
	add_child(_tank_light)


func _pose(t: float) -> void:
	if man_present:
		var flicker: float = 1.0 - 0.45 * maxf(0.0, sin(t * 23.0) * sin(t * 7.3))
		_tank.set_shader_parameter("emissive_energy", 1.6 * flicker)
		_tank_light.light_energy = 1.1 * flicker
		# His head sinks; the breathing stops after "too".
		_head.rotation_degrees.x = 10.0 + 30.0 * Kit.ramp(t, 1.0, 5.6)
		_head.rotation_degrees.z = 5.0 * Kit.ramp(t, 3.0, 5.6)
		_chest.scale = Vector3.ONE * (1.0 + 0.04 * sin(t * 2.6) * (1.0 - Kit.ramp(t, 4.4, 4.9)))
		return
	# The recorder clicks off at the end.
	for reel: Node3D in _reels:
		reel.rotation.y = -minf(t, 5.55) * 2.4
	var lift: float = 0.075 * Kit.ramp(t, 5.3, 6.0)
	var hand: Vector4 = HAND_OFF.lerp(HAND_CUP, Kit.ramp(t, 2.0, 3.3))
	# Slows at the cup, all but stops, and goes past it.
	hand = hand.lerp(HAND_OVER, Kit.ramp(t, 3.3, 4.55) * 0.999)
	hand = hand.lerp(HAND_GUN, Kit.ramp(t, 4.35, 4.95))
	_hand.position = Vector3(hand.x, hand.y + lift, hand.z)
	_hand.rotation_degrees = Vector3(-6.0, hand.w, 0.0)
	_hand.call("set_grip", 0.12 * Kit.ramp(t, 2.6, 3.4) * (1.0 - Kit.ramp(t, 3.9, 4.4)) + Kit.ramp(t, 4.8, 5.3))
	_gun.position = GUN_AT + Vector3(0.0, lift, 0.0)
