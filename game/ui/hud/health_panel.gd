class_name HealthPanel
extends PanelContainer
## Bottom-left health plate (Deadpump kit): the number and 4 cells of 25 HP with partial fill and a
## damage flash. Below 25 % it grows, its cells flicker and a "LOW HEALTH" plate shows, with no red.
## Driven only by Events.player_health_changed and Events.player_damaged (wired by hud.gd).

const SettingsScript := preload("res://ui/options/settings.gd")

const SEGMENT_COUNT := 4
const DAMAGE_FLASH_DURATION_S := 0.35
const REDUCED_FLASH_FADE_IN_S := 0.35
const REDUCED_FLASH_FADE_OUT_S := 0.35
const REDUCED_FLASH_MAX_ALPHA := 0.5
const COL_TEXT := Color("f4ecdf")
const COL_CRITICAL := Color("f4ecdf")
const COL_FLASH := Color("ff2d3a")
## Flash colour while Rage is up or health is low (red would not read, and low health has no red).
const COL_FLASH_CREAM := Color("f4ecd8")
const LOW_SCALE := 1.18
const FLICKER_HZ := 5.0
const REDUCED_FLICKER_HZ := 1.0

var _health: float = 100.0
var _max_health: float = 100.0
var _segment_fills: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _damage_flash_alpha: float = 0.0
var _damage_fading_in: bool = false
var _reduce_flashing: bool = false
var _rage_active: bool = false
var _low: bool = false
var _flicker_time: float = 0.0
var _plate: HudPlate
var _low_plate: PlateLabel

@onready var _value_label: Label = %HealthValueLabel
@onready var _segments: Control = %HealthSegments
## One wide segment, drawn instead of the four while the cap is one segment (Paper Skin).
var _solo: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = HudPlate.behind(self, &"steel", Vector4(28, 12, 28, 12), true, 3)
	_low_plate = PlateLabel.new()
	_low_plate.kind = "enamel"
	_low_plate.text = "LOW HEALTH"
	_low_plate.add_theme_font_size_override(&"font_size", 17)
	_low_plate.visible = false
	add_child(_low_plate, false, Node.INTERNAL_MODE_BACK)
	var s := SettingsScript.shared()
	_reduce_flashing = s.get_value(&"reduce_flashing") == true
	if not s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.connect(_on_settings_changed)
	set_process(false)
	_solo = Control.new()
	_solo.name = "SoloSegment"
	_solo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_solo.visible = false
	_solo.draw.connect(_draw_solo)
	_segments.add_child(_solo)
	_solo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_recompute_segments()
	_refresh()


func _exit_tree() -> void:
	var s := SettingsScript._shared
	if s != null and s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.disconnect(_on_settings_changed)


func _process(delta: float) -> void:
	if _low:
		_flicker_time += delta
		_refresh()
	if _damage_fading_in:
		_damage_flash_alpha = minf(REDUCED_FLASH_MAX_ALPHA, _damage_flash_alpha + delta * (REDUCED_FLASH_MAX_ALPHA / REDUCED_FLASH_FADE_IN_S))
		if _damage_flash_alpha >= REDUCED_FLASH_MAX_ALPHA - 0.0001:
			_damage_flash_alpha = REDUCED_FLASH_MAX_ALPHA
			_damage_fading_in = false
		_refresh()
		return
	if _damage_flash_alpha <= 0.0:
		set_process(_low)
		return
	var fade_out_s: float = REDUCED_FLASH_FADE_OUT_S if _reduce_flashing else DAMAGE_FLASH_DURATION_S
	var peak: float = REDUCED_FLASH_MAX_ALPHA if _reduce_flashing else 1.0
	_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * (peak / fade_out_s))
	_refresh()
	if _damage_flash_alpha <= 0.0:
		set_process(_low)


func set_health(health: float, max_health: float) -> void:
	_max_health = maxf(0.0, max_health)
	_health = clampf(health, 0.0, _max_health) if _max_health > 0.0 else 0.0
	_recompute_segments()
	_update_low()
	_refresh()


func is_low() -> bool:
	return _low


## Same hysteresis as the low-health warning behind it, so both switch together.
func _update_low() -> void:
	var pct: float = 100.0 * _health / _max_health if _max_health > 0.0 else 0.0
	var low: bool = _low
	if _health <= 0.0 or pct > LowHealthWarning.OFF_PCT:
		low = false
	elif pct < LowHealthWarning.ON_PCT:
		low = true
	if low == _low:
		return
	_low = low
	_flicker_time = 0.0
	if _low:
		set_process(true)


func trigger_damage_flash() -> void:
	if _reduce_flashing:
		_damage_fading_in = true
		_damage_flash_alpha = minf(_damage_flash_alpha, REDUCED_FLASH_MAX_ALPHA)
	else:
		_damage_fading_in = false
		_damage_flash_alpha = 1.0
	set_process(true)
	_refresh()


func set_rage_active(active: bool) -> void:
	_rage_active = active
	_refresh()


func flash_color() -> Color:
	return COL_FLASH_CREAM if _rage_active or _low else COL_FLASH


func get_health() -> float:
	return _health


func get_max_health() -> float:
	return _max_health


func get_segment_fills() -> Array[float]:
	return _segment_fills.duplicate()


func get_segment_fill(index: int) -> float:
	if index < 0 or index >= _segment_fills.size():
		return 0.0
	return _segment_fills[index]


func get_full_segment_count() -> int:
	var count: int = 0
	for f: float in _segment_fills:
		if f >= 0.999:
			count += 1
	return count


func get_partial_segment_count() -> int:
	var count: int = 0
	for f: float in _segment_fills:
		if f > 0.001 and f < 0.999:
			count += 1
	return count


func is_damage_flashing() -> bool:
	return _damage_flash_alpha > 0.0 or _damage_fading_in


func get_damage_flash_alpha() -> float:
	return _damage_flash_alpha


func _on_settings_changed(key: StringName) -> void:
	if key != &"reduce_flashing":
		return
	_reduce_flashing = SettingsScript.shared().get_value(&"reduce_flashing") == true
	if _reduce_flashing and _damage_flash_alpha > REDUCED_FLASH_MAX_ALPHA:
		_damage_flash_alpha = REDUCED_FLASH_MAX_ALPHA
		_damage_fading_in = false
	elif not _reduce_flashing and _damage_fading_in:
		_damage_fading_in = false
		_damage_flash_alpha = 1.0
	_refresh()


func _recompute_segments() -> void:
	_segment_fills.resize(SEGMENT_COUNT)
	var seg_size: float = _max_health / float(SEGMENT_COUNT) if _max_health > 0.0 else 0.0
	for i: int in range(SEGMENT_COUNT):
		if seg_size <= 0.0:
			_segment_fills[i] = 0.0
		else:
			_segment_fills[i] = clampf((_health - float(i) * seg_size) / seg_size, 0.0, 1.0)


func _refresh() -> void:
	var critical: bool = _low or (_max_health > 0.0 and _health > 0.0 and _health <= _max_health * 0.25)
	if _value_label != null:
		_value_label.text = str(int(ceilf(_health)))
		var base_col: Color = COL_CRITICAL if critical else COL_TEXT
		_value_label.modulate = base_col.lerp(flash_color(), _damage_flash_alpha * 0.65)
	if _plate != null:
		_plate.self_modulate = Color.WHITE.lerp(flash_color(), _damage_flash_alpha * 0.6)
	if _low_plate != null:
		_low_plate.visible = _low
		_low_plate.size = _low_plate.get_combined_minimum_size()
		_low_plate.position = Vector2(6.0, -_low_plate.size.y - 6.0)
	pivot_offset = Vector2(0.0, size.y)
	scale = Vector2.ONE * (LOW_SCALE if _low else 1.0)
	var solo: bool = is_one_segment()
	if _solo != null:
		_solo.visible = solo
		_solo.queue_redraw()
	if _segments != null:
		_segments.self_modulate = Color(1, 1, 1, 0) if solo else Color.WHITE
		if _segments.has_method("set_state"):
			_segments.call("set_state", _segment_fills, critical, _damage_flash_alpha)
			_segments.call("set_flash_color", flash_color())
			_segments.call("set_flicker", flicker_amount())


## 0..1 dimming of the filled cells while health is low.
func flicker_amount() -> float:
	if not _low:
		return 0.0
	var hz: float = REDUCED_FLICKER_HZ if _reduce_flashing else FLICKER_HZ
	var wave: float = 0.5 + 0.5 * sin(_flicker_time * TAU * hz)
	return wave * (0.35 if _reduce_flashing else 0.6)


## True while the cap is one segment (25 HP or less): one segment is drawn, not four.
func is_one_segment() -> bool:
	return _max_health > 0.0 and _max_health <= 25.0


func _draw_solo() -> void:
	var w: float = _solo.size.x
	var h: float = _solo.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var rect := Rect2(0.0, 0.0, w, h)
	_solo.draw_rect(rect, HealthSegments.COL_EMPTY)
	var base: Color = flash_color() if _damage_flash_alpha > 0.3 else HealthSegments.COL_HEALTH
	var fill: float = clampf(_health / _max_health, 0.0, 1.0)
	_solo.draw_rect(Rect2(0.0, 0.0, w * fill, h), base.darkened(flicker_amount()))
	_solo.draw_rect(rect, HealthSegments.COL_INK, false, HealthSegments.INK_WIDTH)
