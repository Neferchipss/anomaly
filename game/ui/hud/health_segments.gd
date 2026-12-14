class_name HealthSegments
extends Control
## Draws the 4 health cells as upright blocks with exact partial fills.

const SEGMENT_COUNT := 4
const SEGMENT_GAP_PX := 6.0
const INK_WIDTH := 2.0

const COL_INK := Color("141012")
const COL_EMPTY := Color("4a2634")
const COL_HEALTH := Color("f4ecdf")

var _fills: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _damage_flash: float = 0.0
var _flash_color: Color = Color("ff2d3a")
var _flicker: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(fills: Array[float], _critical: bool, damage_flash: float) -> void:
	_fills = fills.duplicate()
	_damage_flash = clampf(damage_flash, 0.0, 1.0)
	queue_redraw()


func set_flash_color(color: Color) -> void:
	_flash_color = color
	queue_redraw()


func set_flicker(amount: float) -> void:
	_flicker = clampf(amount, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var seg_w: float = (w - SEGMENT_GAP_PX * float(SEGMENT_COUNT - 1)) / float(SEGMENT_COUNT)
	if seg_w <= 0.0:
		return
	var fill_col: Color = _flash_color if _damage_flash > 0.3 else COL_HEALTH
	fill_col = fill_col.darkened(_flicker)
	for i: int in range(SEGMENT_COUNT):
		var rect := Rect2(float(i) * (seg_w + SEGMENT_GAP_PX), 0.0, seg_w, h)
		draw_rect(rect, COL_EMPTY)
		var fill: float = clampf(_fills[i] if i < _fills.size() else 0.0, 0.0, 1.0)
		if fill > 0.001:
			# the cell drains downward
			draw_rect(Rect2(rect.position.x, h * (1.0 - fill), seg_w, h * fill), fill_col)
		draw_rect(rect, COL_INK, false, INK_WIDTH)
