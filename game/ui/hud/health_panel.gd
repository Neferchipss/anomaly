class_name HealthPanel
extends PanelContainer
## Bottom-left comic-book health panel: 4 segments of 25 HP with partial fill and red damage flash.
## Driven only by Events.player_health_changed and Events.player_damaged (wired by hud.gd).

const SEGMENT_COUNT := 4
const DAMAGE_FLASH_DURATION_S := 0.35
const COL_TEXT := Color("f4ecdf")
const COL_CRITICAL := Color("d96743")
const COL_BORDER_NORMAL := Color("b8265a")
const COL_BORDER_FLASH := Color("ff2d3a")
const COL_BG_NORMAL := Color("3a0c20f0")
const COL_BG_FLASH := Color("6e1222f5")

var _health: float = 100.0
var _max_health: float = 100.0
var _segment_fills: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _damage_flash_alpha: float = 0.0
var _panel_style: StyleBoxFlat

@onready var _value_label: Label = %HealthValueLabel
@onready var _segments: Control = %HealthSegments


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBox = get_theme_stylebox("panel")
	if style is StyleBoxFlat:
		_panel_style = (style as StyleBoxFlat).duplicate() as StyleBoxFlat
		add_theme_stylebox_override("panel", _panel_style)
	set_process(false)
	_recompute_segments()
	_refresh()


func _process(delta: float) -> void:
	if _damage_flash_alpha <= 0.0:
		set_process(false)
		return
	_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta / DAMAGE_FLASH_DURATION_S)
	_refresh()
	if _damage_flash_alpha <= 0.0:
		set_process(false)


func set_health(health: float, max_health: float) -> void:
	_max_health = maxf(0.0, max_health)
	_health = clampf(health, 0.0, _max_health) if _max_health > 0.0 else 0.0
	_recompute_segments()
	_refresh()


func trigger_damage_flash() -> void:
	_damage_flash_alpha = 1.0
	set_process(true)
	_refresh()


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
	return _damage_flash_alpha > 0.0


func get_damage_flash_alpha() -> float:
	return _damage_flash_alpha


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
		_value_label.modulate = base_col.lerp(COL_BORDER_FLASH, _damage_flash_alpha * 0.65)
	if _panel_style != null:
		_panel_style.border_color = COL_BORDER_NORMAL.lerp(COL_BORDER_FLASH, _damage_flash_alpha)
		_panel_style.bg_color = COL_BG_NORMAL.lerp(COL_BG_FLASH, _damage_flash_alpha)
	if _segments != null and _segments.has_method("set_state"):
		_segments.call("set_state", _segment_fills, critical, _damage_flash_alpha)
