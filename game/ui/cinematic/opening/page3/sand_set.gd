extends "res://ui/cinematic/opening/page3/panel.gd"
## Panel 8 (5.5 s): Nine is dragged backwards away from the fallen wreck. Two heel lines in the sand run
## back to it, and along its foot pairs of amber lights come on and turn to face us.

const Loader := preload("res://art/weapons/glb_loader.gd")
const ENEMY_GLB := "res://art/enemies/jackal_claw/jackal_claw.glb"
## The far beats on the sound track (game/audio/cinematic/README.md): lights come on and the frame kicks.
const BEATS := [1.2, 3.9]
const FOV := 62.0
const LINE_X := 0.17
const LINE_STEP_M := 0.45
const HEELS_AHEAD_M := 2.35
## Where each watcher stands (x, distance), and when its lights come on.
const WATCHERS := [
	[-6.5, 19.0, 1.2], [5.0, 23.0, 1.2], [-2.6, 29.0, 2.0], [9.5, 20.0, 2.4], [-12.0, 27.0, 2.8],
	[2.0, 36.0, 3.1], [14.0, 30.0, 3.4], [-8.0, 40.0, 3.6], [7.0, 44.0, 3.9],
]

var _lines: Array = []
var _legs: Node3D
var _feet: Array[Node3D] = []
var _watchers: Array = []
var _camera_base: Transform3D


func _build() -> void:
	Kit.environment(self, 45.0, 420.0)
	var sand := Kit.mat(Color("d9ac7c"), Color(0.34, 0.2, 0.22))
	Kit.box(self, Vector3(900.0, 0.2, 900.0), sand, Vector3(0.0, -0.1, -420.0))
	Kit.wreck(self, 130.0, 0.52, 4.0, Color("1c0f12"))
	_build_drift(sand)
	_build_lines()
	_build_legs()
	_build_watchers()
	Kit.sun(self, Vector3(-0.75, -0.4, 0.35), Color(1.0, 0.76, 0.56), 1.5, 55.0)
	_camera_base = shot.transform


## Low drifts and scrap off the wreck, so the sand has shape and distance.
func _build_drift(sand: Material) -> void:
	var scrap := Kit.mat(Color("4a2a26"), Color(0.1, 0.06, 0.09))
	var random := RandomNumberGenerator.new()
	random.seed = 8
	for i: int in 34:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * random.randf_range(4.0, 30.0), -0.05, random.randf_range(-60.0, 2.0))
		Kit.ball(self, 1.0, sand, at, Vector3(random.randf_range(1.5, 6.0), random.randf_range(0.12, 0.45),
				random.randf_range(0.8, 2.0)))
	for i: int in 90:
		var x: float = random.randf_range(0.9, 16.0) * (-1.0 if i % 2 == 0 else 1.0)
		var size: float = random.randf_range(0.03, 0.14)
		Kit.box(self, Vector3(size * 2.2, size, size), scrap, Vector3(x, size * 0.3, random.randf_range(-32.0, 1.0)),
				Vector3(random.randf_range(-20.0, 20.0), random.randf_range(0.0, 180.0), random.randf_range(-20.0, 20.0)))


## The furrows his heels cut, from the wreck to where they are now.
func _build_lines() -> void:
	var furrow := Kit.mat(Color("5c3426"), Color(0.14, 0.08, 0.1), false)
	var lip := Kit.mat(Color("f0c894"), Color(0.45, 0.28, 0.27), false)
	var z := 6.0
	while z > -48.0:
		var piece := Kit.pivot(self, Vector3(sin(z * 0.45) * 0.16 + sin(z * 1.7) * 0.03, 0.0, z))
		piece.rotation.y = 0.072 * cos(z * 0.45) + 0.05 * cos(z * 1.7)
		for side: float in [-LINE_X, LINE_X]:
			Kit.box(piece, Vector3(0.11, 0.012, LINE_STEP_M * 1.08), furrow, Vector3(side, 0.004, 0.0))
			Kit.box(piece, Vector3(0.028, 0.035, LINE_STEP_M * 1.08), lip, Vector3(side - 0.07, 0.008, 0.0))
			Kit.box(piece, Vector3(0.028, 0.035, LINE_STEP_M * 1.08), lip, Vector3(side + 0.07, 0.008, 0.0))
		_lines.append(piece)
		z -= LINE_STEP_M


## Nine's own legs and boots, seen from the eyes.
func _build_legs() -> void:
	var cloth := Kit.mat(Color("57616a"), Color(0.13, 0.12, 0.18))
	var leather := Kit.mat(Color("3c2a24"), Color(0.08, 0.05, 0.08), false)
	_legs = Kit.pivot(self)
	for s: float in [-1.0, 1.0]:
		var foot := Kit.pivot(_legs)
		Kit.tube(foot, [Vector3(s * 0.16, 0.46, -0.5), Vector3(s * 0.2, 0.34, -1.25),
				Vector3(s * 0.17, 0.14, -2.12)], [0.15, 0.11, 0.075], cloth, 14)
		Kit.tube(foot, [Vector3(s * 0.17, 0.15, -2.08), Vector3(s * LINE_X, 0.1, -2.32)], [0.095, 0.1], leather)
		Kit.tube(foot, [Vector3(s * LINE_X, 0.09, -2.32), Vector3(s * 0.23, 0.3, -2.42)], [0.092, 0.066], leather)
		Kit.box(foot, Vector3(0.15, 0.035, 0.26), leather, Vector3(s * 0.215, 0.24, -2.45),
				Vector3(62.0, -s * 14.0, 0.0))
		_feet.append(foot)


## Near-black shapes with two lit tanks each: side on and dark, until the lights come on and they turn.
func _build_watchers() -> void:
	var hide := Kit.mat(Color("150d11"), Color(0.04, 0.025, 0.045), false)
	hide.set_shader_parameter("specular_strength", 0.0)
	for i: int in WATCHERS.size():
		var data: Array = WATCHERS[i]
		var body := Kit.pivot(self, Vector3(data[0], 0.0, -float(data[1])))
		var model := Node3D.new()
		model.set_script(Loader)
		model.set("glb_path", ENEMY_GLB)
		body.add_child(model)
		for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = hide
		var tanks := Kit.glow(2.0)
		for x: float in [-0.24, 0.24]:
			Kit.cyl(body, 0.11, 0.34, tanks, Vector3(x, 1.62, 0.12))
			Kit.ball(body, 0.11, tanks, Vector3(x, 1.79, 0.12))
		_watchers.append([body, tanks, float(data[2]), 95.0 if data[0] < 0.0 else -95.0])


func _pose(t: float) -> void:
	# He pulls in heaves: most of the way on each step.
	var steps: float = t / 0.9
	var pulled: float = (floorf(steps) + smoothstep(0.0, 0.7, steps - floorf(steps))) * 0.72
	var heave: float = sin(clampf((steps - floorf(steps)) / 0.7, 0.0, 1.0) * PI)
	shot.transform = _camera_base
	shot.position += Vector3(sin(steps * PI) * 0.035, heave * 0.05 + 0.1 * Kit.ramp(t, 0.0, 5.5), pulled)
	shot.rotate_object_local(Vector3.BACK, deg_to_rad(sin(steps * PI) * 1.6))
	var hit := 0.0
	for beat: float in BEATS:
		hit += _hit(t, beat)
	shot.fov = FOV - 2.0 * hit
	_legs.position.z = pulled
	for i: int in _feet.size():
		_feet[i].position.y = 0.012 * absf(sin(t * 11.0 + i * 2.0)) * heave
	for piece: Node3D in _lines:
		piece.visible = piece.position.z < pulled - HEELS_AHEAD_M
	for watcher: Array in _watchers:
		var body: Node3D = watcher[0]
		var tanks: ShaderMaterial = watcher[1]
		var on: float = watcher[2]
		var lit: float = 1.0 if t >= on else 0.0
		tanks.set_shader_parameter("albedo_color", Kit.AMBER if t >= on else Color("24161a"))
		tanks.set_shader_parameter("emissive_energy", lit * (2.0 + 1.5 * (1.0 - Kit.ramp(t, on, on + 0.3)) + 2.5 * hit))
		body.rotation_degrees.y = float(watcher[3]) * (1.0 - Kit.ramp(t, on + 0.15, on + 0.95))
