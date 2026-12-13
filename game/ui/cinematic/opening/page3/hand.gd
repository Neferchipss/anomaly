extends Node3D
## Nine's bare right hand and forearm, built from tubes. It reaches along -Z, palm down (-Y), thumb on -X.
## `set_grip` curls it: 0 open, 1 closed round something.

const Kit := preload("res://ui/cinematic/opening/page3/kit.gd")

## Knuckle position, rest direction in the X-Z plane, three segment lengths, thickness.
const FINGERS := [
	[Vector3(-0.033, 0.0, -0.092), -0.10, [0.043, 0.027, 0.022], 0.0125],
	[Vector3(-0.011, 0.003, -0.098), -0.02, [0.048, 0.031, 0.023], 0.0128],
	[Vector3(0.012, 0.001, -0.095), 0.06, [0.045, 0.029, 0.023], 0.0122],
	[Vector3(0.033, -0.004, -0.086), 0.16, [0.036, 0.023, 0.021], 0.0110],
]

var _skin: ShaderMaterial
var _meshes: Array[ArrayMesh] = []
var _grip := -1.0


func _ready() -> void:
	_skin = Kit.mat(Color("9c8078"), Color(0.27, 0.19, 0.24))
	# Forearm and palm never change.
	Kit.tube(self, [Vector3(0.14, 0.12, 0.95), Vector3(0.03, 0.035, 0.3), Vector3(0.0, 0.0, 0.035),
			Vector3(0.0, 0.0, 0.0)], [0.075, 0.052, 0.036, 0.04], _skin, 16)
	var palm := Kit.pivot(self)
	palm.scale = Vector3(1.0, 0.6, 1.0)
	for f: Array in FINGERS:
		var knuckle: Vector3 = f[0]
		Kit.tube(palm, [Vector3(knuckle.x * 0.45, 0.0, 0.0), Vector3(knuckle.x * 0.95, knuckle.y * 1.6,
				knuckle.z * 0.92)], [0.03, 0.022], _skin, 12)
	for i: int in FINGERS.size() + 1:
		var mesh := ArrayMesh.new()
		_meshes.append(mesh)
		Kit.add(self, mesh, _skin)
	set_grip(0.0)


func set_grip(value: float) -> void:
	if is_equal_approx(value, _grip):
		return
	_grip = value
	for i: int in FINGERS.size():
		var f: Array = FINGERS[i]
		var yaw: float = f[1]
		var out := Vector3(sin(yaw), 0.0, -cos(yaw))
		var at: Vector3 = f[0]
		var points := PackedVector3Array([at])
		var bend := lerpf(0.12, 0.35, float(i) / 3.0) * (1.0 - value)
		for k: int in 3:
			bend += lerpf(0.14, [0.75, 1.15, 0.9][k], value)
			at += (out * cos(bend) + Vector3.DOWN * sin(bend)) * float(f[2][k])
			points.append(at)
		var w: float = f[3] * 1.4
		Kit.tube_mesh(points, PackedFloat32Array([w * 1.15, w, w * 0.92, w * 0.78]), 10, _meshes[i])
	var thumb := PackedVector3Array([
		Vector3(-0.022, -0.004, -0.014),
		Vector3(-0.055, -0.012, -0.045).lerp(Vector3(-0.046, -0.022, -0.05), value),
		Vector3(-0.072, -0.018, -0.078).lerp(Vector3(-0.044, -0.05, -0.078), value),
		Vector3(-0.082, -0.022, -0.103).lerp(Vector3(-0.022, -0.064, -0.092), value),
	])
	Kit.tube_mesh(thumb, PackedFloat32Array([0.029, 0.022, 0.018, 0.0145]), 10, _meshes[FINGERS.size()])
