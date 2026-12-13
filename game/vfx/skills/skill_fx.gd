extends Node3D
## Shared base for the four skill-tree effects (#526). Not used directly.
##
## Subclasses build their shapes in the play method with `_add_shape()`, then call `_begin()`.
## Every shape has its own delay and duration; the node frees itself when the last one ends.
## Drive it by hand with `step(dt)` (tests, frozen proof frames) or let `_process` do it.

const SHADER := preload("res://shaders/vfx/spatial_vfx_skill_fx.gdshader")
const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

const SHAPE_RING := 0
const SHAPE_STARBURST := 1
const SHAPE_LANCE := 2

const INK := Color("#141012")
const WARM_WHITE := Color("#fff4dc")

var age_s: float = 0.0
var life_s: float = 0.0
## Longest sound started so far; the node outlives it so the player is not cut off.
var sound_s: float = 0.0
var _shapes: Array[Dictionary] = []
var _light: OmniLight3D = null
var _light_peak: float = 0.0
var _light_life: float = 0.2
var _running: bool = false
var _first_frame: bool = true


func is_running() -> bool:
	return _running


## Advances the effect by `dt` seconds and frees it when finished.
func step(dt: float) -> void:
	if not _running:
		return
	age_s += dt
	_apply(age_s)
	if age_s >= maxf(life_s, sound_s):
		_running = false
		queue_free()


func _process(delta: float) -> void:
	if not _running:
		return
	# Frame 0 always renders at full strength, even after a frame hitch (lane:feel gotcha).
	if _first_frame:
		_first_frame = false
		step(0.0)
		return
	step(delta)


func _begin() -> void:
	life_s = 0.0
	for s: Dictionary in _shapes:
		life_s = maxf(life_s, float(s["delay"]) + float(s["dur"]))
	age_s = 0.0
	_first_frame = true
	_running = true
	_apply(0.0)


## Adds one shape. `kind` is a SHAPE_* constant; `size_m` is the quad's full width/height.
func _add_shape(kind: int, size_m: Vector2, xform: Transform3D, main: Color, core: Color, delay_s: float, dur_s: float, params: Dictionary = {}) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("shape", kind)
	mat.set_shader_parameter("main_color", main)
	mat.set_shader_parameter("core_color", core)
	mat.set_shader_parameter("t", 0.0)
	for key: Variant in params.keys():
		mat.set_shader_parameter(String(key), params[key])
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	add_child(mi)
	mi.transform = xform.scaled_local(Vector3(size_m.x, size_m.y, 1.0))
	mi.visible = delay_s <= 0.0
	_shapes.append({"mi": mi, "mat": mat, "delay": delay_s, "dur": dur_s})
	return mi


func _add_light(color: Color, peak_energy: float, range_m: float, life: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = range_m
	_light.shadow_enabled = false
	_light.light_energy = peak_energy
	_light_peak = peak_energy
	_light_life = life
	add_child(_light)


func _apply(at_s: float) -> void:
	for s: Dictionary in _shapes:
		var local_t: float = (at_s - float(s["delay"])) / maxf(float(s["dur"]), 0.001)
		var mi: MeshInstance3D = s["mi"]
		mi.visible = local_t >= 0.0 and local_t < 1.0
		(s["mat"] as ShaderMaterial).set_shader_parameter("t", clampf(local_t, 0.0, 1.0))
	if _light != null:
		var lt: float = clampf(at_s / maxf(_light_life, 0.001), 0.0, 1.0)
		_light.light_energy = _light_peak * (1.0 - lt) * (1.0 - lt)


func _play_sound(id: StringName, volume_db: float = -6.0, pitch_mult: float = 1.0) -> void:
	var stream: AudioStream = WorldSfx.next(id)
	if stream == null:
		return
	var pitch: float = pitch_mult * WorldSfx.pitch()
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.max_db = 0.0
	player.pitch_scale = pitch
	player.unit_size = 14.0
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	add_child(player)
	player.play()
	sound_s = maxf(sound_s, stream.get_length() / maxf(pitch, 0.01))


## A transform that lays a quad flat on the floor at `at`.
static func _flat_at(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at)
