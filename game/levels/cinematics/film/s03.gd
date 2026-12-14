extends "res://levels/cinematics/film/s03_hall.gd"
## s03: inside the heart. Black, then amber light climbs the walls, Amber falling in threads. Push in.

## [spot on the floor, seconds it starts falling]. Kept off the camera's line to the Core.
const THREADS: Array = [
	[Vector2(-7.5, 3.0), 0.9], [Vector2(8.5, 1.0), 1.2], [Vector2(-4.0, -6.0), 1.6], [Vector2(5.5, -8.0), 1.9],
	[Vector2(-12.0, -4.0), 2.1], [Vector2(12.5, -6.0), 2.4], [Vector2(-9.0, 9.0), 2.6], [Vector2(6.8, 7.5), 2.9],
]
const CEILING := 21.5
const FALL_MPS := 16.0
const BEADS := 7

var _lights: Array[OmniLight3D] = []
var _streams: Array[MeshInstance3D] = []
var _beads: Array[MeshInstance3D] = []
var _rim: OmniLight3D
var _floor: OmniLight3D
var _world: Environment


func _build() -> void:
	super()
	_world = (find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment).environment
	_world.adjustment_enabled = true
	for i: int in 6:
		var a: float = TAU * (i + 0.5) / 6.0
		_lights.append(Kit.omni(self, Vector3(sin(a) * 18.0, 0.0, cos(a) * 18.0), Kit.AMBER_HOT, 0.0, 28.0))
	# Behind the Core, so it stands up as a black shape with a burning edge.
	_rim = Kit.omni(self, Vector3(0.0, 7.0, -9.0), Kit.AMBER, 0.0, 16.0)
	_floor = Kit.omni(self, Vector3(0.0, 1.0, 9.0), Color("a0302a"), 0.0, 12.0)
	var amber := Kit.glow(Kit.AMBER, 1.6)
	for thread: Array in THREADS:
		var spot: Vector2 = thread[0]
		var shape := CylinderMesh.new()
		shape.top_radius = 0.055
		shape.bottom_radius = 0.035
		shape.height = 1.0
		shape.radial_segments = 6
		_streams.append(Kit.mesh(self, shape, amber, Vector3(spot.x, CEILING, spot.y)))
		for i: int in BEADS:
			_beads.append(Kit.ball(self, 0.12, amber))


func _show(time: float, _step: float) -> void:
	_world.adjustment_brightness = smoothstep(0.25, 1.7, time)
	var rise: float = smoothstep(0.5, 4.6, time) * 2.0
	climb(rise)
	key_sun.light_energy = 0.75 * smoothstep(0.5, 4.2, time)
	rim_sun.light_energy = 1.3 * smoothstep(1.2, 3.8, time)
	var on: float = smoothstep(0.4, 2.2, time)
	vein_glow.emission_energy_multiplier = 1.3
	for i: int in _lights.size():
		_lights[i].position.y = 1.0 + 6.5 * rise
		_lights[i].light_energy = on * (4.0 + 0.5 * sin(time * 5.0 + i * 2.0))
	_rim.light_energy = 6.0 * smoothstep(1.4, 3.6, time)
	_floor.light_energy = 1.6 * smoothstep(1.0, 3.0, time)
	heart_glow.emission_energy_multiplier = 0.0
	heart_glow.albedo_color = Color("170c0c")
	heart_glow.emission = Color("170c0c")
	for i: int in THREADS.size():
		var spot: Vector2 = THREADS[i][0]
		var since: float = maxf(0.0, time - float(THREADS[i][1]))
		var length: float = minf(since * FALL_MPS, CEILING)
		_streams[i].visible = since > 0.0
		_streams[i].scale.y = maxf(0.01, length)
		_streams[i].position.y = CEILING - length * 0.5
		for k: int in BEADS:
			var fallen: float = fposmod(since * 9.0 + k * CEILING / BEADS + i * 1.7, CEILING)
			var bead: MeshInstance3D = _beads[i * BEADS + k]
			bead.visible = since > 0.0 and fallen < length
			bead.position = Vector3(spot.x, CEILING - fallen, spot.y)
			bead.scale = Vector3(0.8, 2.6, 0.8)
	var push: float = smoothstep(0.0, 5.0, time)
	aim(Vector3(2.4, 8.6, 20.5).lerp(Vector3(0.8, 7.2, 13.5), push), Vector3(0.0, 6.0, 0.0), 60.0)
