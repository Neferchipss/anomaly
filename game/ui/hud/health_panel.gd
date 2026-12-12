class_name HealthPanel
extends PanelContainer
## Bottom-left comic-book health panel: 4 segments of 25 HP with partial fill and red damage flash.
## Driven only by Events.player_health_changed and Events.player_damaged (wired by hud.gd).

const SettingsScript := preload("res://ui/options/settings.gd")

const SEGMENT_COUNT := 4
const DAMAGE_FLASH_DURATION_S := 0.35
const REDUCED_FLASH_FADE_IN_S := 0.35
const REDUCED_FLASH_FADE_OUT_S := 0.35
const REDUCED_FLASH_MAX_ALPHA := 0.5
const COL_TEXT := Color("f4ecdf")
const COL_CRITICAL := Color("d96743")
const COL_BORDER_NORMAL := Color("b8265a")
const COL_BORDER_FLASH := Color("ff2d3a")
## Flash colour while Rage is up (red on the red Rage frame would not read).
const COL_BORDER_FLASH_RAGE := Color("f4ecd8")
const COL_BG_NORMAL := Color("3a0c20f0")
const COL_BG_FLASH := Color("6e1222f5")

var _health: float = 100.0
var _max_health: float = 100.0
var _segment_fills: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _damage_flash_alpha: float = 0.0
var _damage_fading_in: bool = false
var _reduce_flashing: bool = false
var _rage_active: bool = false
var _panel_style: StyleBoxFlat

@onready var _value_label: Label = %HealthValueLabel
@onready var _segments: Control = %HealthSegments
## One wide segment, drawn instead of the four while the cap is one segment (Paper Skin).
var _solo: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBox = get_theme_stylebox("panel")
	if style is StyleBoxFlat:
		_panel_style = (style as StyleBoxFlat).duplicate() as StyleBoxFlat
		add_theme_stylebox_override("panel", _panel_style)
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
	if _damage_fading_in:
		_damage_flash_alpha = minf(REDUCED_FLASH_MAX_ALPHA, _damage_flash_alpha + delta * (REDUCED_FLASH_MAX_ALPHA / REDUCED_FLASH_FADE_IN_S))
		if _damage_flash_alpha >= REDUCED_FLASH_MAX_ALPHA - 0.0001:
			_damage_flash_alpha = REDUCED_FLASH_MAX_ALPHA
			_damage_fading_in = false
		_refresh()
		return
	if _damage_flash_alpha <= 0.0:
		set_process(false)
		return
	var fade_out_s: float = REDUCED_FLASH_FADE_OUT_S if _reduce_flashing else DAMAGE_FLASH_DURATION_S
	var peak: float = REDUCED_FLASH_MAX_ALPHA if _reduce_flashing else 1.0
	_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * (peak / fade_out_s))
	_refresh()
	if _damage_flash_alpha <= 0.0:
		set_process(false)


func set_health(health: float, max_health: float) -> void:
	_max_health = maxf(0.0, max_health)
	_health = clampf(health, 0.0, _max_health) if _max_health > 0.0 else 0.0
	_recompute_segments()
	_refresh()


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
	return COL_BORDER_FLASH_RAGE if _rage_active else COL_BORDER_FLASH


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
	var critical: bool = _max_health > 0.0 and _health > 0.0 and _health <= _max_health * 0.25
	if _value_label != null:
		_value_label.text = str(int(ceilf(_health)))
		var base_col: Color = COL_CRITICAL if critical else COL_TEXT
		_value_label.modulate = base_col.lerp(flash_color(), _damage_flash_alpha * 0.65)
	if _panel_style != null:
		_panel_style.border_color = COL_BORDER_NORMAL.lerp(flash_color(), _damage_flash_alpha)
		_panel_style.bg_color = COL_BG_NORMAL.lerp(COL_BG_FLASH, _damage_flash_alpha)
	var solo: bool = is_one_segment()
	if _solo != null:
		_solo.visible = solo
		_solo.queue_redraw()
	if _segments != null:
		_segments.self_modulate = Color(1, 1, 1, 0) if solo else Color.WHITE
		if _segments.has_method("set_state"):
			_segments.call("set_state", _segment_fills, critical, _damage_flash_alpha)


## True while the cap is one segment (25 HP or less): one segment is drawn, not four.
func is_one_segment() -> bool:
	return _max_health > 0.0 and _max_health <= 25.0


func _draw_solo() -> void:
	var w: float = _solo.size.x
	var h: float = _solo.size.y
	var slant: float = h * HealthSegments.SLANT_RATIO
	var seg_w: float = w - slant
	if seg_w <= 0.0 or h <= 0.0:
		return
	var critical: bool = _health > 0.0 and _health <= _max_health * 0.25
	var base: Color = HealthSegments.COL_CRITICAL if critical else HealthSegments.COL_HEALTH
	var hi: Color = HealthSegments.COL_CRITICAL_HI if critical else HealthSegments.COL_HEALTH_HI
	if _damage_flash_alpha > 0.3:
		base = HealthSegments.COL_FLASH
		hi = Color("ff8089")
	var fill: float = clampf(_health / _max_health, 0.0, 1.0)
	var trough := PackedVector2Array([Vector2(slant, 0.0), Vector2(slant + seg_w, 0.0), Vector2(seg_w, h), Vector2(0.0, h)])
	_solo.draw_colored_polygon(trough, HealthSegments.COL_EMPTY)
	if fill > 0.001:
		var fw: float = seg_w * fill
		_solo.draw_colored_polygon(PackedVector2Array([Vector2(slant, 0.0), Vector2(slant + fw, 0.0), Vector2(fw, h), Vector2(0.0, h)]), base)
		var hh: float = h * 0.26
		var off: float = (h - hh) * HealthSegments.SLANT_RATIO
		_solo.draw_colored_polygon(PackedVector2Array([Vector2(slant, 0.0), Vector2(slant + fw, 0.0), Vector2(fw + off, hh), Vector2(off, hh)]), hi)
	var closed := PackedVector2Array(trough)
	closed.append(trough[0])
	_solo.draw_polyline(closed, HealthSegments.COL_INK, HealthSegments.INK_WIDTH)
