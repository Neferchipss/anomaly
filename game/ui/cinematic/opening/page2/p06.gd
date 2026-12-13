extends "res://ui/cinematic/opening/page2/panel_kit.gd"
## Panel 6, "It had never run. It started when you did." (6 s): two seconds of black, then the heart far
## below the lab window. A ring of amber lights up around it; on the one beat the glass shakes and the
## cables jerk tight. The thick cable entering from the left is the one that crosses the gutter from panel 5.

const GlassShader := preload("res://ui/cinematic/opening/page2/glass.gdshader")
const HazeShader := preload("res://ui/cinematic/opening/page2/haze.gdshader")
const HEART := Vector3(0.6, -3.4, -10.0)
const HEART_GLB := "res://art/enemies/boss/core.glb"
const HeartLoader := preload("res://art/weapons/glb_loader.gd")
## Longest side of the heart in metres: inside the ring (3.9 by 3.55), as the old stand-in was.
const HEART_SIZE := 5.6
const BEAT := 3.7
const SEGMENTS := 30

var _black: ColorRect
var _window := Node3D.new()
var _glass: ShaderMaterial
var _haze: ShaderMaterial
var _heart := Node3D.new()
var _ring: Array[ShaderMaterial] = []
var _ring_lights: Array[OmniLight3D] = []
var _cables: Array[Dictionary] = []


func _length() -> float:
	return 6.0


func _build() -> void:
	_haze = ShaderMaterial.new()
	_haze.shader = HazeShader
	var back := QuadMesh.new()
	back.size = Vector2(34, 22)
	part(back, Vector3(0.6, -5.0, -19.0), _haze)
	_build_heart()
	_build_ring()
	_build_pit()
	_build_cables()
	_build_window()
	key_light(Vector3(-0.8, 0.7, 0.25), Color(0.62, 0.74, 0.95), 1.3, 30.0)
	for at: Vector3 in [Vector3(-3.6, -0.5, 1.6), Vector3(3.6, -0.5, 1.6), Vector3(0.0, -3.4, 1.6)]:
		_ring_lights.append(omni(HEART + at, AMBER, 0.0, 5.0))
	_black = wash(Color.BLACK)


## The heart is the boss core itself (res://art/enemies/boss/core.glb), as in panel 2 and as the player meets it at
## the end: one heart. Scaled to sit inside the amber ring, in the same dark rust paint and the same light.
func _build_heart() -> void:
	_heart.position = HEART
	add_child(_heart)
	var rust := comic(Color(0.20, 0.13, 0.11), Color(0.025, 0.02, 0.035))
	var core := HeartLoader.new()
	core.glb_path = HEART_GLB
	core.disable_shadows = false
	_heart.add_child(core)
	var bounds := AABB()
	var first := true
	for found: Node in core.find_children("*", "MeshInstance3D", true, false):
		var mi := found as MeshInstance3D
		mi.material_override = rust
		var box: AABB = core.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if first:
		push_warning("panel 6: the boss core model did not load")
		return
	var scale_to := HEART_SIZE / maxf(bounds.get_longest_axis_size(), 0.01)
	core.scale = Vector3.ONE * scale_to
	core.position = -bounds.get_center() * scale_to


func _build_ring() -> void:
	for i in SEGMENTS:
		var points := PackedVector3Array()
		for j in 7:
			var a := TAU * (i + j / 6.0 * 0.8) / SEGMENTS - PI * 0.5
			points.append(Vector3(cos(a) * 3.9, sin(a) * 3.55, sin(a) * -0.9))
		var mat := glow(AMBER, 0.0)
		mat.set_shader_parameter(&"albedo_color", Color(0.07, 0.05, 0.04))
		_ring.append(mat)
		part(tube_mesh(points, 0.17, 10), HEART + Vector3(0, 0, 1.9), mat)


## Girders, walkways and the floor far below, so the heart has a size.
func _build_pit() -> void:
	var rib := comic(Color(0.09, 0.07, 0.07), Color(0.012, 0.012, 0.022))
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var points := PackedVector3Array()
			for j in 17:
				var a := lerpf(-1.3, 1.25, j / 16.0)
				points.append(Vector3(side * (8.8 - cos(a) * 2.4 + i * 0.5), -3.0 + sin(a) * 7.0, -7.0 - i * 3.0))
			part(tube_mesh(points, 0.42, 8, 0.6), Vector3.ZERO, rib)
	for i in 9:
		box(Vector3(0.25, 0.12, 9.0), Vector3(-8.0 + i * 2.0, -9.6, -10.0), rib)
	box(Vector3(15.0, 0.14, 0.7), Vector3(0.0, -6.7, -6.6), rib)
	for i in 40:
		box(Vector3(0.05, 0.42, 0.05), Vector3(-7.4 + i * 0.38, -6.45, -6.3), rib)
	box(Vector3(15.0, 0.05, 0.05), Vector3(0.0, -6.22, -6.3), rib)
	# one tiny lamp on the walkway
	ball(0.07, Vector3(-2.3, -6.3, -6.5), flat(Color(2.2, 2.3, 2.4)))


func _build_cables() -> void:
	var black := comic(Color(0.05, 0.045, 0.055), Color(0.008, 0.008, 0.014), false)
	black.set_shader_parameter(&"specular_strength", 0.0)
	# from, to, slack, thickness; the first one is the cable from panel 5
	for c: Array in [[Vector3(-4.9, -0.9, -3.0), HEART + Vector3(-2.0, 0.3, 1.4), 1.35, 0.17],
			[Vector3(7.5, 0.3, -6.0), HEART + Vector3(2.3, 0.6, 0.5), 1.5, 0.13],
			[Vector3(6.5, -4.8, -5.0), HEART + Vector3(1.8, -1.4, 0.8), 1.1, 0.11],
			[Vector3(-7.5, 0.6, -8.0), HEART + Vector3(-1.9, 1.7, 0.6), 1.6, 0.12],
			[Vector3(-7.0, -7.5, -7.0), HEART + Vector3(-1.3, -1.9, 1.0), 0.9, 0.14]]:
		var mi := part(null, Vector3.ZERO, black)
		_cables.append({"node": mi, "from": c[0], "to": c[1], "slack": c[2], "radius": c[3], "sag": -1.0})


func _build_window() -> void:
	var frame := flat(INK)
	var edge := comic(Color(0.20, 0.22, 0.26), Color(0.012, 0.012, 0.02), false)
	add_child(_window)
	# in camera space, 1.7 m ahead of the lens
	for bar: Array in [[Vector3(4.2, 0.30, 0.06), Vector3(0, 0.98, 0)], [Vector3(4.2, 0.34, 0.06), Vector3(0, -0.98, 0)],
			[Vector3(0.36, 2.2, 0.06), Vector3(-1.72, 0, 0)], [Vector3(0.36, 2.2, 0.06), Vector3(1.72, 0, 0)],
			[Vector3(0.075, 2.2, 0.05), Vector3(-0.78, 0, 0)], [Vector3(0.075, 2.2, 0.05), Vector3(1.20, 0, 0)]]:
		box(bar[0], bar[1], frame, _window)
	for lip: Array in [[Vector3(3.1, 0.012, 0.012), Vector3(0, -0.805, 0.035)],
			[Vector3(0.012, 1.63, 0.012), Vector3(-1.535, 0.01, 0.035)],
			[Vector3(0.012, 1.63, 0.012), Vector3(-0.738, 0.01, 0.035)],
			[Vector3(0.012, 1.63, 0.012), Vector3(1.163, 0.01, 0.035)]]:
		box(lip[0], lip[1], edge, _window)
	_glass = ShaderMaterial.new()
	_glass.shader = GlassShader
	var pane := QuadMesh.new()
	pane.size = Vector2(3.3, 1.9)
	part(pane, Vector3(0, 0, -0.03), _glass, _window)


func _pose(_time: float) -> void:
	var open := t >= 2.0
	_black.visible = not open
	var since := t - BEAT
	var shake := exp(-since * 3.0) if since >= 0.0 else 0.0
	_glass.set_shader_parameter(&"shake", shake * absf(sin(since * 40.0)))

	var lit := ramp(2.35, BEAT) * SEGMENTS * 0.5
	var flare := 0.0 if since < 0.0 else exp(-since * 2.2)
	for i in SEGMENTS:
		# the ring lights from the bottom up both sides and closes at the top on the beat
		var order := float(mini(i, SEGMENTS - i))
		var on := clampf(lit - order, 0.0, 1.0) if since < 0.0 else 1.0
		_ring[i].set_shader_parameter(&"emissive_energy", on * (0.85 + flare * 0.6))
	for light in _ring_lights:
		light.light_energy = ramp(2.5, BEAT) * 1.3 + flare * 2.0
	_haze.set_shader_parameter(&"lift", 1.0 + flare * 0.8)
	_haze.set_shader_parameter(&"warm", ramp(BEAT - 0.2, BEAT + 0.1) * (0.45 + flare * 0.55))
	_heart.scale = Vector3.ONE * (1.0 + flare * 0.06 * (1.0 if since < 0.5 else 0.6))

	# slack, then on the beat they snap straight, overshoot and settle
	var tight := 0.0 if since < 0.0 else clampf(since / 0.12, 0.0, 1.0)
	var twang := 0.0 if since < 0.12 else sin((since - 0.12) * 34.0) * exp(-(since - 0.12) * 4.0)
	for c: Dictionary in _cables:
		var sag: float = c["slack"] * (1.0 - tight * 0.94) + twang * 0.16
		if absf(sag - c["sag"]) > 0.002:
			c["sag"] = sag
			(c["node"] as MeshInstance3D).mesh = tube_mesh(hang(c["from"], c["to"], sag), c["radius"], 10)

	var push := ramp(2.0, 6.0)
	var eye := Vector3(-0.15, 0.55, 2.9).lerp(Vector3(0.05, 0.42, 2.25), push)
	var jolt := Vector3(sin(since * 71.0), sin(since * 53.0), 0) * shake * 0.035
	aim(eye + breathe(0.012) + jolt, HEART + Vector3(0, 0.45, 0) + jolt * 2.0, deg_to_rad(shake * sin(since * 47.0) * 1.4))
	shot.fov = 50.0 + flare * 2.0
	_window.transform = shot.transform.translated_local(Vector3(0, 0, -1.7))
	var rattle := Vector3(sin(since * 90.0), sin(since * 77.0), 0) * shake * 0.022
	_window.translate_object_local(rattle)
