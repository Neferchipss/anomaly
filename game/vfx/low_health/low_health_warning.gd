class_name LowHealthWarning
extends CanvasLayer
## Low-health warning (#692): under 25% health a red comic-ink vignette pulses at ~1.2 Hz and a
## heartbeat thumps on the SFX bus. Both fade out over 0.5 s once health is back above 35%
## (hysteresis), and stop on `Events.player_died`. The pulse strength follows
## `Tune.data.impact_feel_intensity`; the heartbeat does not. The Options `reduce_flashing` setting
## slows the pulse to 1 Hz and halves its depth. The pulse peaks on the thump.
## `Tune.data` has no `low_health_*` fields, so the thresholds are constants here (25 / 35 %).

const HeartbeatScript := preload("res://audio/player/low_health_heartbeat.gd")
const SettingsScript := preload("res://ui/options/settings.gd")

const ON_PCT := 25.0
const OFF_PCT := 35.0
const PULSE_HZ := 1.2
const FADE_S := 0.5
const REDUCED_PULSE_HZ := 1.0
const REDUCED_PULSE_SCALE := 0.5

## Set false to drive `step()` from tests instead of `_process`.
var auto_step: bool = true

var _on: bool = false
var _amount: float = 0.0
var _phase: float = 0.0
var _pulse: float = 0.0
var _beat_due: bool = false

var _heartbeat: Node
var _rect: ColorRect
var _mat: ShaderMaterial


## Built in `_init` so it works the moment it is created (headless tests add nodes before `_ready`).
func _init() -> void:
	layer = 0 # below the HUD
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://vfx/low_health/low_health_vignette.gdshader")
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)
	_heartbeat = HeartbeatScript.new()
	add_child(_heartbeat)
	Events.player_health_changed.connect(_on_health_changed)
	Events.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if Events.player_health_changed.is_connected(_on_health_changed):
		Events.player_health_changed.disconnect(_on_health_changed)
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


func is_on() -> bool:
	return _on


## 0..1 fade level (1 = fully shown).
func get_amount() -> float:
	return _amount


## Current pulse strength 0..1 after the `impact_feel` scale (0 when the option is off).
func get_pulse_amplitude() -> float:
	return _pulse


func get_heartbeat() -> Node:
	return _heartbeat


func _on_health_changed(health: float, max_health: float) -> void:
	var pct: float = 100.0 * health / maxf(max_health, 0.001)
	if health <= 0.0:
		_set_on(false)
	elif not _on and pct < ON_PCT:
		_set_on(true)
	elif _on and pct > OFF_PCT:
		_set_on(false)


func _on_player_died() -> void:
	_set_on(false)
	_amount = 0.0
	_heartbeat.stop()
	_apply()


func _set_on(value: bool) -> void:
	if value == _on:
		return
	_on = value
	if _on:
		_phase = 0.0
		_beat_due = true


func step(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	var hz: float = REDUCED_PULSE_HZ if _reduce_flashing() else PULSE_HZ
	_amount = move_toward(_amount, 1.0 if _on else 0.0, dt / FADE_S)
	if _on:
		_phase += dt * hz
		if _phase >= 1.0:
			_phase = fmod(_phase, 1.0)
			_beat_due = true
	elif _amount > 0.0:
		_phase = fmod(_phase + dt * hz, 1.0)
	if _beat_due and _on:
		_beat_due = false
		_heartbeat.beat(_amount)
	_apply()


func _reduce_flashing() -> bool:
	return SettingsScript.shared().get_value(&"reduce_flashing") == true


func _apply() -> void:
	var intensity: float = clampf(Tune.data.impact_feel_intensity, 0.0, 1.0)
	if _reduce_flashing():
		intensity *= REDUCED_PULSE_SCALE
	var wave: float = 0.5 + 0.5 * cos(_phase * TAU)
	_pulse = wave * intensity
	_rect.visible = _amount > 0.0
	_mat.set_shader_parameter("amount", _amount)
	_mat.set_shader_parameter("pulse", _pulse)
