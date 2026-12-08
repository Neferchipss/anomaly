class_name RageSegments
extends Control
## Draws the 4-segment slanted comic Rage bar with a 50% safe-half pointer notch (slide 5).

const SEGMENT_COUNT := 4
const SEGMENT_GAP_PX := 6.0
const HALFWAY_EXTRA_GAP_PX := 6.0
const NOTCH_HEIGHT_PX := 10.0
const SLANT_RATIO := 0.24
const INK_WIDTH := 2.5

const COL_INK := Color("141012")
const COL_EMPTY := Color("312b2d")
const COL_EMPTY_SHADOW := Color("241f21")
## Reserved Rage red from kb/art-bible.md.
const COL_RAGE := Color("ff2d3a")
const COL_RAGE_HI := Color("ff7a84")
const COL_RAGE_LO := Color("a81523")
const COL_FLASH_BRIGHT := Color("f4ecdf")
const COL_FLASH_MID := Color("ff6b78")
const COL_NOTCH_IDLE := Color("6f7376")

var _fills: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _flash_amount: float = 0.0
var _active: bool = false
var _half_safe: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(fills: Array[float], flash_amount: float, active: bool, half_safe: bool) -> void:
	_fills = fills.duplicate()
	_flash_amount = clampf(flash_amount, 0.0, 1.0)
	_active = active
	_half_safe = half_safe
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var total_h: float = size.y
	var bar_h: float = total_h - NOTCH_HEIGHT_PX
	if w <= 0.0 or bar_h <= 4.0:
		return

	var slant: float = bar_h * SLANT_RATIO
	var total_gaps: float = SEGMENT_GAP_PX * float(SEGMENT_COUNT - 1) + HALFWAY_EXTRA_GAP_PX
	var usable_w: float = w - slant - total_gaps
	if usable_w <= 0.0:
		return
	var seg_w: float = usable_w / float(SEGMENT_COUNT)

	var base_fill: Color = COL_RAGE
	var hi_fill: Color = COL_RAGE_HI
	var lo_fill: Color = COL_RAGE_LO
	if _active:
		base_fill = COL_RAGE.lerp(COL_FLASH_BRIGHT, 0.25 + 0.35 * _flash_amount)
		hi_fill = COL_FLASH_BRIGHT
		lo_fill = COL_RAGE
	elif _flash_amount > 0.0:
		base_fill = COL_RAGE.lerp(COL_FLASH_BRIGHT, _flash_amount * 0.65)
		hi_fill = COL_RAGE_HI.lerp(COL_FLASH_BRIGHT, _flash_amount * 0.9)
		lo_fill = COL_RAGE_LO.lerp(COL_FLASH_MID, _flash_amount * 0.7)

	var x_cursor: float = 0.0
	var mid_x: float = w * 0.5
	for i: int in range(SEGMENT_COUNT):
		var fill: float = _fills[i] if i < _fills.size() else 0.0
		var poly: PackedVector2Array = _make_parallelogram(x_cursor, 0.0, seg_w, bar_h, slant)

		# Empty trough with hard bottom shadow band.
		draw_colored_polygon(poly, COL_EMPTY)
		var shadow_h: float = bar_h * 0.26
		var shadow_slant: float = shadow_h * SLANT_RATIO
		draw_colored_polygon(PackedVector2Array([
			Vector2(x_cursor + shadow_slant, bar_h - shadow_h),
			Vector2(x_cursor + seg_w + shadow_slant, bar_h - shadow_h),
			Vector2(x_cursor + seg_w, bar_h),
			Vector2(x_cursor, bar_h),
		]), COL_EMPTY_SHADOW)

		if fill > 0.001:
			var fill_w: float = seg_w * clampf(fill, 0.0, 1.0)
			draw_colored_polygon(_make_parallelogram(x_cursor, 0.0, fill_w, bar_h, slant), base_fill)

			# Hard flat top comic highlight band (no soft gradient).
			var hi_h: float = bar_h * 0.28
			var hi_offset: float = (bar_h - hi_h) * SLANT_RATIO
			draw_colored_polygon(PackedVector2Array([
				Vector2(x_cursor + slant, 0.0),
				Vector2(x_cursor + fill_w + slant, 0.0),
				Vector2(x_cursor + fill_w + hi_offset, hi_h),
				Vector2(x_cursor + hi_offset, hi_h),
			]), hi_fill)

			# Hard flat bottom shade band.
			var lo_h: float = bar_h * 0.22
			var lo_slant: float = lo_h * SLANT_RATIO
			draw_colored_polygon(PackedVector2Array([
				Vector2(x_cursor + lo_slant, bar_h - lo_h),
				Vector2(x_cursor + fill_w + lo_slant, bar_h - lo_h),
				Vector2(x_cursor + fill_w, bar_h),
				Vector2(x_cursor, bar_h),
			]), lo_fill)

			if fill < 0.999:
				draw_line(
					Vector2(x_cursor + fill_w + slant, 0.0),
					Vector2(x_cursor + fill_w, bar_h),
					COL_INK,
					2.0,
					true,
				)

		var outline: PackedVector2Array = PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]])
		draw_polyline(outline, COL_INK, INK_WIDTH, true)

		x_cursor += seg_w + SEGMENT_GAP_PX
		if i == 1:
			mid_x = x_cursor + HALFWAY_EXTRA_GAP_PX * 0.5
			x_cursor += HALFWAY_EXTRA_GAP_PX

	# 50% halfway pointer triangle beneath the center split (slide 5 + DESIGN.md safe-half rule).
	var notch_col: Color = COL_RAGE if (_half_safe or _active) else COL_NOTCH_IDLE
	if _flash_amount > 0.5 and (_half_safe or _active):
		notch_col = COL_FLASH_BRIGHT
	var notch_top: float = bar_h + 2.0
	var notch_bot: float = total_h - 1.0
	var notch_half_w: float = 6.0
	var tri: PackedVector2Array = PackedVector2Array([
		Vector2(mid_x - notch_half_w, notch_top),
		Vector2(mid_x + notch_half_w, notch_top),
		Vector2(mid_x, notch_bot),
	])
	draw_colored_polygon(tri, notch_col)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), COL_INK, 2.0, true)


func _make_parallelogram(x: float, y: float, w: float, h: float, slant: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(x + slant, y),
		Vector2(x + w + slant, y),
		Vector2(x + w, y + h),
		Vector2(x, y + h),
	])
