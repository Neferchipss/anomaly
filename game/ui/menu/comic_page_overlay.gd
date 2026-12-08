class_name ComicPageOverlay
extends Control
## Graphic-novel page frame, angled Persona-5-inspired ink spine, and 45-degree halftone dots.
## Keeps the right 62% open for the live wasteland vista and colossal wreck silhouette.

const COL_INK := Color("141012")
const COL_MAROON_PANEL := Color("281819d8")
const COL_SUNSET := Color("d96743")
const COL_RUST := Color("956544")
const COL_CREAM := Color("f4ecdf")
const COL_HALFTONE := Color("14101272")
const COL_HALFTONE_WARM := Color("d9674348")

const BORDER_PX := 10.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return

	# Angled comic left navigation spine (oblique cut separating menu from live wasteland).
	var spine_top_x: float = w * 0.435
	var spine_bot_x: float = w * 0.355
	var spine_poly := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(spine_top_x, 0.0),
		Vector2(spine_bot_x, h),
		Vector2(0.0, h),
	])
	draw_colored_polygon(spine_poly, COL_MAROON_PANEL)

	# Bold burnt-orange comic slash ribbon along the spine's oblique cut.
	var ribbon_w: float = 12.0
	var ribbon_poly := PackedVector2Array([
		Vector2(spine_top_x - ribbon_w, 0.0),
		Vector2(spine_top_x, 0.0),
		Vector2(spine_bot_x, h),
		Vector2(spine_bot_x - ribbon_w, h),
	])
	draw_colored_polygon(ribbon_poly, COL_SUNSET)

	# Secondary thin speed-slash offset into the open sky for Persona 5 / comic page punch.
	var slash_gap: float = 10.0
	var slash_w: float = 4.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(spine_top_x + slash_gap, 0.0),
		Vector2(spine_top_x + slash_gap + slash_w, 0.0),
		Vector2(spine_bot_x + slash_gap + slash_w, h),
		Vector2(spine_bot_x + slash_gap, h),
	]), COL_INK)

	# Thick ink rules flanking the burnt-orange ribbon.
	draw_line(Vector2(spine_top_x - ribbon_w, 0.0), Vector2(spine_bot_x - ribbon_w, h), COL_INK, 4.0, true)
	draw_line(Vector2(spine_top_x, 0.0), Vector2(spine_bot_x, h), COL_INK, 5.0, true)

	# Comic 45-degree halftone dot band along the right edge of the spine and upper-right corner.
	_draw_halftone_wedge(spine_top_x + 18.0, spine_bot_x + 18.0, h, 88.0, 11.0, COL_HALFTONE)
	_draw_corner_halftone(w, h)

	# Subtle bottom horizontal comic gutter strip for the control-hint bar.
	var footer_h: float = 44.0
	draw_rect(Rect2(0.0, h - footer_h, w, footer_h), Color("141012ea"))
	draw_line(Vector2(0.0, h - footer_h), Vector2(w, h - footer_h), COL_SUNSET, 3.0, false)
	draw_line(Vector2(0.0, h - footer_h - 3.0), Vector2(w, h - footer_h - 3.0), COL_INK, 3.0, false)

	# Crisp comic issue corner tab at top-right (non-interactive page decoration).
	var tab_poly := PackedVector2Array([
		Vector2(w - 216.0, BORDER_PX),
		Vector2(w - BORDER_PX, BORDER_PX),
		Vector2(w - BORDER_PX, BORDER_PX + 34.0),
		Vector2(w - 230.0, BORDER_PX + 34.0),
	])
	draw_colored_polygon(tab_poly, Color("281819ec"))
	draw_polyline(PackedVector2Array([tab_poly[0], tab_poly[1], tab_poly[2], tab_poly[3], tab_poly[0]]), COL_INK, 3.0, true)

	# Heavy comic-book outer ink frame around the entire page.
	draw_rect(Rect2(0.0, 0.0, w, BORDER_PX), COL_INK)
	draw_rect(Rect2(0.0, h - BORDER_PX, w, BORDER_PX), COL_INK)
	draw_rect(Rect2(0.0, 0.0, BORDER_PX, h), COL_INK)
	draw_rect(Rect2(w - BORDER_PX, 0.0, BORDER_PX, h), COL_INK)
	# Fine off-white print registration inset line.
	draw_rect(Rect2(BORDER_PX, BORDER_PX, w - BORDER_PX * 2.0, h - BORDER_PX * 2.0), Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, 0.25), false, 1.5)


func _draw_halftone_wedge(top_x: float, bot_x: float, h: float, band_width: float, spacing: float, color: Color) -> void:
	var rows: int = int(ceilf(h / spacing))
	for row: int in range(rows):
		var y: float = float(row) * spacing + spacing * 0.5
		if y > h - 46.0:
			break
		var edge_x: float = lerpf(top_x, bot_x, y / h)
		var stagger: float = spacing * 0.5 if (row % 2 == 1) else 0.0
		var cols: int = int(ceilf(band_width / spacing))
		for col: int in range(cols):
			var dx: float = float(col) * spacing + stagger
			if dx > band_width:
				continue
			var falloff: float = 1.0 - (dx / band_width)
			var radius: float = maxf(0.8, falloff * 3.4)
			if radius >= 1.0:
				draw_circle(Vector2(edge_x + dx, y), radius, color)


func _draw_corner_halftone(w: float, _h: float) -> void:
	var spacing: float = 12.0
	var region_w: float = 160.0
	var region_h: float = 120.0
	var rows: int = int(ceilf(region_h / spacing))
	var cols: int = int(ceilf(region_w / spacing))
	for r: int in range(rows):
		var y: float = BORDER_PX + 36.0 + float(r) * spacing
		var stagger: float = spacing * 0.5 if (r % 2 == 1) else 0.0
		for c: int in range(cols):
			var dist_right: float = float(c) * spacing + stagger
			var x: float = w - BORDER_PX - 6.0 - dist_right
			var norm: float = clampf(1.0 - (dist_right / region_w + float(r) * spacing / region_h), 0.0, 1.0)
			if norm > 0.15:
				draw_circle(Vector2(x, y), norm * 3.1, COL_HALFTONE_WARM)
