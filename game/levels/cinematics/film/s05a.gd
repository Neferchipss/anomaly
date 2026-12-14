extends "res://levels/cinematics/film/s05_shot.gd"
## s05a: close on a Pouncer's back: the glowing bottles, bolts and hoses fill the frame. The lens slides past
## the shoulder; its breath moves the hoses. Behind it only storm sky.

var _jackal: Node3D
var _sky: ShaderMaterial
var _hoses: Array[ImmediateMesh] = []
var _bolts: Array[MeshInstance3D] = []


func _build() -> void:
	var env: Environment = Kit.environment(self, Color.BLACK, Color.BLACK, Color("3c2848"), 0.12, Color.BLACK, 0.0)
	_sky = Kit.storm(env)
	# The sky is tipped so its horizon sits under the frame: only storm behind the back.
	env.sky_rotation = Vector3(deg_to_rad(-34.0), 0.0, 0.0)
	_sky.set_shader_parameter(&"horizon", Color("6a3840"))
	_sky.set_shader_parameter(&"cloud_amount", 0.68)
	# Hard key over the shoulder, a cold rim from the far side: the rest falls into shadow.
	Kit.sun(self, Vector3(-30.0, 55.0, 0.0), Color("ffb084"), 0.62)
	Kit.sun(self, Vector3(-18.0, -150.0, 0.0), Color("9a8cff"), 0.9, false)
	_jackal = Kit.pouncer(self)
	var rubber := Kit.comic(Color("2a1e24"))
	var steel := Kit.comic(Color("8a7a70"))
	for i: int in 4:
		var hose := ImmediateMesh.new()
		Kit.mesh(self, hose, rubber)
		_hoses.append(hose)
	for i: int in 12:
		_bolts.append(Kit.ball(self, 0.017, steel))


func _show(time: float, step: float) -> void:
	_jackal.call(&"update_pose", step, 0.0)
	var beat: float = pow(maxf(0.0, sin(time * TAU / 1.2)), 6.0)
	Kit.glow_tank(_jackal, 0.3 + 0.55 * beat)
	var here: Transform3D = global_transform.affine_inverse()
	var left: Vector3 = here * Kit.bottle_at(_jackal, "L")
	var right: Vector3 = here * Kit.bottle_at(_jackal, "R")
	var mid: Vector3 = (left + right) * 0.5
	var breath: float = sin(time * TAU / 1.5)
	# Two hoses off each bottle: one up and over the shoulder, one down into the ribs.
	for i: int in 4:
		var bottle: Vector3 = left if i % 2 == 0 else right
		var out: float = -1.0 if i % 2 == 0 else 1.0
		var upper: bool = i < 2
		var from: Vector3 = bottle + (Vector3(out * 0.07, 0.13, 0.02) if upper else Vector3(out * 0.08, -0.15, 0.04))
		var to: Vector3 = mid + (Vector3(out * 0.1, -0.02, -0.34) if upper else Vector3(out * 0.14, -0.4, -0.12))
		var bend: Vector3 = from.lerp(to, 0.5) + (Vector3(out * 0.3, 0.14, 0.1) if upper
				else Vector3(out * 0.34, -0.02, 0.14))
		bend += Vector3(out * 0.012, 0.028, 0.012) * breath * (1.0 if upper else -0.7)
		var points := PackedVector3Array()
		for k: int in 13:
			var u: float = k / 12.0
			points.append(from.lerp(bend, u).lerp(bend.lerp(to, u), u))
		Kit.tube(_hoses[i], points, 0.04 if upper else 0.03)
	# Bolt heads round each bottle's two clamp bands, on the side the lens sees.
	for i: int in _bolts.size():
		var bottle: Vector3 = left if i < 6 else right
		var a: float = (i % 3 - 1) * 0.75
		var high: float = 0.085 if i % 6 < 3 else -0.2
		_bolts[i].position = bottle + Vector3(sin(a) * 0.082, high, cos(a) * 0.082)
	_sky.set_shader_parameter(&"drift", time * 0.12)
	# Round the right shoulder, ending square on the bottles.
	var k: float = 1.0 - pow(1.0 - time / 3.0, 1.6)
	var yaw: float = lerpf(0.85, 0.32, k)
	var reach: float = lerpf(1.8, 1.6, k)
	aim(mid + Vector3(sin(yaw) * reach, lerpf(0.2, 0.08, k), cos(yaw) * reach),
			mid + Vector3(0.03, -0.02, -0.04), 38.0)
