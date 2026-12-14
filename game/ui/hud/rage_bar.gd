class_name RageBar
extends HBoxContainer
## The Rage weld seam under the health plate, with the "RAGE" plate beside it: the only HUD part
## that glows. Ready prompt from the InputMap, active state.
## Driven only by Events.rage_changed, Events.rage_activated, and Events.rage_ended (wired by hud.gd).

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const ProgressScript := preload("res://player/progress.gd")
const SettingsScript := preload("res://ui/options/settings.gd")

enum State { CHARGING, READY, ACTIVE }

const MAX_RAGE := 100.0
const SEGMENT_COUNT := 4
const RAGE_ACTION := &"rage"
const READY_FLASH_HZ := 3.0
const REDUCED_READY_PULSE_HZ := 1.0
const ACTIVE_PULSE_HZ := 2.0
const REDUCED_ACTIVE_PULSE_HZ := 1.0
const REDUCED_FLASH_MAX := 0.5
## Last seconds of Rage: the bar flashes bone-white / red at this rate (#741).
const ENDING_FLASH_HZ := 4.0
const REDUCED_ENDING_FLASH_HZ := 1.0
const COL_ICON_LIT := Color("f4ecdf")
const COL_ICON_SPENT := Color("5a5557")

const COL_HOT := Color("f4ecdf")
## Until Rage has been used once, a full bar also beats in size, prompt and all (#2299).
const FIRST_HINT := &"rage_used"
const BEAT_HZ := 1.6
const BEAT_GROW := 0.14
const REDUCED_BEAT_GROW := 0.05

## Replaceable for tests; defaults to the shared save.
var progress: ProgressScript
var _beating: bool = false

var _rage: float = 0.0
var _gamepad: bool = false
var _state: State = State.CHARGING
var _segment_fills: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _flash_time: float = 0.0
var _flash_amount: float = 0.0
var _reduce_flashing: bool = false
var _ending: bool = false
var _shot_lit: bool = true
var _gun: Node = null
var _burst_lit: bool = true
var _ready_plate: HudPlate
var _active_plate: HudPlate

@onready var _ready_panel: PanelContainer = %ReadyPromptPanel
@onready var _ready_label: Label = %ReadyPromptLabel
@onready var _active_panel: PanelContainer = %ActivePromptPanel
@onready var _frame_panel: PanelContainer = %RageFrame
@onready var _segments: Control = %RageSegments
@onready var _value_label: Label = %RageValueLabel
@onready var _shot_icon: Label = %ShotIcon
@onready var _burst_icon: Label = %BurstIcon


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudPlate.behind(_frame_panel, &"steel", Vector4(10, 6, 10, 6), false, 9).visible = false
	_ready_plate = HudPlate.behind(_ready_panel, &"powered", Vector4(20, 4, 20, 4), false, 5)
	_ready_plate.glow = true
	_active_plate = HudPlate.behind(_active_panel, &"powered", Vector4(20, 4, 20, 4), false, 5)
	_active_plate.glow = true
	var s := SettingsScript.shared()
	_reduce_flashing = s.get_value(&"reduce_flashing") == true
	if not s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.connect(_on_settings_changed)
	set_process(false)
	Events.rage_ending_soon.connect(_on_rage_ending_soon)
	Events.rage_shot_spent.connect(_set_shot_lit.bind(false))
	Events.rage_burst_spent.connect(_set_burst_lit.bind(false))
	_recompute_segments()
	refresh_key_prompt()
	_refresh()


func _exit_tree() -> void:
	if Events.rage_ending_soon.is_connected(_on_rage_ending_soon):
		Events.rage_ending_soon.disconnect(_on_rage_ending_soon)
	var s := SettingsScript._shared
	if s != null and s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.disconnect(_on_settings_changed)


func _process(delta: float) -> void:
	_poll_shot_ready()
	_beat()
	if _state == State.CHARGING:
		_flash_amount = 0.0
		set_process(false)
		_refresh()
		return
	_flash_time += delta
	if _state == State.READY:
		if _reduce_flashing:
			# Smooth 0.5 s fade-in and 0.5 s fade-out (>= 0.3 s each), peaking at half opacity.
			_flash_amount = REDUCED_FLASH_MAX * (0.5 - 0.5 * cos(_flash_time * TAU * REDUCED_READY_PULSE_HZ))
		else:
			# Crisp comic-book on/off-beat pulse so full Rage catches peripheral vision.
			var wave: float = 0.5 + 0.5 * sin(_flash_time * TAU * READY_FLASH_HZ)
			_flash_amount = 1.0 if wave >= 0.5 else 0.15
	elif _ending:
		if _reduce_flashing:
			_flash_amount = REDUCED_FLASH_MAX * (0.5 - 0.5 * cos(_flash_time * TAU * REDUCED_ENDING_FLASH_HZ))
		else:
			_flash_amount = 1.0 if fmod(_flash_time * ENDING_FLASH_HZ, 1.0) < 0.5 else 0.0
	else:
		if _reduce_flashing:
			_flash_amount = REDUCED_FLASH_MAX * (0.5 - 0.5 * cos(_flash_time * TAU * REDUCED_ACTIVE_PULSE_HZ))
		else:
			_flash_amount = 0.5 + 0.5 * sin(_flash_time * TAU * ACTIVE_PULSE_HZ)
	_refresh()


func set_rage(value: float) -> void:
	_rage = clampf(value, 0.0, MAX_RAGE)
	_recompute_segments()
	if _state != State.ACTIVE:
		var next_state: State = State.READY if _rage >= MAX_RAGE - 0.001 else State.CHARGING
		if next_state != _state:
			_set_state(next_state)
		elif _state == State.READY:
			refresh_key_prompt()
	_refresh()


func set_active(active: bool) -> void:
	_ending = false
	if active:
		_set_state(State.ACTIVE)
		_set_shot_lit(true)
		_set_burst_lit(true)
	else:
		var next_state: State = State.READY if _rage >= MAX_RAGE - 0.001 else State.CHARGING
		_set_state(next_state)
	_refresh()


## True while the last seconds flash (between `rage_ending_soon` and the end).
func is_ending() -> bool:
	return _ending


func is_shot_lit() -> bool:
	return _shot_lit


func is_burst_lit() -> bool:
	return _burst_lit


func _on_rage_ending_soon() -> void:
	if _state != State.ACTIVE:
		return
	_ending = true
	_flash_time = 0.0
	set_process(true)


## Second Round reloads the shot without an event: ask the gun while Rage is on.
func _poll_shot_ready() -> void:
	if _state != State.ACTIVE or _shot_lit or not is_inside_tree():
		return
	if not is_instance_valid(_gun):
		var found: Array[Node] = get_tree().root.find_children("MultiF", "", true, false)
		_gun = found[0] if not found.is_empty() else null
	if _gun != null and _gun.has_method(&"is_rage_shot_ready") and _gun.call(&"is_rage_shot_ready"):
		_set_shot_lit(true)


func _set_shot_lit(lit: bool) -> void:
	_shot_lit = lit
	_refresh()


func _set_burst_lit(lit: bool) -> void:
	_burst_lit = lit
	_refresh()


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	refresh_key_prompt()


func refresh_key_prompt() -> void:
	if _ready_label == null:
		return
	var key_text: String = InputGlyphsScript.get_action_label(RAGE_ACTION, _gamepad)
	_ready_label.text = "RAGE READY — %s" % key_text


func get_rage() -> float:
	return _rage


func get_segment_fills() -> Array[float]:
	return _segment_fills.duplicate()


func is_ready() -> bool:
	return _state == State.READY


func is_active() -> bool:
	return _state == State.ACTIVE


func is_flashing() -> bool:
	return _state == State.READY or _state == State.ACTIVE


func is_ready_prompt_visible() -> bool:
	return _ready_panel != null and _ready_panel.visible


func is_active_prompt_visible() -> bool:
	return _active_panel != null and _active_panel.visible


func get_ready_prompt_text() -> String:
	return _ready_label.text if _ready_label != null else ""


func get_flash_amount() -> float:
	return _flash_amount


func _on_settings_changed(key: StringName) -> void:
	if key != &"reduce_flashing":
		return
	_reduce_flashing = SettingsScript.shared().get_value(&"reduce_flashing") == true
	if _reduce_flashing and _flash_amount > REDUCED_FLASH_MAX:
		_flash_amount = REDUCED_FLASH_MAX
	_refresh()


func _set_state(next_state: State) -> void:
	_state = next_state
	_flash_time = 0.0
	if _state == State.READY:
		refresh_key_prompt()
		_flash_amount = 0.0 if _reduce_flashing else 1.0
		set_process(true)
	elif _state == State.ACTIVE:
		_flash_amount = 0.0 if _reduce_flashing else 0.8
		set_process(true)
	else:
		_flash_amount = 0.0
		set_process(false)
	_beating = _state == State.READY and not _save().has_shown_hint(FIRST_HINT)
	if _state == State.ACTIVE:
		_save().mark_hint_shown(FIRST_HINT)
	_beat()


## True while the bar asks for attention by size as well as light: the first full bar of a save.
func is_beating() -> bool:
	return _beating


## Grows from the bottom left corner, so the bar never leaves the screen.
func _beat() -> void:
	var grow: float = 0.0
	if _beating:
		var wave: float = 0.5 - 0.5 * cos(_flash_time * TAU * (REDUCED_READY_PULSE_HZ if _reduce_flashing else BEAT_HZ))
		grow = wave * (REDUCED_BEAT_GROW if _reduce_flashing else BEAT_GROW)
	pivot_offset = Vector2(0.0, size.y)
	scale = Vector2.ONE * (1.0 + grow)


func _save() -> ProgressScript:
	return progress if progress != null else ProgressScript.shared()


func _recompute_segments() -> void:
	_segment_fills.resize(SEGMENT_COUNT)
	var seg_size: float = MAX_RAGE / float(SEGMENT_COUNT)
	for i: int in range(SEGMENT_COUNT):
		_segment_fills[i] = clampf((_rage - float(i) * seg_size) / seg_size, 0.0, 1.0)


func _refresh() -> void:
	if _ready_panel != null:
		_ready_panel.visible = (_state == State.READY)
	if _active_panel != null:
		_active_panel.visible = (_state == State.ACTIVE)
	if _shot_icon != null:
		_shot_icon.visible = _state == State.ACTIVE
		_shot_icon.modulate = COL_ICON_LIT if _shot_lit else COL_ICON_SPENT
	if _burst_icon != null:
		_burst_icon.visible = _state == State.ACTIVE
		_burst_icon.modulate = COL_ICON_LIT if _burst_lit else COL_ICON_SPENT
	if _value_label != null:
		_value_label.text = "%d%%" % int(roundf(_rage))
	if _ready_plate != null and _state == State.READY:
		_ready_plate.self_modulate = Color.WHITE.lerp(COL_HOT, _flash_amount * 0.45)
	if _active_plate != null and _state == State.ACTIVE:
		_active_plate.self_modulate = Color.WHITE.lerp(COL_HOT, _flash_amount * 0.3)
	if _segments != null and _segments.has_method("set_state"):
		_segments.call("set_state", _segment_fills, _flash_amount, _state == State.ACTIVE, _rage >= 50.0)
