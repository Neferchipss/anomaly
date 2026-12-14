class_name RageSegments
extends Control
## The Rage seam: a welded bead (the kit's `WeldBar` look) filling in four parts, with a notch at
## the 50 % safe half.

const SEGMENT_COUNT := 4
const NOTCH_HEIGHT_PX := 8.0

const COL_INK := Color("141012")
const COL_EMPTY := Color(0.30, 0.24, 0.28)
## Reserved Rage red from kb/art-bible.md.
const COL_RAGE := Color("ff2d3a")
const COL_FLASH_BRIGHT := Color("f4ecdf")
const COL_NOTCH_IDLE := Color("6f7376")

var _fills: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _flash_amount: float = 0.0
var _active: bool = false
var _half_safe: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func set_state(fills: Array[float], flash_amount: float, active: bool, half_safe: bool) -> void:
	_fills = fills.duplicate()
	_flash_amount = clampf(flash_amount, 0.0, 1.0)
	_active = active
	_half_safe = half_safe
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var bar_h: float = size.y - NOTCH_HEIGHT_PX
	if w <= 0.0 or bar_h <= 4.0:
		return
	var total: float = 0.0
	for f: float in _fills:
		total += clampf(f, 0.0, 1.0) / float(SEGMENT_COUNT)
	var filled: float = w * total
	var color: Color = COL_RAGE.lerp(COL_FLASH_BRIGHT, _flash_amount * (0.55 if _active else 0.45))
	var bead: Texture2D = WeldBar.BEAD
	var k: float = bar_h / bead.get_height()
	draw_rect(Rect2(-3, -2, w + 6, bar_h + 4), Color(PlateArt.CREAM, 0.55), false, 1.0)
	draw_rect(Rect2(-2, -1, w + 4, bar_h + 2), COL_INK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	draw_texture_rect(bead, Rect2(0, 0, w / k, bead.get_height()), true, COL_EMPTY)
	if filled > 0.5:
		draw_texture_rect(bead, Rect2(0, 0, filled / k, bead.get_height()), true, color)
	draw_set_transform(Vector2.ZERO)
	for i: int in range(1, SEGMENT_COUNT):
		var x: float = w * float(i) / float(SEGMENT_COUNT)
		draw_line(Vector2(x, -1), Vector2(x, bar_h + 1), COL_INK, 3.0)
	# 50 % notch under the middle split (DESIGN safe-half rule).
	var notch: Color = COL_RAGE if (_half_safe or _active) else COL_NOTCH_IDLE
	var mid: float = w * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(mid, bar_h + 1), Vector2(mid + 6, size.y), Vector2(mid - 6, size.y)]), notch)
	# Only Rage glows: a hot tip while the seam is full or burning.
	if (_active or total >= 0.999) and filled > 0.5:
		var r: float = bar_h * 1.7
		draw_texture_rect(WeldBar.GLOW, Rect2(Vector2(filled, bar_h * 0.5) - Vector2(r, r),
				Vector2(r, r) * 2.0), false, Color(COL_RAGE, 0.5 + 0.5 * _flash_amount))
