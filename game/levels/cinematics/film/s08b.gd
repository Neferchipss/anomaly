extends "res://levels/cinematics/film/s03_hall.gd"
## s08b: the great heart lights up, one huge beat. Red now: Nine's blood turned the Amber.

const BEAT_S := 0.7
const RED := Color("ff2a1a")
const DEAD := Color("2a0f0d")

var _core_light: OmniLight3D
var _key: OmniLight3D
var _wall: Array[OmniLight3D] = []
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D


func _build() -> void:
	super()
	_core_light = Kit.omni(self, Vector3(0.0, 8.0, 6.0), RED, 0.0, 30.0)
	_key = Kit.omni(self, Vector3(-8.0, 11.0, 7.0), Color("ff9a70"), 0.6, 18.0)
	for i: int in 6:
		var a: float = TAU * i / 6.0
		_wall.append(Kit.omni(self, Vector3(sin(a) * 19.0, 6.0, cos(a) * 19.0), RED, 0.0, 16.0))
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 6
	_ring_mat = Kit.glow(RED, 3.0)
	_ring = Kit.mesh(self, torus, _ring_mat, Vector3(0.0, 2.0, 0.0))
	heart_ball.visible = true
	if frame != null:
		frame.visible = false
	var iron := Kit.comic(Color("3a2a2e"))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.93
	hoop.outer_radius = 1.02
	hoop.rings = 48
	hoop.ring_segments = 8
	for i: int in 4:
		var rib: MeshInstance3D = Kit.mesh(core_root, hoop, iron, Vector3(0.0, 5.5, 0.0))
		rib.rotation = Vector3(PI * 0.5, PI * (i + 0.5) / 4.0, 0.0)
		rib.scale = Vector3.ONE * 2.4
	for band: Array in [[4.3, 2.12], [5.5, 2.45], [6.7, 2.12]]:
		var ring: MeshInstance3D = Kit.mesh(core_root, hoop, iron, Vector3(0.0, band[0], 0.0))
		ring.scale = Vector3.ONE * float(band[1])
	for shell: ShaderMaterial in shells:
		shell.set_shader_parameter(&"emissive_enabled", true)
		shell.set_shader_parameter(&"emissive_color", RED)
		shell.set_shader_parameter(&"emissive_energy", 0.0)


func _show(time: float, _step: float) -> void:
	var since: float = time - BEAT_S
	# A short draw inward, then the beat, then a long burn down.
	var draw: float = smoothstep(0.2, BEAT_S - 0.05, time) if since < 0.0 else 0.0
	var hit: float = 0.0 if since < 0.0 else minf(1.0, since / 0.06) * (0.45 + 0.55 * exp(-since * 1.7))
	core_root.scale = Vector3.ONE * (1.0 - 0.05 * draw + 0.16 * hit * hit)
	var colour: Color = DEAD.lerp(RED, clampf(hit * 1.3 + draw * 0.15, 0.0, 1.0))
	heart_glow.albedo_color = colour.lerp(Color("ff7a30"), clampf(hit * 1.4 - 0.3, 0.0, 1.0))
	heart_glow.emission = heart_glow.albedo_color
	heart_glow.emission_energy_multiplier = 0.5 + 2.2 * hit
	for shell: ShaderMaterial in shells:
		shell.set_shader_parameter(&"emissive_energy", 0.06 * hit)
	vein_glow.albedo_color = colour
	vein_glow.emission = colour
	vein_glow.emission_energy_multiplier = 0.2 + 2.2 * hit
	heart_ball.scale = Vector3.ONE * (0.82 - 0.1 * draw + 0.24 * hit)
	climb(2.0)
	key_sun.light_color = RED.lerp(Color("ffc0a0"), clampf(hit, 0.0, 0.7))
	key_sun.light_energy = 0.18 * (1.0 - draw * 0.8) + 1.5 * hit
	rim_sun.light_color = RED
	rim_sun.light_energy = 0.25 + 1.6 * hit
	_core_light.light_energy = 0.25 + 7.0 * hit
	_key.light_energy = 0.7 * (1.0 - draw * 0.7) + 1.2 * hit
	for light: OmniLight3D in _wall:
		light.light_energy = 0.15 + 3.0 * (0.0 if since < 0.12 else exp(-(since - 0.12) * 2.6))
	_ring.visible = since > 0.0 and since < 1.1
	var wide: float = 4.0 + 22.0 * (1.0 - exp(-maxf(0.0, since) * 2.4))
	_ring.scale = Vector3(wide, 3.0, wide)
	var shake: float = 0.0 if since < 0.0 else 0.35 * exp(-since * 6.0)
	var jolt := Vector3(sin(time * 67.0), cos(time * 49.0), 0.0) * shake
	var kick: float = 0.0 if since < 0.0 else 1.4 * exp(-since * 4.0)
	aim(Vector3(-2.0, 7.6, 15.5 - time * 0.7 + kick) + jolt, Vector3(0.0, 6.2, 0.0) + jolt * 0.5, 58.0)
