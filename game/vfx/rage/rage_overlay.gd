class_name RageOverlay
extends CanvasLayer
## Comic-book Rage screen overlay (`res://vfx/rage/rage_overlay.tscn`).
## Reacts strictly to `Events.rage_changed`, `Events.rage_activated`, and `Events.rage_ended`
## (contract `event-bus`, #5), keeping center-screen aim unobstructed (`kb/art-bible.md`).
## All thresholds, intensities, pulse frequencies, and fade durations come from `Tune.data`.

enum State {
	OFF,
	READY,
	ACTIVE,
	DEACTIVATING,
}

const RageDashFxScript := preload("res://vfx/rage/rage_dash_fx.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
## With Reduce flashing on (#691, #1599) the ready pulse never beats faster than this.
const REDUCED_READY_PULSE_MAX_HZ: float = 1.0

const _EPSILON: float = 0.0005

var _state: State = State.OFF
var _rage_value: float = 0.0
var _rage_ratio: float = 0.0
var _is_active: bool = false

var _ready_amount: float = 0.0
var _active_amount: float = 0.0
var _burst_amount: float = 0.0
var _sim_time: float = 0.0
var _pulse_phase_ready: float = 0.0
var _pulse_phase_active: float = 0.0
## Reduce flashing (#1599): no activation burst, no active pulse, ready pulse capped at 1 Hz and the
## shader clock frozen (it drives the ink ticks and speed lines). The red frame itself stays.
var _reduce_flashing: bool = false

@onready var _root: Control = %Root
@onready var _effect_rect: ColorRect = %EffectRect


func _ready() -> void:
	_ensure_mouse_ignore()
	_connect_events()
	_connect_settings()
	_connect_scene_changed()
	_sync_tuning_uniforms()
	_apply_shader_state()
	set_process(false)
	# the Rage dash look rides along, so it is in every level the overlay is (#1151)
	var dash_fx: Node = RageDashFxScript.new()
	dash_fx.name = "RageDashFx"
	add_child(dash_fx)


func _exit_tree() -> void:
	_disconnect_events()
	var s: Settings = SettingsScript._shared
	if s != null and s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.disconnect(_on_settings_changed)
	var tree: SceneTree = get_tree()
	if tree != null and tree.scene_changed.is_connected(reset):
		tree.scene_changed.disconnect(reset)


func _process(delta: float) -> void:
	step(delta)


## Advances the overlay envelope deterministically by `delta` seconds (also used by headless tests).
func step(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if not _reduce_flashing:
		_sim_time += dt

	var ready_hz: float = _tune_float(&"rage_overlay_ready_pulse_hz", 1.9)
	if _reduce_flashing:
		ready_hz = minf(ready_hz, REDUCED_READY_PULSE_MAX_HZ)
	var active_hz: float = _tune_float(&"rage_overlay_active_pulse_hz", 3.6)
	_pulse_phase_ready = fmod(_pulse_phase_ready + dt * TAU * ready_hz, TAU)
	_pulse_phase_active = fmod(_pulse_phase_active + dt * TAU * active_hz, TAU)

	var target_ready: float = _compute_target_ready_amount()
	var ready_smooth_s: float = maxf(_tune_float(&"rage_overlay_ready_smooth_s", 0.14), 0.001)
	var ready_rate: float = maxf(_tune_float(&"rage_overlay_ready_intensity", 0.38), 0.1) / ready_smooth_s
	_ready_amount = move_toward(_ready_amount, target_ready, ready_rate * dt)

	var target_active: float = _tune_float(&"rage_overlay_active_intensity", 1.0) if _is_active else 0.0
	var active_fade_s: float = (
		maxf(_tune_float(&"rage_overlay_activate_fade_s", 0.06), 0.001)
		if _is_active
		else maxf(_tune_float(&"rage_overlay_deactivate_fade_s", 0.22), 0.001)
	)
	var active_rate: float = maxf(_tune_float(&"rage_overlay_active_intensity", 1.0), 0.1) / active_fade_s
	_active_amount = move_toward(_active_amount, target_active, active_rate * dt)

	var burst_decay_s: float = maxf(_tune_float(&"rage_overlay_burst_decay_s", 0.24), 0.001)
	var burst_rate: float = maxf(_tune_float(&"rage_overlay_burst_intensity", 0.85), 0.1) / burst_decay_s
	if not _is_active:
		burst_rate *= 2.0
	_burst_amount = move_toward(_burst_amount, 0.0, burst_rate * dt)

	_update_state()
	_sync_tuning_uniforms()
	_apply_shader_state()

	if _is_idle(target_ready):
		set_process(false)


func get_state() -> State:
	return _state


## Drops every Rage look at once: no fade, nothing drawn, back to OFF (#1552).
## The overlay lives in the `CombatFx` autoload, so it outlives the level and its player;
## a freed or new player sends no `rage_ended`, and a new level's meter starts at 0 without a `rage_changed`.
func reset() -> void:
	_is_active = false
	_rage_value = 0.0
	_rage_ratio = 0.0
	_ready_amount = 0.0
	_active_amount = 0.0
	_burst_amount = 0.0
	_pulse_phase_ready = 0.0
	_pulse_phase_active = 0.0
	_state = State.OFF
	_apply_shader_state()
	set_process(false)


func get_rage_value() -> float:
	return _rage_value


func get_rage_ratio() -> float:
	return _rage_ratio


func is_rage_active() -> bool:
	return _is_active


func get_ready_amount() -> float:
	return _ready_amount


func get_active_amount() -> float:
	return _active_amount


func get_burst_amount() -> float:
	return _burst_amount


func is_reducing_flashing() -> bool:
	return _reduce_flashing


func is_overlay_visible() -> bool:
	return _effect_rect != null and _effect_rect.visible


func _connect_events() -> void:
	if Events == null:
		return
	if not Events.rage_changed.is_connected(_on_rage_changed):
		Events.rage_changed.connect(_on_rage_changed)
	if not Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.connect(_on_rage_activated)
	if not Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.connect(_on_rage_ended)


## Leaving a level (death restart, next level, title, Restart Level) swaps the current scene (#1552).
func _connect_scene_changed() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and not tree.scene_changed.is_connected(reset):
		tree.scene_changed.connect(reset)


func _disconnect_events() -> void:
	if Events == null:
		return
	if Events.rage_changed.is_connected(_on_rage_changed):
		Events.rage_changed.disconnect(_on_rage_changed)
	if Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.disconnect(_on_rage_activated)
	if Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.disconnect(_on_rage_ended)


func _ensure_mouse_ignore() -> void:
	if _root != null:
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _effect_rect != null:
		_effect_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _compute_rage_ratio(value: float) -> float:
	var max_rage: float = _resolve_max_rage()
	return clampf(value / max_rage, 0.0, 1.0)


func _resolve_max_rage() -> float:
	if Tune != null and Tune.data != null:
		var shared_max: Variant = Tune.data.get("rage_max")
		if shared_max != null and float(shared_max) > 0.0:
			return float(shared_max)
	return maxf(_tune_float(&"rage_overlay_full_value", 100.0), 1.0)


func _compute_target_ready_amount() -> float:
	if _is_active:
		return 0.0
	var threshold: float = clampf(_tune_float(&"rage_overlay_ready_threshold", 0.75), 0.0, 0.999)
	if _rage_ratio < threshold:
		return 0.0
	var ramp: float = clampf((_rage_ratio - threshold) / (1.0 - threshold), 0.0, 1.0)
	return ramp * _tune_float(&"rage_overlay_ready_intensity", 0.38)


func _update_state() -> void:
	if _is_active:
		_state = State.ACTIVE
	elif _active_amount > _EPSILON or _burst_amount > _EPSILON:
		_state = State.DEACTIVATING
	elif _compute_target_ready_amount() > _EPSILON or _ready_amount > _EPSILON:
		_state = State.READY
	else:
		_state = State.OFF


func _is_idle(target_ready: float) -> bool:
	return (
		not _is_active
		and target_ready <= _EPSILON
		and _ready_amount <= _EPSILON
		and _active_amount <= _EPSILON
		and _burst_amount <= _EPSILON
	)


func _sync_tuning_uniforms() -> void:
	var mat: ShaderMaterial = _get_shader_material()
	if mat == null:
		return
	mat.set_shader_parameter(&"safe_radius", _tune_float(&"rage_overlay_safe_radius", 0.62))
	mat.set_shader_parameter(&"ready_pulse_amp", _tune_float(&"rage_overlay_ready_pulse_amp", 0.30))
	mat.set_shader_parameter(&"active_pulse_amp",
		0.0 if _reduce_flashing else _tune_float(&"rage_overlay_active_pulse_amp", 0.14))
	mat.set_shader_parameter(&"speedline_intensity", _tune_float(&"rage_overlay_speedline_intensity", 0.95))
	mat.set_shader_parameter(&"speedline_cadence_hz", _tune_float(&"rage_overlay_speedline_cadence_hz", 15.0))
	mat.set_shader_parameter(&"ink_strength", _tune_float(&"rage_overlay_ink_strength", 0.88))
	mat.set_shader_parameter(&"red_strength", _tune_float(&"rage_overlay_red_strength", 0.95))


func _apply_shader_state() -> void:
	if _effect_rect == null:
		return
	var has_visual: bool = (
		_ready_amount > _EPSILON
		or _active_amount > _EPSILON
		or _burst_amount > _EPSILON
	)
	_effect_rect.visible = has_visual
	var mat: ShaderMaterial = _get_shader_material()
	if mat == null:
		return
	mat.set_shader_parameter(&"ready_amount", _ready_amount)
	mat.set_shader_parameter(&"active_amount", _active_amount)
	mat.set_shader_parameter(&"burst_amount", _burst_amount)
	mat.set_shader_parameter(&"sim_time", _sim_time)
	mat.set_shader_parameter(&"pulse_phase_ready", _pulse_phase_ready)
	mat.set_shader_parameter(&"pulse_phase_active", _pulse_phase_active)


func _get_shader_material() -> ShaderMaterial:
	if _effect_rect == null:
		return null
	return _effect_rect.material as ShaderMaterial


func _tune_float(field: StringName, fallback: float) -> float:
	if Tune != null and Tune.data != null:
		var val: Variant = Tune.data.get(field)
		if val != null:
			return float(val)
	return fallback


func _wake_and_refresh() -> void:
	_update_state()
	_sync_tuning_uniforms()
	_apply_shader_state()
	if not _is_idle(_compute_target_ready_amount()):
		set_process(true)


func _on_rage_changed(value: float) -> void:
	_rage_value = maxf(value, 0.0)
	_rage_ratio = _compute_rage_ratio(_rage_value)
	_wake_and_refresh()


func _on_rage_activated() -> void:
	_is_active = true
	_burst_amount = 0.0 if _reduce_flashing else _tune_float(&"rage_overlay_burst_intensity", 0.85)
	_pulse_phase_active = 0.0
	_wake_and_refresh()


func _on_rage_ended() -> void:
	_is_active = false
	_wake_and_refresh()


func _connect_settings() -> void:
	var s: Settings = SettingsScript.shared()
	_reduce_flashing = s.get_value(&"reduce_flashing") == true
	if not s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.connect(_on_settings_changed)


func _on_settings_changed(key: StringName) -> void:
	if key != &"reduce_flashing":
		return
	_reduce_flashing = SettingsScript.shared().get_value(&"reduce_flashing") == true
	if _reduce_flashing:
		_burst_amount = 0.0
	_wake_and_refresh()
