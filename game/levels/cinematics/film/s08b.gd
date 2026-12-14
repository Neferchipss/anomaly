extends "res://levels/cinematics/film/s05_shot.gd"
## s08b: through the lab window, the heart dark. It beats: red bursts through the glass and runs down the
## whole ward over the beds, dims, and beats again. Red now: Nine's blood turned the Amber.

## The music's hits, seconds into the shot.
const BEATS: Array[float] = [0.1, 1.6]
const LAB := preload("res://art/cinematic/film_lab/film_lab.tscn")
const RED := Color("ff1a0e")
const COLD := Color(0.36, 0.52, 0.62)
## The window wall, and how fast the light runs from it down the ward.
const WINDOW_Z := -33.0
const WAVE_MPS := 34.0
const WAVE_Z: Array[float] = [-31.0, -28.0, -25.0, -22.0, -19.0, -16.0, -13.0]

var _lab: Node3D
var _wave: Array[OmniLight3D] = []


func _build() -> void:
	_lab = LAB.instantiate() as Node3D
	add_child(_lab)
	# A shot has one camera: the set's three go.
	for mark: String in ["CamBed", "CamRow", "CamWindow"]:
		_lab.get_node(NodePath(mark)).free()
	# The set's own clock would beat it amber; the shot drives every light itself.
	_lab.set_process(false)
	# Screen-space occlusion costs frames and cannot be seen in this much dark.
	var world := _lab.get_node(^"Environment") as WorldEnvironment
	world.environment = world.environment.duplicate() as Environment
	world.environment.ssao_enabled = false
	# The near bed's lamp is behind the lens here: its shadow map is wasted.
	(_lab.get_node(^"Lamp") as Node3D).visible = false
	for i: int in WAVE_Z.size():
		var at := Vector3(1.6 if i % 2 == 0 else -1.6, 2.5, WAVE_Z[i])
		_wave.append(Kit.omni(self, at, RED, 0.0, 6.0))


## A beat `since` seconds old: a hard hit, then a burn down.
func _hit(since: float) -> float:
	if since < 0.0:
		return 0.0
	return minf(1.0, since / 0.05) * exp(-maxf(0.0, since - 0.05) * 1.8)


func _show(time: float, _step: float) -> void:
	var glow: float = 0.0
	for beat: float in BEATS:
		glow = maxf(glow, _hit(time - beat))
	# Dead before the first beat; a red ember between them.
	if time > BEATS[0]:
		glow = maxf(glow, 0.16)
	_lab.set(&"heart_glow", glow)
	_redden(glow)
	for i: int in _wave.size():
		var lit: float = 0.0
		for beat: float in BEATS:
			lit = maxf(lit, _hit(time - beat - (WAVE_Z[i] - WINDOW_Z) / WAVE_MPS))
		_wave[i].light_energy = 4.5 * lit
	var since: float = time - BEATS[0] if time < BEATS[1] else time - BEATS[1]
	var shake: float = 0.0 if since < 0.0 else 0.09 * exp(-since * 7.0)
	var jolt := Vector3(sin(time * 67.0), cos(time * 49.0), 0.0) * shake
	var k: float = time / 3.0
	aim(Vector3(0.5, 2.35, -16.0).lerp(Vector3(0.2, 2.3, -18.5), k) + jolt, Vector3(0.0, 2.45, -41.0), 38.0)


## The set glows amber by itself: turn every glow and heart light red.
func _redden(glow: float) -> void:
	var warm: float = clampf(glow * 4.0, 0.0, 1.0)
	for mat: StandardMaterial3D in _lab.get(&"_heart_mats"):
		mat.emission = RED
		mat.emission_energy_multiplier = glow * 7.0
	var seam := _lab.get(&"_seam_mat") as StandardMaterial3D
	seam.emission = RED
	for entry: Dictionary in _lab.get(&"_heart_lights"):
		(entry["light"] as Light3D).light_color = COLD.lerp(RED, warm)
	for mat: ShaderMaterial in (_lab.get(&"_materials") as Dictionary).values():
		mat.set_shader_parameter(&"film_rim_color", COLD.lerp(RED, warm))
