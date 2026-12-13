extends "res://ui/cinematic/opening/page2/panel_kit.gd"
## Panel 5, "You didn't." (3 s): your own forearm, strapped down. Amber runs in from the needle and turns
## red at the elbow; the red climbs the veins; the fingers spread. The only red in the opening.

const VeinShader := preload("res://ui/cinematic/opening/page2/veins.gdshader")
const NEEDLE := Vector2(0.045, 0.0)
const ELBOW_S := 0.165
## Heartbeats: doubles, doubles, stops.
const BEATS: Array[float] = [0.15, 0.85, 1.4, 1.75, 2.0, 2.17, 2.3, 2.41]

var _arm: MeshInstance3D
var _veins: ShaderMaterial
var _liquid: MeshInstance3D
var _plunger: Node3D
var _red_light: OmniLight3D
var _seg_a: Array[Vector4] = []
var _seg_b: Array[Vector4] = []


func _length() -> float:
	return 3.0


func _build() -> void:
	var skin := comic(Color(0.50, 0.39, 0.34), Color(0.10, 0.06, 0.09))
	skin.set_shader_parameter(&"band_mid_brightness", 0.42)
	_veins = ShaderMaterial.new()
	_veins.shader = VeinShader
	_trace_veins()
	_veins.set_shader_parameter(&"seg_a", _seg_a)
	_veins.set_shader_parameter(&"seg_b", _seg_b)
	_veins.set_shader_parameter(&"seg_count", _seg_a.size())
	skin.next_pass = _veins
	_arm = hand_arm(skin)

	_table()
	_strap(-0.255, 0.057, 0.050)
	_strap(0.130, 0.033, 0.028)
	_syringe()
	key_light(Vector3(-0.35, 0.75, -0.55), Color(0.93, 0.95, 1.0), 1.5, 2.0)
	omni(Vector3(0.1, 0.3, 0.45), Color(0.45, 0.55, 0.75), 0.25, 1.2)
	_red_light = omni(Vector3(-0.2, 0.12, 0.02), RED, 0.0, 0.45)
	# the bounce is for the arm alone: on the table it drew a hard red disc
	_arm.layers = 3
	_red_light.light_cull_mask = 2


## Trunk from the needle to the elbow (amber), then up the arm and back down into the branches (red).
func _trace_veins() -> void:
	var trunk: Array[Vector2] = [NEEDLE, Vector2(0.01, -0.007), Vector2(-0.035, 0.005), Vector2(-0.08, -0.004),
		Vector2(-0.12, 0.002)]
	var s := _chain(trunk, 0.0, false, 0.0042)
	_chain([Vector2(-0.12, 0.002), Vector2(-0.17, -0.012), Vector2(-0.22, -0.004), Vector2(-0.29, -0.018),
		Vector2(-0.36, -0.008), Vector2(-0.45, -0.016)], s, true, 0.0052)
	_chain([Vector2(-0.12, 0.002), Vector2(-0.16, 0.017), Vector2(-0.23, 0.026), Vector2(-0.31, 0.018),
		Vector2(-0.40, 0.031)], s, true, 0.0038)
	_chain([Vector2(-0.17, -0.012), Vector2(-0.205, -0.033), Vector2(-0.27, -0.042)], s + 0.05, true, 0.0026)
	_chain([Vector2(-0.23, 0.026), Vector2(-0.265, 0.043), Vector2(-0.33, 0.045)], s + 0.11, true, 0.0024)
	_chain([Vector2(-0.29, -0.018), Vector2(-0.33, 0.000), Vector2(-0.39, 0.008)], s + 0.17, true, 0.0028)
	# back into the forearm and the hand
	_chain([Vector2(-0.12, 0.002), Vector2(-0.085, 0.021), Vector2(-0.03, 0.026), Vector2(0.04, 0.017),
		Vector2(0.11, 0.012), Vector2(0.17, 0.016), Vector2(0.23, 0.024)], s + 0.04, true, 0.0028)
	_chain([Vector2(-0.085, 0.021), Vector2(-0.05, 0.038), Vector2(0.0, 0.040)], s + 0.07, true, 0.0022)
	_chain([Vector2(-0.08, -0.004), Vector2(-0.04, -0.024), Vector2(0.03, -0.022), Vector2(0.10, -0.012),
		Vector2(0.17, -0.014), Vector2(0.245, -0.022)], s + 0.06, true, 0.0025)


func _chain(points: Array, start: float, is_red: bool, width: float) -> float:
	var s := start
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var next := s + a.distance_to(b)
		_seg_a.append(Vector4(a.x, a.y, s, 1.0 if is_red else 0.0))
		_seg_b.append(Vector4(b.x, b.y, next, width * lerpf(1.0, 0.75, float(i) / points.size())))
		s = next
	return s


func _table() -> void:
	var steel := comic(Color(0.16, 0.19, 0.22), Color(0.03, 0.035, 0.06))
	steel.set_shader_parameter(&"specular_strength", 0.0)
	box(Vector3(1.5, 0.05, 0.42), Vector3(-0.05, -0.078, 0.0), steel)
	box(Vector3(1.5, 0.03, 0.02), Vector3(-0.05, -0.052, -0.20), steel)
	box(Vector3(1.5, 0.03, 0.02), Vector3(-0.05, -0.052, 0.20), steel)
	for i in 9:
		ball(0.006, Vector3(-0.62 + i * 0.15, -0.035, -0.20), steel)
		ball(0.006, Vector3(-0.62 + i * 0.15, -0.035, 0.20), steel)


func _strap(x: float, radius_z: float, radius_y: float) -> void:
	var leather := comic(Color(0.11, 0.07, 0.05), Color(0.03, 0.02, 0.03))
	var metal := comic(Color(0.42, 0.40, 0.36))
	metal.set_shader_parameter(&"specular_strength", 1.0)
	leather.set_shader_parameter(&"specular_strength", 0.0)
	var band := cylinder(1.0, 0.042, Vector3(x, 0.0, 0.0), leather, null, false)
	band.rotation_degrees.z = 90.0
	band.scale = Vector3(radius_y + 0.003, 1.0, radius_z + 0.003)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.042, 0.008, 0.20 - radius_z), Vector3(x, -0.049, side * (radius_z + 0.20) * 0.5), leather)
		box(Vector3(0.042, 0.053, 0.007), Vector3(x, -0.024, side * (radius_z + 0.002)), leather)
	var buckle := Vector3(x, radius_y * 0.78 + 0.012, radius_z * 0.66)
	for side: float in [-0.02, 0.02]:
		box(Vector3(0.006, 0.008, 0.032), buckle + Vector3(side, 0.0, 0.0), metal)
		box(Vector3(0.046, 0.008, 0.006), buckle + Vector3(0.0, 0.0, side * 0.75), metal)


func _syringe() -> void:
	var metal := comic(Color(0.55, 0.57, 0.6))
	metal.set_shader_parameter(&"specular_strength", 1.2)
	var root := Node3D.new()
	root.position = Vector3(NEEDLE.x, 0.033, NEEDLE.y)
	# local +Y runs from the needle's tip to the plunger, leaning towards the hand
	root.basis = Basis(Quaternion(Vector3.UP, Vector3(0.82, 0.5, -0.28).normalized()))
	add_child(root)
	cylinder(0.0014, 0.05, Vector3(0, 0.025, 0), metal, root)
	cylinder(0.006, 0.012, Vector3(0, 0.054, 0), metal, root)
	for y: float in [0.062, 0.140]:
		cylinder(0.0145, 0.005, Vector3(0, y, 0), metal, root)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.0025, 0.08, 0.004), Vector3(side * 0.0135, 0.101, 0), metal, root)
	_liquid = cylinder(0.0115, 0.074, Vector3.ZERO, glow(AMBER, 1.0), root)
	_plunger = Node3D.new()
	root.add_child(_plunger)
	cylinder(0.0035, 0.07, Vector3(0, 0.035, 0), metal, _plunger)
	cylinder(0.0115, 0.006, Vector3.ZERO, comic(Color(0.05, 0.05, 0.06)), _plunger)
	cylinder(0.017, 0.006, Vector3(0, 0.07, 0), metal, _plunger)


func _pose(_time: float) -> void:
	var beat := 0.0
	for at: float in BEATS:
		if t >= at:
			beat = maxf(beat, exp(-(t - at) * 14.0))
	var amber_in := clampf((t - 0.15) / 0.85, 0.0, 1.0)
	var red_climb := clampf((t - 1.05) / 1.35, 0.0, 1.0)
	_veins.set_shader_parameter(&"front", ELBOW_S * amber_in + 0.45 * red_climb)
	_veins.set_shader_parameter(&"beat", beat)
	_red_light.light_energy = red_climb * (0.3 + beat * 0.7)

	var left := 1.0 - ramp(0.05, 1.0)
	_liquid.scale = Vector3(1.0, maxf(left, 0.04), 1.0)
	_liquid.position.y = 0.064 + 0.037 * maxf(left, 0.04)
	_plunger.position.y = 0.068 + 0.070 * left

	var spread := ramp(1.75, 2.45)
	var shake := sin(t * 61.0) * 0.04 * ramp(2.0, 2.4) * (1.0 - ramp(2.75, 3.0))
	pose_hand(_arm, spread + shake, 0.28 * (1.0 - ramp(1.5, 2.0)))

	# a slow push up the arm, towards the elbow, as the red climbs
	var push := ramp(0.0, 3.0)
	var eye := Vector3(-0.30, 0.50, 0.40).lerp(Vector3(-0.33, 0.43, 0.33), push)
	var at := Vector3(0.0, -0.02, 0.0).lerp(Vector3(-0.045, -0.02, 0.0), push)
	aim(eye + breathe(0.004) + Vector3(0, beat * 0.004, 0), at, deg_to_rad(-4.0))
	shot.fov = 40.0 - beat * 1.2
