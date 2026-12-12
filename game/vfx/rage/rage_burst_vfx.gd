class_name RageBurstVfx
extends Node3D
## Rage Burst shockwave (#1150): an inked ring with a dust skirt, ink-splat floor cracks and one comic
## "BOOM" word. Spawned by `RageOverlay` from `Events.rage_burst(position, radius)`, sized to the real
## radius. Frees itself after `LIFE_S`. Drive it by hand with `step(dt)` (tests, frozen proof frames).
## `reduce_flashing` (Options) drops the word and keeps the ring.

const SHADER := preload("res://shaders/vfx/spatial_vfx_rage_burst.gdshader")
const SettingsScript := preload("res://ui/options/settings.gd")

const GROUP := &"rage_burst_vfx"
const RING_S := 0.45
const CRACKS_S := 1.1
const WORD_S := 0.3
const LIFE_S := 1.1
## The ring's last pixel sits at 0.92 of the quad's half-width.
const RING_EDGE := 0.92
## The Burst's centre is chest height; the floor is this far below it.
const FLOOR_DROP_M := 0.94
const INK := Color("#141012")
const RAGE_RED := Color("#ff2d3a")

var radius_m: float = 0.0
var age_s: float = 0.0
var word: Label3D = null
var _layers: Array[Dictionary] = []
var _running: bool = false
var _first_frame: bool = true


func _ready() -> void:
	add_to_group(GROUP)


func is_running() -> bool:
	return _running


## Builds the layers for `radius` and starts. Call after the node is in the tree and placed.
func play(radius: float) -> void:
	radius_m = maxf(radius, 0.5)
	age_s = 0.0
	_first_frame = true
	_clear()
	var size: float = radius_m * 2.0 / RING_EDGE
	_add_flat(0, size, RING_S, 0.31)
	_add_flat(1, size, CRACKS_S, 1.7)
	if SettingsScript.shared().get_value(&"reduce_flashing") != true:
		_add_word()
	_running = true
	_apply(0.0)


## Advances the effect by `dt` seconds and frees it when finished.
func step(dt: float) -> void:
	if not _running:
		return
	age_s += dt
	_apply(age_s)
	if age_s >= LIFE_S:
		_running = false
		queue_free()


func _process(delta: float) -> void:
	if not _running:
		return
	# frame 0 always renders at full strength, even after a hitch
	if _first_frame:
		_first_frame = false
		step(0.0)
		return
	step(delta)


func _clear() -> void:
	for layer: Dictionary in _layers:
		(layer["mi"] as Node).queue_free()
	_layers.clear()
	if word != null:
		word.queue_free()
		word = null


func _add_flat(shape: int, size: float, dur: float, seed_value: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("shape", shape)
	mat.set_shader_parameter("seed", seed_value)
	var mi := MeshInstance3D.new()
	mi.name = "Ring" if shape == 0 else "Cracks"
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	add_child(mi)
	var lift: float = 0.07 + 0.01 * float(shape)
	mi.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled_local(Vector3(size, size, 1.0)),
			Vector3(0.0, -FLOOR_DROP_M + lift, 0.0))
	_layers.append({"mi": mi, "mat": mat, "dur": dur})


func _add_word() -> void:
	word = Label3D.new()
	word.name = "Word"
	word.text = "BOOM"
	word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	word.shaded = false
	word.double_sided = true
	word.no_depth_test = true
	word.fixed_size = false
	word.pixel_size = 0.012
	word.font_size = 120
	word.outline_size = 36
	word.modulate = RAGE_RED
	word.outline_modulate = INK
	word.render_priority = 10
	word.position = Vector3(0.0, 0.9, 0.0)
	add_child(word)


func _apply(at_s: float) -> void:
	for layer: Dictionary in _layers:
		var local_t: float = clampf(at_s / maxf(float(layer["dur"]), 0.001), 0.0, 1.0)
		(layer["mat"] as ShaderMaterial).set_shader_parameter("t", local_t)
		(layer["mi"] as MeshInstance3D).visible = at_s < float(layer["dur"])
	if word != null:
		var wt: float = at_s / WORD_S
		word.visible = wt < 1.0
		# one pop: big on frame 0, settling in 0.08 s, never flickering
		var pop: float = lerpf(1.35, 1.0, clampf(at_s / 0.08, 0.0, 1.0))
		var shrink: float = lerpf(1.0, 0.6, clampf((wt - 0.6) / 0.4, 0.0, 1.0))
		word.scale = Vector3.ONE * pop * shrink * clampf(radius_m / 8.0, 0.8, 1.4)
		word.modulate.a = 1.0 - clampf((wt - 0.7) / 0.3, 0.0, 1.0)
