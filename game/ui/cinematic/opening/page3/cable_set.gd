extends "res://ui/cinematic/opening/page3/panel.gd"
## Panel 9 (4.5 s): cheek on the ground, the huge black cable running to the wreck. It swells once with
## each beat, and the swell travels up it and passes Nine's ear.

## When each beat passes the ear on the sound track (game/audio/cinematic/README.md).
const EARS := [0.8, 3.0]
const TRAVEL_S := 1.5
## A swell reaches the ear this far through its travel.
const AT_EAR := 0.85
const RADIUS := 0.46
const STEP_M := 0.7
## The cable's run, near to far.
const PATH := [Vector3(1.5, 0.4, 3.5), Vector3(1.25, 0.4, 0.5), Vector3(0.75, 0.4, -3.0), Vector3(-0.3, 0.4, -8.0),
		Vector3(-1.4, 0.4, -16.0), Vector3(0.2, 0.4, -30.0), Vector3(4.5, 0.4, -55.0), Vector3(9.0, 0.4, -100.0),
		Vector3(13.0, 0.4, -170.0)]

var _points := PackedVector3Array()
var _along := PackedFloat32Array()
var _mesh := ArrayMesh.new()
var _collars: Array[Node3D] = []
var _camera_base: Transform3D


func _build() -> void:
	Kit.environment(self, 50.0, 500.0)
	var sand := Kit.mat(Color("d9ac7c"), Color(0.34, 0.2, 0.22))
	Kit.box(self, Vector3(900.0, 0.2, 900.0), sand, Vector3(0.0, -0.1, -440.0))
	Kit.wreck(self, 210.0, 0.6, 20.0, Color("1c0f12"))

	var curve := Curve3D.new()
	for i: int in PATH.size():
		var tangent: Vector3 = (PATH[mini(i + 1, PATH.size() - 1)] - PATH[maxi(i - 1, 0)]) / 6.0
		curve.add_point(PATH[i], -tangent, tangent)
	var length: float = curve.get_baked_length()
	var at := 0.0
	while at < length:
		_points.append(curve.sample_baked(at))
		_along.append(at)
		# Far off, a coarser cable is enough.
		at += STEP_M if at < 40.0 else STEP_M * 4.0

	var rubber := Kit.mat(Color("2b2229"), Color(0.05, 0.035, 0.06), false)
	rubber.set_shader_parameter("specular_strength", 0.0)
	rubber.set_shader_parameter("specular_color", Color(1.0, 0.7, 0.5))
	Kit.add(self, _mesh, rubber)
	var iron := Kit.mat(Color("7a4a38"), Color(0.1, 0.06, 0.09), false)
	for i: int in range(3, mini(_points.size() - 1, 70), 4):
		var torus := TorusMesh.new()
		torus.inner_radius = 0.92
		torus.outer_radius = 1.14
		torus.rings = 24
		var holder := Kit.pivot(self, _points[i])
		holder.basis = Basis.looking_at((_points[i + 1] - _points[i - 1]).normalized())
		Kit.add(holder, torus, iron, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
		holder.set_meta("index", i)
		_collars.append(holder)

	# Stones close to the eye give the cable its size.
	var stone := Kit.mat(Color("9a6c52"), Color(0.22, 0.13, 0.16))
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for i: int in 110:
		var z: float = random.randf_range(-14.0, 0.6)
		var x: float = random.randf_range(-4.5, 0.15)
		var r: float = random.randf_range(0.008, 0.045)
		Kit.ball(self, r, stone, Vector3(x, r * 0.35, z), Vector3(1.3, 0.7, 1.0))

	Kit.sun(self, Vector3(0.75, -0.42, 0.3), Color(1.0, 0.8, 0.62), 1.6, 45.0)
	_camera_base = shot.transform


## Metres along the cable where each beat's swell is now.
func _swells(t: float) -> Array[float]:
	var out: Array[float] = []
	for ear: float in EARS:
		var p: float = (t - ear) / TRAVEL_S + AT_EAR
		if p >= 0.0 and p <= 1.0:
			out.append(46.0 * (1.0 - p) * (1.0 - p) - 1.0)
	return out


func _radius(along: float, swells: Array[float]) -> float:
	var r: float = RADIUS
	for at: float in swells:
		var d: float = (along - at) / 1.5
		r += RADIUS * 0.85 * exp(-d * d)
	return r


func _pose(t: float) -> void:
	var swells: Array[float] = _swells(t)
	var radii := PackedFloat32Array()
	for along: float in _along:
		radii.append(_radius(along, swells))
	Kit.tube_mesh(_points, radii, 18, _mesh)
	for collar: Node3D in _collars:
		var i: int = collar.get_meta("index")
		var r: float = _radius(_along[i], swells)
		collar.scale = Vector3(r, r, r)
		collar.position.y = _points[i].y
	# The ground jumps as the beat goes past the ear.
	var jolt := 0.0
	for ear: float in EARS:
		var since: float = t - ear
		if since > 0.0:
			jolt += exp(-since * 7.0) * sin(since * 34.0)
	var creep: float = Kit.ramp(t, 0.0, 4.5)
	shot.transform = _camera_base
	shot.position += Vector3(0.0, jolt * 0.035, -0.55 * creep)
	shot.rotate_object_local(Vector3.BACK, deg_to_rad(-3.0 * creep + jolt * 1.1))
