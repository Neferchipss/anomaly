extends "res://levels/cinematics/film/s05_shot.gd"
## s06: side on: a Pouncer charges, its bottles burst, it folds into the sand.

const BURST_S := 0.95
const RUN_MPS := 3.6
const SLIDE_M := 1.3
## The road behind the charge: [prop, x, z, yaw, size, tilt].
const YARD: Array = [
	["wreck_bus", -8.5, -14.0, 1.35, 1.2, 0.06], ["dead_tree", 4.6, -13.0, 1.0, 1.5], ["wreck_truck", 10.5, -16.0, 0.7, 1.2, -0.08],
	["fuel_pump", 1.4, -11.0, 0.2, 1.2, 0.14], ["scrap_pile", -2.6, -10.5, 0.6, 1.1], ["dead_tree", -15.0, -21.0, 2.6, 1.9],
	["water_tank", 17.0, -27.0, 0.4, 2.2], ["tyre_stack", 3.0, -6.5, 0.0, 0.7], ["rubble_pile", 7.5, -9.0, 2.0, 1.0],
	["road_barrier", -4.6, -5.6, 0.25, 0.9, 0.05],
]

var _jackal: Node3D
var _shards: Array[MeshInstance3D] = []
var _velocity: Array[Vector3] = []
var _dust: Array[MeshInstance3D] = []
var _flash: OmniLight3D
var _fire: MeshInstance3D
var _fire_mat: StandardMaterial3D
var _spikes: Array[Node3D] = []
var _stump: MeshInstance3D
var _burst_at := Vector3.ZERO
var _burst: bool = false


func _build() -> void:
	var env: Environment = Kit.environment(self, Color.BLACK, Color.BLACK, Color("6a4a66"), 0.2, Color("3a1c22"), 0.008)
	var sky: ShaderMaterial = Kit.storm(env)
	sky.set_shader_parameter(&"horizon", Color("a8503a"))
	# Black scrap close to the lens, at both lower corners.
	var black := Kit.comic(Color("0c080b"))
	for part: Array in [[Vector3(-1.75, -0.02, 2.2), 0.55, 1], [Vector3(1.8, -0.02, 2.15), 0.6, 1]]:
		var prop := Kit.SCRAP[part[2]].instantiate() as Node3D
		add_child(prop)
		prop.position = part[0]
		prop.scale = Vector3.ONE * float(part[1])
		for found: Node in prop.find_children("*", "MeshInstance3D", true, false):
			(found as MeshInstance3D).material_override = black
	Kit.ground(self, Color("7a4c36"))
	Kit.Desert.place(self, YARD, func(_x: float, _z: float) -> float: return 0.0)
	var feet := PackedVector3Array()
	for i: int in 10:
		feet.append(Vector3(-36.0 + i * 8.0, 0.0, -20.0 - 1.4 * i))
	Kit.Desert.telegraph(self, feet, 6.5, Kit.comic(Color("1c1015")), 21)
	Kit.sun(self, Vector3(-22.0, 40.0, 0.0), Color("ffc48a"), 1.3)
	Kit.sun(self, Vector3(-20.0, 180.0, 0.0), Color("8f86ff"), 0.6, false)
	_jackal = Kit.pouncer(self)
	_jackal.rotation.y = -PI * 0.5
	Kit.glow_tank(_jackal, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i: int in 40:
		var hot: bool = i < 28
		var shape := PrismMesh.new()
		var size: float = rng.randf_range(0.04, 0.11)
		shape.size = Vector3(size, size * 2.2, size * 0.5)
		var shard: MeshInstance3D = Kit.mesh(self, shape, Kit.glow(Kit.AMBER, 2.2) if hot else Kit.comic(Color("3a3033")))
		shard.visible = false
		_shards.append(shard)
		_velocity.append(Vector3(rng.randf_range(-4.5, 1.5), rng.randf_range(0.5, 5.5), rng.randf_range(-2.0, 2.5)))
	var sand := Kit.comic(Color("8f5a40"))
	for i: int in 26:
		var puff: MeshInstance3D = Kit.ball(self, rng.randf_range(0.07, 0.16), sand)
		puff.visible = false
		_dust.append(puff)
	_fire_mat = Kit.glow(Color("fff0c0"), 3.0)
	_fire = Kit.ball(self, 0.4, _fire_mat)
	_fire.visible = false
	for i: int in 18:
		var arm := Node3D.new()
		add_child(arm)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rng.randf_range(0.07, 0.13)
		cone.height = rng.randf_range(0.6, 1.2)
		cone.radial_segments = 5
		Kit.mesh(arm, cone, Kit.glow(Kit.AMBER if i % 3 else Kit.AMBER_HOT, 2.5), Vector3(0.0, 0.2 + cone.height * 0.5, 0.0))
		arm.rotation = Vector3(rng.randf_range(-0.5, 0.5), 0.0, TAU * i / 18.0 + rng.randf_range(-0.12, 0.12))
		arm.visible = false
		_spikes.append(arm)
	_flash = Kit.omni(self, Vector3.ZERO, Kit.AMBER_HOT, 0.0, 9.0)


func _show(time: float, step: float) -> void:
	var run: float = RUN_MPS * minf(time, BURST_S)
	var after: float = maxf(0.0, time - BURST_S)
	var slide: float = SLIDE_M * (1.0 - exp(-after * 3.0))
	_jackal.position = Vector3(-RUN_MPS * BURST_S + 0.4 + run + slide, 0.0, 0.0)
	if time >= BURST_S and not _burst:
		_pop()
	_jackal.call(&"update_pose", step, 0.0 if _burst else 1.0)
	_aim_camera(time)
	if not _burst:
		return
	for i: int in _shards.size():
		var v: Vector3 = _velocity[i]
		var at: Vector3 = _burst_at + v * after + Vector3.DOWN * 6.0 * after * after
		_shards[i].visible = true
		_shards[i].position = Vector3(at.x, maxf(0.03, at.y), at.z)
		_shards[i].rotation = v * minf(after, 0.8) * 2.0
	_fire.visible = after < 0.45
	_fire.position = _burst_at
	_fire.scale = Vector3.ONE * lerpf(0.35, 0.75, clampf(after / 0.2, 0.0, 1.0)) * (1.0 - smoothstep(0.3, 0.45, after))
	_fire_mat.albedo_color = Color("fff0c0").lerp(Kit.AMBER_HOT, clampf(after / 0.6, 0.0, 1.0))
	_fire_mat.emission = _fire_mat.albedo_color
	for arm: Node3D in _spikes:
		arm.visible = after < 0.42
		arm.position = _burst_at
		arm.scale = Vector3.ONE * lerpf(0.5, 1.35, 1.0 - exp(-after * 14.0)) * (1.0 - smoothstep(0.26, 0.42, after))
	_flash.position = _burst_at + Vector3(0.0, 0.3, 0.5)
	_flash.light_energy = 3.5 * exp(-after * 3.5)
	var hit: float = maxf(0.0, after - 0.3)
	for i: int in _dust.size():
		_dust[i].visible = hit > 0.0 and hit < 0.9
		var spread: float = float(i) / _dust.size()
		var grow: float = 1.0 - exp(-hit * 4.0)
		_dust[i].position = Vector3(_jackal.position.x + 0.3 + (spread - 0.35) * 2.6 * grow,
				0.03 + 0.12 * grow * absf(sin(i * 2.3)), sin(i * 4.1) * 0.7 * grow)
		_dust[i].scale = Vector3(1.7, 0.6, 1.3) * maxf(0.01, grow * (1.0 - smoothstep(0.4, 0.9, hit)))


func _pop() -> void:
	_burst = true
	_burst_at = global_transform.affine_inverse() * _bottle_mid()
	for bottle: MeshInstance3D in _jackal.get_meta(&"bottles"):
		bottle.visible = false
	_jackal.call(&"play_death", false)


func _bottle_mid() -> Vector3:
	return (Kit.bottle_at(_jackal, "L") + Kit.bottle_at(_jackal, "R")) * 0.5


func _aim_camera(time: float) -> void:
	var shake: float = 0.07 * exp(-maxf(0.0, time - BURST_S) * 8.0) if time >= BURST_S else 0.0
	var x: float = lerpf(-0.9, 0.5, smoothstep(0.0, 1.9, time))
	var jolt := Vector3(sin(time * 71.0), cos(time * 53.0), 0.0) * shake
	aim(Vector3(x, 0.7, 3.8) + jolt, Vector3(x, 0.96, 0.0) + jolt, 46.0)
