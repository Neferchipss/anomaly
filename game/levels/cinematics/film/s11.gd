extends "res://levels/cinematics/film/s02_film_shot.gd"
## s11 (9.5 s, one take): under the storm, fast and low along the black cable, the light running through it
## ahead of the camera, past dead cars and a Jackal lifting its head, over the dunes, to a dead stop on the
## glowing heart.

const LENGTH_S := 9.5
## The camera is at rest from here to the end.
const ARRIVE_S := 8.6
const RUN_M := 470.0
const WRECK_AT := Vector3(0.0, -6.0, -720.0)
const WRECK_H := 215.0
const CABLE_SCALE := 1.7
const JACKAL := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const JACKAL_Z := -150.0
const SUN := Vector3(-0.8, 0.28, -0.25)

const Desert := preload("res://levels/cinematics/film/film_desert.gd")

const CABLE_CODE := "
shader_type spatial;
render_mode ambient_light_disabled;
uniform float head_m = 0.0;
uniform float length_m = 800.0;
void fragment() {
	float along = length_m - UV.x;
	float groove = smoothstep(0.30, 0.38, abs(fract(along / 0.5) - 0.5));
	ALBEDO = vec3(0.022, 0.017, 0.022) * mix(1.4, 0.2, groove);
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	// Three short charges running ahead; black rubber between them and behind, with a dull rim of dawn.
	float glow = 0.0;
	for (int i = 0; i < 3; i++) {
		float d = head_m - float(i) * 18.0 - along;
		glow = max(glow, (d < 0.0 ? exp(d * 2.0) : exp(-d * 0.3)) * (1.0 - float(i) * 0.2));
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(1.0, 0.36, 0.01) * glow * (0.75 + 0.25 * groove) * 2.6 + vec3(0.07, 0.03, 0.035) * rim;
}
"

var _cable: ShaderMaterial
var _cable_m: float = 0.0
var _wreck: Node3D
var _heart: Vector3
var _halo: StandardMaterial3D
var _halo_node: MeshInstance3D
var _lamp: OmniLight3D
var _jackal: Node3D
var _streaks: Node3D
var _jackal_clock: float = 0.0
## When the lens is close enough for the Jackal to look up.
var _lift_at_s: float = 0.0


func _build() -> void:
	build_stage(Color("3c3142"), Vector2(30.0, 300.0))
	_sky.set_shader_parameter(&"top", Color("0b0a12"))
	_sky.set_shader_parameter(&"mid", Color("2c2438"))
	_sky.set_shader_parameter(&"horizon", Color("8a4a45"))
	_sky.set_shader_parameter(&"cloud", Color("17121f"))
	_sky.set_shader_parameter(&"cloud_amount", 0.62)
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_light_color = Color("3c2c38")
	_environment.fog_depth_begin = 60.0
	_environment.fog_depth_end = 520.0
	_environment.fog_sky_affect = 0.0
	add_sun(SUN, Color("f0a882"), 2.6, 140.0)
	add_ground(Rect2(-240.0, -660.0, 480.0, 700.0), 3.0, _height,
			Desert.draw_sand(comic(Color("865b48"), Color("1c1628")), 0.4))
	add_ridge(-665.0, -8.0, 30.0, Color("2a1d2b"), 0.7, 900.0)
	add_haze(Vector3(0.0, 14.0, -600.0), Vector2(1200.0, 56.0), Color("8a4a45"), 0.7)
	_wreck = add_wreck(WRECK_AT, WRECK_H, Color("1c111b"), Color("0e0910"), Color("a2503f"))
	_heart = WRECK_AT + Vector3(5.2, 63.8, 2.2) * (WRECK_H / 100.0)
	_build_heart()
	_build_cable()
	_build_yard()
	_jackal = JACKAL.new()
	add_child(_jackal)
	var x: float = _path_x(JACKAL_Z) - 3.6
	_jackal.position = Vector3(x, _height(x, JACKAL_Z), JACKAL_Z)
	# Side on to the run, facing the cable.
	_jackal.rotation.y = -2.2
	_jackal.scale = Vector3.ONE * 2.1
	# The cable's light on the Jackal, so it reads against the sand.
	var rim := OmniLight3D.new()
	rim.light_color = Color("ff9a30")
	rim.light_energy = 1.4
	rim.omni_range = 9.0
	add_child(rim)
	rim.position = _jackal.position + Vector3(1.8, 2.2, 2.0)
	while flown_m(_lift_at_s) < -JACKAL_Z - 42.0 and _lift_at_s < ARRIVE_S:
		_lift_at_s += 0.05
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffb21f")
	_lamp.omni_range = 12.0
	_lamp.light_energy = 2.0
	add_child(_lamp)
	_build_streaks()


func _path_x(z: float) -> float:
	return 7.0 * sin(z * 0.018) + 3.0 * sin(z * 0.043)


func _height(x: float, z: float) -> float:
	var swell: float = 2.6 * sin(z * 0.047) + 1.3 * sin(z * 0.11 + 1.7)
	var side: float = smoothstep(9.0, 45.0, absf(x - _path_x(z)))
	# Wind ripples beside the cable, so the light breaks the sand into bands.
	swell += smoothstep(2.0, 6.0, absf(x - _path_x(z))) * 0.55 * sin(z * 0.42 + x * 0.23 + 2.0 * sin(x * 0.11))
	return swell + side * (4.0 + 4.5 * sin(x * 0.06 + z * 0.031) + 3.0 * sin(z * 0.083 - x * 0.022))


func _build_cable() -> void:
	var points := PackedVector3Array()
	var z: float = 20.0
	while z > -640.0:
		# `build_mesh` sinks a line into its floor; raised here to lie on the sand.
		points.append(Vector3(_path_x(z), _height(_path_x(z), z) + 0.45, z) / CABLE_SCALE)
		z -= 3.0
	# Metres in the mesh's own space, which is what UV.x counts.
	for i: int in points.size() - 1:
		_cable_m += points[i].distance_to(points[i + 1])
	var mesh: ArrayMesh = PumpCable.build_mesh(points, 0.0, false, false)
	_cable = shader_material(CABLE_CODE, {&"length_m": _cable_m})
	var node := add_mesh(mesh, _cable)
	node.scale = Vector3.ONE * CABLE_SCALE


func _build_yard() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2199
	var cars: Array = ["res://art/props/sam3d/wreck_truck.tscn", "res://art/props/sam3d/wreck_bus.tscn",
			"res://art/props/sam3d/wreck_truck.tscn", "res://art/props/sam3d/rubble_pile.tscn"]
	var feet := PackedVector3Array()
	for i: int in 22:
		var at_z: float = 6.0 - i * 24.0
		var at_x: float = _path_x(at_z) - 15.0
		feet.append(Vector3(at_x, _height(at_x, at_z), at_z))
	Desert.telegraph(self, feet, 9.0, comic(Color("1e141b"), Color("120c14")), 11)
	var z: float = -22.0
	var side: float = 1.0
	while z > -520.0:
		var x: float = _path_x(z) + side * rng.randf_range(4.6, 8.0)
		# Room round the Jackal.
		if absf(z - JACKAL_Z) > 16.0:
			add_prop(cars[rng.randi() % cars.size()], Vector3(x, _height(x, z) - 0.35, z), rng.randf_range(0.0, TAU),
					rng.randf_range(1.2, 1.7), rng.randf_range(-0.2, 0.2))
		var far_x: float = _path_x(z) - side * rng.randf_range(18.0, 60.0)
		var far_name: String = ["rubble_pile", "dead_tree", "wreck_truck"][rng.randi() % 3]
		add_prop("res://art/props/sam3d/%s.tscn" % far_name, Vector3(far_x, _height(far_x, z - 7.0) - 0.3, z - 7.0),
				rng.randf_range(0.0, TAU), rng.randf_range(1.6, 3.0))
		z -= rng.randf_range(17.0, 26.0)
		side = -side


func _build_heart() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_halo = flat(Color(1.0, 0.55, 0.1))
	_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.billboard_keep_scale = true
	_halo.albedo_texture = texture
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 70.0
	_halo_node = add_mesh(quad, _halo, _heart + Vector3(0.0, 0.0, 14.0))


## Grit torn past the lens by the storm.
func _build_streaks() -> void:
	_streaks = Node3D.new()
	add_child(_streaks)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var box := BoxMesh.new()
	box.size = Vector3(2.2, 0.01, 0.01)
	# See-through, so the ink pass does not outline them into black scratches.
	var material := flat(Color(0.85, 0.66, 0.62, 0.22))
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i: int in 90:
		var node := MeshInstance3D.new()
		node.mesh = box
		node.material_override = material
		node.position = Vector3(rng.randf_range(-30.0, 30.0), rng.randf_range(0.0, 14.0), rng.randf_range(-70.0, -4.0))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_streaks.add_child(node)


## Metres flown at `time`: quick off the mark, at rest from `ARRIVE_S`.
func flown_m(time: float) -> float:
	var u: float = clampf(time / ARRIVE_S, 0.0, 1.0)
	return RUN_M * (u + u * u - u * u * u)


func _pose() -> void:
	var z: float = -flown_m(t)
	var x: float = _path_x(z) + 1.5
	var rise: float = smoothstep(5.8, ARRIVE_S, t)
	var ground: float = maxf(_height(x, z), _height(x, z - 8.0))
	camera.position = Vector3(lerpf(x, 3.0, rise), ground + lerpf(2.7, 9.0, rise), z)
	var ahead: float = z - 34.0
	var run := Vector3(_path_x(ahead), _height(_path_x(ahead), ahead) + 1.6, ahead)
	camera.look_at(run.lerp(_heart + Vector3(0.0, -38.0, 0.0), smoothstep(4.6, ARRIVE_S, t)))
	camera.fov = lerpf(62.0, 46.0, smoothstep(5.5, ARRIVE_S, t))

	# The charge stays well ahead of the lens and reaches the heart as the camera stops. `charge` is metres of
	# the mesh, which is drawn `CABLE_SCALE` times larger.
	var world_m: float = flown_m(t) + 16.0 + 32.0 * clampf(t, 0.0, 1.0)
	var charge: float = lerpf(world_m / CABLE_SCALE, _cable_m, smoothstep(5.0, ARRIVE_S, t))
	_cable.set_shader_parameter(&"head_m", charge)
	var along_z: float = 20.0 - minf(charge * CABLE_SCALE, 560.0)
	_lamp.position = Vector3(_path_x(along_z), _height(_path_x(along_z), along_z) + 2.0, along_z)

	var beat: float = exp(-fposmod(t - ARRIVE_S, 0.95) * 6.0)
	var arrived: float = smoothstep(7.4, ARRIVE_S, t)
	_wreck.call(&"_show_glow", 0.5 + 0.5 * beat)
	_halo.albedo_color = Color(1.0, 0.55, 0.1, 0.45 + 0.4 * beat * arrived)
	_halo_node.scale = Vector3.ONE * (1.0 + 0.25 * beat * arrived)

	# Lightning, twice.
	var flash: float = 0.0
	for at: float in [1.35, 4.2]:
		var d: float = t - at
		if d >= 0.0 and d < 0.4:
			flash = maxf(flash, exp(-d * 9.0) * (0.35 if d > 0.08 and d < 0.14 else 1.0))
	_sky.set_shader_parameter(&"flash", flash * 0.7)
	_sky.set_shader_parameter(&"drift", t * 0.12)
	_environment.ambient_light_color = Color(0.3, 0.24, 0.34)
	_environment.ambient_light_energy = 0.5 + 1.5 * flash

	_streaks.position = Vector3(camera.position.x, ground, z)
	for i: int in _streaks.get_child_count():
		(_streaks.get_child(i) as Node3D).position.x = fposmod(float(i) * 7.31 + t * 26.0, 60.0) - 30.0
	_pose_jackal()


## Head down at the cable until the charge passes, then it lifts.
func _pose_jackal() -> void:
	var delta: float = clampf(t - _jackal_clock, 0.0, 0.05)
	_jackal_clock = t
	_jackal.call(&"update_pose", delta, 0.0)
	var skeleton: Skeleton3D = _jackal.call(&"get_skeleton")
	if skeleton == null:
		return
	var lift: float = smoothstep(_lift_at_s, _lift_at_s + 0.55, t)
	for bone_name: StringName in [&"neck", &"head"]:
		var bone: int = skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var parent: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
		var turn := Basis(Vector3.RIGHT, lerpf(0.75, -0.3, lift))
		var rest := Basis(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
		skeleton.set_bone_pose_rotation(bone, (parent.inverse() * turn * parent * rest).get_rotation_quaternion())
