class_name HealthSegments
extends Control
## Draws 4 slanted comic-style health segments with exact partial fills and ink outlines.

const SEGMENT_COUNT := 4
const SEGMENT_GAP_PX := 7.0
const SLANT_RATIO := 0.22
const INK_WIDTH := 2.5

const COL_INK := Color("141012")
const COL_EMPTY := Color("312b2d")
const COL_EMPTY_SHADOW := Color("241f21")
## Saturated comic green distinct from grapple's reserved acid green (#9dff4a).
const COL_HEALTH := Color("2fb355")
const COL_HEALTH_HI := Color("5cd67a")
const COL_HEALTH_LO := Color("1f7d3b")
## Art-bible sunset orange for low/critical health (<= 25%).
const COL_CRITICAL := Color("d96743")
const COL_CRITICAL_HI := Color("f0936d")
const COL_CRITICAL_LO := Color("994024")
## Reserved Rage/damage red for hit flash only.
const COL_FLASH := Color("ff2d3a")

var _fills: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _critical: bool = false
var _damage_flash: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(fills: Array[float], critical: bool, damage_flash: float) -> void:
	_fills = fills.duplicate()
	_critical = critical
	_damage_flash = clampf(damage_flash, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var slant: float = h * SLANT_RATIO
	var usable_w: float = w - slant - SEGMENT_GAP_PX * float(SEGMENT_COUNT - 1)
	if usable_w <= 0.0:
		return
	var seg_w: float = usable_w / float(SEGMENT_COUNT)

	var base_fill: Color = COL_CRITICAL if _critical else COL_HEALTH
	var hi_fill: Color = COL_CRITICAL_HI if _critical else COL_HEALTH_HI
	var lo_fill: Color = COL_CRITICAL_LO if _critical else COL_HEALTH_LO
	if _damage_flash > 0.0:
		base_fill = base_fill.lerp(COL_FLASH, _damage_flash * 0.85)
		hi_fill = hi_fill.lerp(Color("ff8089"), _damage_flash * 0.85)
		lo_fill = lo_fill.lerp(Color("a81523"), _damage_flash * 0.85)

	for i: int in range(SEGMENT_COUNT):
		var x0: float = float(i) * (seg_w + SEGMENT_GAP_PX)
		var fill: float = _fills[i] if i < _fills.size() else 0.0
		var poly: PackedVector2Array = _make_parallelogram(x0, 0.0, seg_w, h, slant)

		# Empty trough with hard bottom shadow band.
		draw_colored_polygon(poly, COL_EMPTY)
		var shadow_h: float = h * 0.25
		var shadow_slant: float = shadow_h * SLANT_RATIO
		var shadow_poly: PackedVector2Array = PackedVector2Array([
			Vector2(x0 + shadow_slant, h - shadow_h),
			Vector2(x0 + seg_w + shadow_slant, h - shadow_h),
			Vector2(x0 + seg_w, h),
			Vector2(x0, h),
		])
		draw_colored_polygon(shadow_poly, COL_EMPTY_SHADOW)

		if fill > 0.001:
			var fill_w: float = seg_w * clampf(fill, 0.0, 1.0)
			var fill_poly: PackedVector2Array = _make_parallelogram(x0, 0.0, fill_w, h, slant)
			draw_colored_polygon(fill_poly, base_fill)

			# Hard flat top comic highlight band (no smooth gradient).
			var hi_h: float = h * 0.26
			var hi_offset: float = (h - hi_h) * SLANT_RATIO
			var hi_poly: PackedVector2Array = PackedVector2Array([
				Vector2(x0 + slant, 0.0),
				Vector2(x0 + fill_w + slant, 0.0),
				Vector2(x0 + fill_w + hi_offset, hi_h),
				Vector2(x0 + hi_offset, hi_h),
			])
			draw_colored_polygon(hi_poly, hi_fill)

			# Hard flat bottom shade band.
			var lo_h: float = h * 0.22
			var lo_slant: float = lo_h * SLANT_RATIO
			var lo_poly: PackedVector2Array = PackedVector2Array([
				Vector2(x0 + lo_slant, h - lo_h),
				Vector2(x0 + fill_w + lo_slant, h - lo_h),
				Vector2(x0 + fill_w, h),
				Vector2(x0, h),
			])
			draw_colored_polygon(lo_poly, lo_fill)

			# Crisp ink cut line on partial fill remainder.
			if fill < 0.999:
				draw_line(
					Vector2(x0 + fill_w + slant, 0.0),
					Vector2(x0 + fill_w, h),
					COL_INK,
					2.0,
					true,
				)

		# Closed comic ink outline.
		var outline: PackedVector2Array = PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]])
		draw_polyline(outline, COL_INK, INK_WIDTH, true)


func _make_parallelogram(x: float, y: float, w: float, h: float, slant: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(x + slant, y),
		Vector2(x + w + slant, y),
		Vector2(x + w, y + h),
		Vector2(x, y + h),
	])
