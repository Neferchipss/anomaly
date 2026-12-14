extends SceneTree
## Builds the four shot scenes of the opening film "the machine stands up" (#2196) into
## game/art/cinematic/film_machine/. Run from the game folder:
##   godot --headless --path . --script <abs path of this file>
## Every shot: Camera3D + AnimationPlayer with an animation called `shot`.

const OUT := "res://art/cinematic/film_machine/"
const SHOT_SCRIPT := "res://art/cinematic/film_machine/film_shot.gd"
const WRECK_SCENE := "res://levels/props/wreck_backdrop.tscn"
const SHADER := "res://art/props/wreck_backdrop/wreck_backdrop.gdshader"
const HZ := 30.0
const FOV := 50.0

var shot_root: Node3D
var player: AnimationPlayer
var anim: Animation
var cam: Camera3D
var dust_tex: Texture2D
var ring_tex: Texture2D


func _initialize() -> void:
	dust_tex = _radial([0.0, 0.5, 1.0], [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
	ring_tex = _radial([0.0, 0.62, 0.8, 0.93, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	_shot("shot_1_eye", 3.0, _s1)
	_shot("shot_2_rise", 4.0, _s2)
	_shot("shot_3_foot", 3.0, _s3)
	_shot("shot_4_fall", 3.0, _s4)
	quit()


# ---------------------------------------------------------------- scene plumbing
func _shot(file: String, length: float, build: Callable) -> void:
	shot_root = Node3D.new()
	shot_root.name = "Shot"
	shot_root.set_script(load(SHOT_SCRIPT))
	player = AnimationPlayer.new()
	_add(shot_root, player, "AnimationPlayer")
	anim = Animation.new()
	anim.length = length
	cam = Camera3D.new()
	cam.fov = FOV
	cam.far = 4000.0
	cam.current = true
	_add(shot_root, cam, "Camera3D")
	build.call()
	var lib := AnimationLibrary.new()
	lib.add_animation("shot", anim)
	player.add_animation_library("", lib)
	var packed := PackedScene.new()
	packed.pack(shot_root)
	ResourceSaver.save(packed, OUT + file + ".tscn")
	shot_root.free()


func _add(parent: Node, node: Node, node_name: String = "") -> Node:
	if node_name != "":
		node.name = node_name
	parent.add_child(node)
	node.owner = shot_root
	return node


func _radial(offsets: Array, colours: Array) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colours)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


func _flat(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	return m


func _hull(lit: Color = Color("472221"), shade: Color = Color("1a1113")) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("lit_color", lit)
	m.set_shader_parameter("shadow_color", shade)
	m.set_shader_parameter("edge_color", Color("d96743"))
	m.set_shader_parameter("edge_strength", 0.35)
	return m


func _mesh(parent: Node, mesh: Mesh, mat: Material, pos: Vector3, node_name: String, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, mi, node_name)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r_top: float, r_bot: float, h: float, seg: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _world(sky_path: String, light_dir: Vector3, light_energy: float, fog: Color, fog_density: float, sun: Color = Color("ffd9a8")) -> void:
	var sky := Sky.new()
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = load(sky_path)
	sky.sky_material = pm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.26, 0.28)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = fog
	env.fog_density = fog_density
	env.fog_sky_affect = 0.35
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	_add(shot_root, we, "WorldEnvironment")
	var sunl := DirectionalLight3D.new()
	sunl.light_color = sun
	sunl.light_energy = light_energy
	sunl.shadow_enabled = true
	sunl.directional_shadow_max_distance = 600.0
	sunl.shadow_blur = 0.4
	_add(shot_root, sunl, "Sun")
	sunl.look_at_from_position(Vector3.ZERO, light_dir, Vector3.UP)


func _ground(size: float, colour: Color, y: float = 0.0) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(size, size)
	_mesh(shot_root, q, _flat(colour), Vector3(0, y, 0), "Ground", false)


func _machine(pos: Vector3, heart_on: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	_add(shot_root, pivot, "Machine")
	var wreck: Node3D = load(WRECK_SCENE).instantiate()
	wreck.set("scale_factor", 1.0)
	wreck.set("view_distance_m", 148.2)
	pivot.add_child(wreck)
	wreck.owner = shot_root
	wreck.name = "Wreck"
	shot_root.set("heart", 1.0 if heart_on else 0.0)
	return pivot


func _dust(parent: Node, node_name: String, pos: Vector3, extents: Vector3, amount: int, life: float, dir: Vector3, speed: float, spread: float, size: Vector2, colour: Color, emitting: bool, grav: Vector3 = Vector3(0, 0.6, 0), one_shot: bool = false) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = one_shot
	p.explosiveness = 0.85 if one_shot else 0.0
	p.preprocess = 0.0 if one_shot else life
	p.emitting = emitting
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-1500, -200, -1500), Vector3(3000, 800, 3000))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = extents
	m.direction = dir
	m.spread = spread
	m.initial_velocity_min = speed * 0.4
	m.initial_velocity_max = speed
	m.gravity = grav
	m.damping_min = 1.0
	m.damping_max = 3.0
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = size.x / size.y
	m.scale_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	m.scale_curve = sct
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	g.colors = PackedColorArray([Color(colour, 0.0), Color(colour.darkened(0.45), 0.62), Color(colour.darkened(0.45), 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size.y
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.particles_anim_h_frames = 1
	qm.particles_anim_v_frames = 1
	qm.vertex_color_use_as_albedo = true
	qm.albedo_texture = dust_tex
	q.material = qm
	p.draw_pass_1 = q
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, p, node_name)
	return p


func _debris(parent: Node, node_name: String, pos: Vector3, extents: Vector3, amount: int, speed: float, colour: Color, emitting: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 3.0
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = emitting
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-1500, -200, -1500), Vector3(3000, 800, 3000))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = extents
	m.direction = Vector3(0, 1, 0.3)
	m.spread = 60.0
	m.initial_velocity_min = speed * 0.3
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, -22, 0)
	m.angular_velocity_min = -300.0
	m.angular_velocity_max = 300.0
	m.scale_min = 0.5
	m.scale_max = 2.4
	p.process_material = m
	var b := _box(Vector3(1.0, 0.5, 0.8))
	b.material = _flat(colour)
	p.draw_pass_1 = b
	p.position = pos
	_add(parent, p, node_name)
	return p


# ---------------------------------------------------------------- animation helpers
func _track(path: String, times: Array, values: Array, interp: int = Animation.INTERPOLATION_LINEAR, update: int = Animation.UPDATE_CONTINUOUS) -> void:
	var i := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(i, NodePath(path))
	anim.track_set_interpolation_type(i, interp)
	anim.value_track_set_update_mode(i, update)
	for k in times.size():
		anim.track_insert_key(i, times[k], values[k])


func _switch(path: String, times: Array, values: Array) -> void:
	_track(path, times, values, Animation.INTERPOLATION_NEAREST, Animation.UPDATE_DISCRETE)


func _shake(t: float, phase: float) -> Vector3:
	return Vector3(sin(t * 37.1 + phase) + 0.6 * sin(t * 71.3 + phase * 2.0), sin(t * 43.7 + phase * 3.0) + 0.6 * sin(t * 67.9 + phase), 0.5 * sin(t * 29.3 + phase * 5.0))


## Keys the camera every 1/HZ s. `pos_fn(t)` and `look_fn(t)` give the clean move, `amp_fn(t)` the shake.
func _camera(pos_fn: Callable, look_fn: Callable, amp_fn: Callable) -> void:
	var times: Array = []
	var poss: Array = []
	var rots: Array = []
	var steps := int(anim.length * HZ)
	for s in steps + 1:
		var t: float = minf(s / HZ, anim.length)
		var amp: float = amp_fn.call(t)
		var sh := _shake(t, 1.7) * amp
		var p: Vector3 = pos_fn.call(t) + Vector3(sh.x, sh.y, 0.0)
		var look: Vector3 = look_fn.call(t) + Vector3(sh.y, sh.x, 0.0) * 0.6
		var b := Transform3D(Basis.IDENTITY, p).looking_at(look, Vector3.UP).basis
		b = b * Basis(Vector3(0, 0, 1), sh.z * 0.01)
		times.append(t)
		poss.append(p)
		rots.append(b.get_euler())
	_track("Camera3D:position", times, poss)
	_track("Camera3D:rotation", times, rots)


func _smooth(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


func _sampled(path: String, fn: Callable, step: float = 1.0 / 15.0) -> void:
	var times: Array = []
	var vals: Array = []
	var t := 0.0
	while t < anim.length + 0.0001:
		times.append(minf(t, anim.length))
		vals.append(fn.call(minf(t, anim.length)))
		t += step
	_track(path, times, vals)


# ---------------------------------------------------------------- shot 1: the eye opens (3 s)
func _s1() -> void:
	_world("res://levels/sky/sky_boss.webp", Vector3(-0.5, -0.35, -0.75), 1.6, Color("6b4a45"), 0.0016)
	_ground(3000.0, Color("7a5a45"))
	var mach := _machine(Vector3(0, 0, 0), false)
	# Heart: black, one stutter, then a flood of amber.
	_track(".:heart", [0.0, 0.7, 0.85, 1.05, 1.3, 1.9, 3.0], [0.0, 0.0, 0.45, 0.05, 0.35, 1.0, 1.0])
	# Sand slides off the shoulders and the chest.
	_dust(mach, "SandPour", Vector3(4, 62, 22), Vector3(26, 2, 6), 90, 3.0, Vector3(0, -1, 0.1), 5.0, 12.0, Vector2(2.0, 6.0), Color("b08a63"), false, Vector3(0, -9, 0))
	_dust(mach, "SandPourB", Vector3(-14, 44, 24), Vector3(18, 2, 5), 70, 3.0, Vector3(0, -1, 0.1), 4.0, 12.0, Vector2(2.0, 5.0), Color("b08a63"), false, Vector3(0, -9, 0))
	_switch("Machine/SandPour:emitting", [0.0, 0.5], [false, true])
	_switch("Machine/SandPourB:emitting", [0.0, 0.8], [false, true])
	_dust(shot_root, "Haze", Vector3(0, 6, 40), Vector3(220, 4, 40), 22, 4.0, Vector3(1, 0.1, 0), 7.0, 25.0, Vector2(26.0, 60.0), Color("a58260"), true, Vector3(0, 0.2, 0))
	_debris(shot_root, "Pebbles", Vector3(4, 58, 24), Vector3(24, 2, 4), 40, 6.0, Color("2b1617"), false)
	_switch("Pebbles:emitting", [0.0, 1.0], [false, true])
	_camera(func(t: float) -> Vector3: return Vector3(-8.0 + 6.0 * t / 3.0, 30.0 - 3.0 * t / 3.0, 135.0 - 30.0 * t / 3.0),
			func(t: float) -> Vector3: return Vector3(4.0, 62.0 - 2.0 * t, 0.0),
			func(t: float) -> float: return 0.06 + 0.9 * _smooth(1.2, 1.9, t) * (1.0 - _smooth(2.4, 3.0, t) * 0.7))


# ---------------------------------------------------------------- shot 2: it rises (4 s)
func _s2() -> void:
	_world("res://levels/sky/sky_boss.webp", Vector3(0.45, -0.5, -0.6), 1.7, Color("5d433f"), 0.0022)
	_ground(3000.0, Color("7a5a45"))
	var mach := _machine(Vector3(0, -34, 0), true)
	var rise := func(t: float) -> float: return -34.0 + 34.0 * _smooth(0.2, 3.6, t) + 3.0 * _smooth(3.4, 4.0, t)
	_sampled("Machine:position", func(t: float) -> Vector3: return Vector3(0, rise.call(t), 0))
	_sampled("Machine:rotation", func(t: float) -> Vector3: return Vector3(deg_to_rad(-5.0) * (1.0 - _smooth(0.5, 3.0, t)), 0.0, deg_to_rad(2.0) * sin(t * 2.0) * (1.0 - _smooth(2.0, 4.0, t))))
	# Cables: from the sand at the sides to the body; each tightens as the body climbs, two of them snap.
	var anchors := [Vector3(-70, 0, 30), Vector3(60, 0, 40), Vector3(-30, 0, 70), Vector3(35, 0, 80), Vector3(-95, 0, -10), Vector3(90, 0, 10)]
	var ends := [Vector3(-14, 40, 8), Vector3(16, 44, 10), Vector3(-6, 30, 20), Vector3(8, 34, 22), Vector3(-30, 50, 0), Vector3(30, 56, 0)]
	for i in anchors.size():
		var pivot := Node3D.new()
		pivot.position = anchors[i]
		_add(shot_root, pivot, "Cable%d" % i)
		var cm := _mesh(pivot, _cyl(0.5, 0.5, 1.0, 6), _flat(Color("0b080a")), Vector3(0, 0, -0.5), "Rod")
		cm.rotation_degrees = Vector3(90, 0, 0)
		var snap_at: float = 2.1 + 0.5 * i if i < 2 else 99.0
		var rots: Array = []
		var scales: Array = []
		var times: Array = []
		for s in int(anim.length * 20) + 1:
			var t: float = s / 20.0
			var tip: Vector3 = ends[i] + Vector3(0, rise.call(t) + 34.0, 0)
			var length: float = (tip - anchors[i]).length()
			var tf := Transform3D(Basis.IDENTITY, anchors[i]).looking_at(tip, Vector3.UP)
			var len_scale: float = length
			if t > snap_at:
				len_scale = length * lerpf(1.0, 0.35, pow(clampf((t - snap_at) / 0.25, 0.0, 1.0), 0.5))
			times.append(t)
			rots.append(tf.basis.get_euler())
			scales.append(Vector3(1, 1, len_scale))
		_track("Cable%d:rotation" % i, times, rots)
		_track("Cable%d:scale" % i, times, scales)
		if snap_at < 90.0:
			_switch("Cable%d:visible" % i, [0.0, snap_at + 0.3], [true, false])
	# Sand: dust where the body leaves the ground and sand sliding off it.
	_dust(shot_root, "GroundDust", Vector3(0, 2, 20), Vector3(90, 1, 40), 70, 3.0, Vector3(0, 1, 0), 8.0, 50.0, Vector2(14.0, 34.0), Color("a98862"), true, Vector3(0, 1.0, 0))
	_dust(mach, "SandSheet", Vector3(0, 40, 24), Vector3(40, 1, 6), 140, 3.0, Vector3(0, -1, 0.2), 4.0, 14.0, Vector2(2.0, 7.0), Color("b08a63"), true, Vector3(0, -8, 0))
	_debris(shot_root, "Rubble", Vector3(0, 1, 30), Vector3(80, 1, 30), 90, 22.0, Color("3a2a25"), false)
	_switch("Rubble:emitting", [0.0, 0.3], [false, true])
	# Light: bright sun, then the body takes it away.
	_sampled("Sun:light_energy", func(t: float) -> float: return 1.7 - 1.55 * _smooth(1.8, 3.4, t))
	_camera(func(t: float) -> Vector3: return Vector3(-4.0 + 5.0 * t / 4.0, 1.8, 125.0 - 6.0 * t / 4.0),
			func(t: float) -> Vector3: return Vector3(0.0, 46.0 + 22.0 * _smooth(0.0, 4.0, t), 0.0),
			func(t: float) -> float: return 0.12 + 0.7 * sin(PI * _smooth(0.4, 3.8, t)))


# ---------------------------------------------------------------- shot 3: the foot (3 s)
func _town() -> void:
	var cols := [Color("c9a27a"), Color("b8855c"), Color("8e6a52"), Color("6f8a86"), Color("a5523b"), Color("d6b98e")]
	var idx := 0
	var town := Node3D.new()
	_add(shot_root, town, "Town")
	for side in [-1, 1]:
		var z := 80.0
		var n := 0
		while z > -90.0:
			var w := 12.0 + float((n * 7) % 5)
			var h := 9.0 + float((n * 11 + (3 if side > 0 else 0)) % 9) * 1.4
			var d := 14.0
			var b := _mesh(town, _box(Vector3(d, h, w)), _flat(cols[idx % cols.size()]), Vector3(side * (9.0 + d * 0.5), h * 0.5, z - w * 0.5), "House%d_%d" % [side + 1, n])
			_mesh(b, _box(Vector3(d + 1.0, 0.8, w + 1.0)), _flat(Color("3a2a25")), Vector3(0, h * 0.5 + 0.4, 0), "Roof")
			if n % 2 == 0:
				_mesh(b, _cyl(2.0, 2.0, 3.0, 10), _flat(Color("58463d")), Vector3(0, h * 0.5 + 2.3, 0), "Tank")
			else:
				# A shanty container from the Level 2 kit on the roof.
				var cont := Node3D.new()
				cont.set_script(load("res://art/weapons/glb_loader.gd"))
				cont.set("glb_path", "res://art/env/level2/cp_container_%s.glb" % ["rust", "ochre", "teal"][n % 3])
				cont.position = Vector3(0, h * 0.5 + 0.8, 0)
				cont.rotation_degrees = Vector3(0, 90.0 if side > 0 else -90.0, 0)
				_add(b, cont, "Container")
			idx += 1
			n += 1
			z -= w + 1.5
	for k in 6:
		_mesh(town, _cyl(0.25, 0.3, 9.0, 6), _flat(Color("2b1617")), Vector3(-7.0 if k % 2 == 0 else 7.0, 4.5, 60.0 - k * 30.0), "Pole%d" % k)


func _leg() -> Node3D:
	var leg := Node3D.new()
	_add(shot_root, leg, "Leg")
	var hull := _hull()
	var ink := _hull(Color("1a1113"), Color("1a1113"))
	_mesh(leg, _box(Vector3(46, 12, 78)), hull, Vector3(0, 6, -4), "Foot")
	_mesh(leg, _box(Vector3(50, 3, 82)), ink, Vector3(0, 1.5, -4), "Sole")
	_mesh(leg, _box(Vector3(30, 8, 20)), hull, Vector3(0, 8, 36), "Toe")
	for x in [-14.0, 14.0]:
		_mesh(leg, _cyl(1.6, 1.6, 40.0, 8), ink, Vector3(x, 30, 12), "Piston%d" % int(x))
	_mesh(leg, _cyl(14, 17, 14.0), ink, Vector3(0, 19, 0), "Ankle")
	_mesh(leg, _cyl(11, 14, 66.0), hull, Vector3(0, 59, 0), "Shin")
	for y in [40.0, 62.0, 84.0]:
		_mesh(leg, _cyl(14.5, 14.5, 2.5), ink, Vector3(0, y, 0), "Band%d" % int(y))
	_mesh(leg, _cyl(15, 15, 6.0), ink, Vector3(0, 94, 0), "Knee")
	_mesh(leg, _cyl(15, 12, 120.0), hull, Vector3(0, 157, 0), "Thigh")
	return leg


func _s3() -> void:
	_world("res://levels/sky/sky_l3.webp", Vector3(-0.45, -0.7, -0.35), 1.8, Color("8a6a52"), 0.0035)
	_ground(1200.0, Color("8a6a4e"))
	_town()
	var leg := _leg()
	leg.position = Vector3(0, 90, -30)
	# Hangs up high, then falls hard and lands at 1.8 s.
	_track("Leg:position", [0.0, 1.2, 1.55, 1.8, 3.0], [Vector3(0, 90, -30), Vector3(0, 66, -30), Vector3(0, 20, -30), Vector3(0, 0, -30), Vector3(0, 0, -30)])
	_sampled("Sun:light_energy", func(t: float) -> float: return 1.8 - 1.65 * _smooth(0.2, 1.4, t))
	# The roofs under the foot go down when it lands.
	var town := shot_root.get_node("Town")
	for h in town.get_children():
		if not h.name.begins_with("House"):
			continue
		var gp: Vector3 = h.position
		if absf(gp.x) < 40.0 and absf(gp.z + 30.0) < 70.0:
			var d: float = clampf(1.0 - absf(gp.z + 30.0) / 80.0, 0.2, 1.0)
			_track("Town/%s:scale" % h.name, [0.0, 1.78, 1.95, 3.0], [Vector3.ONE, Vector3.ONE, Vector3(1, 0.2, 1), Vector3(1, 0.12, 1)])
			var jx: float = (fposmod(gp.z * 7.0, 11.0) - 5.0) * d
			var jz: float = (fposmod(gp.x * 3.0, 13.0) - 6.0) * d
			_track("Town/%s:rotation_degrees" % h.name, [0.0, 1.78, 2.2, 3.0], [Vector3.ZERO, Vector3.ZERO, Vector3(jx * 0.6, 0, jz * 0.8), Vector3(jx, 0, jz)])
	# Impact at 1.8 s: shock ring, dust wave, debris.
	var qmesh := QuadMesh.new()
	qmesh.size = Vector2(2, 2)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_texture = ring_tex
	rm.albedo_color = Color(0.78, 0.62, 0.45, 0.0)
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := _mesh(shot_root, qmesh, rm, Vector3(0, 1.0, -30), "Shock", false)
	ring.rotation_degrees = Vector3(-90, 0, 0)
	_track("Shock:scale", [0.0, 1.79, 3.0], [Vector3(0.01, 0.01, 0.01), Vector3(2, 2, 1), Vector3(130, 130, 1)])
	_track("Shock:material_override:albedo_color", [0.0, 1.79, 1.85, 2.9, 3.0], [Color(0.78, 0.62, 0.45, 0.0), Color(0.78, 0.62, 0.45, 0.0), Color(0.78, 0.62, 0.45, 0.85), Color(0.78, 0.62, 0.45, 0.0), Color(0.78, 0.62, 0.45, 0.0)])
	_dust(shot_root, "Wave", Vector3(0, 3, -30), Vector3(40, 2, 40), 200, 2.4, Vector3(0, 0.15, 1), 40.0, 70.0, Vector2(14.0, 34.0), Color("b89670"), false, Vector3(0, 1.0, 0), true)
	_switch("Wave:emitting", [0.0, 1.8], [false, true])
	_dust(shot_root, "Cloud", Vector3(0, 6, -30), Vector3(34, 4, 40), 90, 3.0, Vector3(0, 1, 0.3), 16.0, 35.0, Vector2(20.0, 44.0), Color("9d7c5a"), false, Vector3(0, 0.5, 0), true)
	_switch("Cloud:emitting", [0.0, 1.8], [false, true])
	_debris(shot_root, "Chunks", Vector3(0, 5, -30), Vector3(30, 3, 40), 90, 38.0, Color("3a2a25"), false)
	_switch("Chunks:emitting", [0.0, 1.8], [false, true])
	_debris(shot_root, "Walls", Vector3(0, 5, -30), Vector3(30, 3, 40), 60, 24.0, Color("c9a27a"), false)
	_switch("Walls:emitting", [0.0, 1.8], [false, true])
	_camera(func(t: float) -> Vector3: return Vector3(1.0, 2.4 + 0.3 * t, 78.0 - 4.0 * t - 5.0 * _smooth(1.8, 2.4, t)),
			func(t: float) -> Vector3: return Vector3(0.0, 24.0 + 10.0 * _smooth(0.0, 1.4, t) - 12.0 * _smooth(1.6, 2.3, t), -30.0),
			func(t: float) -> float: return 0.05 + 0.5 * _smooth(0.9, 1.7, t) + 1.4 * sin(PI * _smooth(1.78, 2.6, t)))


# ---------------------------------------------------------------- shot 4: it falls (3 s)
func _s4() -> void:
	_world("res://levels/sky/sky_l2.webp", Vector3(-0.6, -0.3, -0.7), 1.9, Color("b4835f"), 0.0011, Color("ffc890"))
	_ground(8000.0, Color("a5714f"))
	_machine(Vector3(0, 0, 0), true)
	shot_root.set("hide_cables", true)
	# Dunes between us and it.
	var dune_pos := [Vector3(-160, 0, 90), Vector3(120, 0, 70), Vector3(0, 0, 55), Vector3(-60, 0, 150), Vector3(230, 0, 120), Vector3(-260, 0, 40), Vector3(60, 0, 220)]
	var dune_size := [Vector3(240, 70, 120), Vector3(260, 54, 110), Vector3(300, 62, 90), Vector3(280, 40, 120), Vector3(260, 50, 120), Vector3(260, 80, 110), Vector3(320, 46, 120)]
	for i in dune_pos.size():
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		var d := _mesh(shot_root, s, _flat(Color("a5714f").lerp(Color("c48b5e"), 0.25 * (i % 3))), dune_pos[i] + Vector3(0, -2, 0), "Dune%d" % i)
		d.scale = dune_size[i] * Vector3(1, 0.6, 1)
	_sampled("Machine:rotation", func(t: float) -> Vector3: return Vector3(deg_to_rad(-34.0) * pow(_smooth(0.5, 2.0, t), 1.6), 0.0, 0.0))
	_sampled("Machine:position", func(t: float) -> Vector3: return Vector3(0, -50.0 * _smooth(1.0, 2.4, t), 0.0))
	_track(".:heart", [0.0, 0.55, 0.62, 0.9, 1.5, 3.0], [1.0, 1.0, 0.1, 0.6, 0.0, 0.0])
	_dust(shot_root, "DustWall", Vector3(0, 45, -40), Vector3(420, 30, 60), 90, 3.0, Vector3(0, 1, 0.5), 22.0, 25.0, Vector2(60.0, 140.0), Color("c29a70"), false, Vector3(0, 0.7, 0))
	_switch("DustWall:emitting", [0.0, 1.35], [false, true])
	_dust(shot_root, "Rolling", Vector3(0, 5, 20), Vector3(380, 4, 20), 45, 3.0, Vector3(0, 0.3, 1), 40.0, 30.0, Vector2(40.0, 100.0), Color("b58c66"), false, Vector3(0, 0.4, 0))
	_switch("Rolling:emitting", [0.0, 1.9], [false, true])
	_dust(shot_root, "Fine", Vector3(0, 30, -30), Vector3(220, 25, 40), 30, 3.0, Vector3(0, 1, 0), 14.0, 40.0, Vector2(20.0, 50.0), Color("cfa87c"), true, Vector3(0, 0.3, 0))
	_debris(shot_root, "Chunks", Vector3(0, 30, -40), Vector3(60, 30, 20), 70, 45.0, Color("2b1617"), false)
	_switch("Chunks:emitting", [0.0, 1.5], [false, true])
	_camera(func(t: float) -> Vector3: return Vector3(-30.0 + 12.0 * t / 3.0, 9.0, 320.0 - 18.0 * t),
			func(t: float) -> Vector3: return Vector3(0.0, 52.0 - 14.0 * _smooth(1.2, 3.0, t), 0.0),
			func(t: float) -> float: return 0.04 + 0.5 * sin(PI * _smooth(1.5, 2.5, t)) + 0.15 * _smooth(1.5, 3.0, t))
