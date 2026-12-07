class_name ComicHalftone
extends Control
## Draws subtle 45-degree comic halftone dots in the upper-right and lower-left
## corners of a panel so UI cards match the art bible's print-comic texture.

@export var dot_color: Color = Color(0.078, 0.063, 0.071, 0.36)
@export_range(4.0, 24.0, 1.0) var cell_size: float = 10.0
@export_range(1.0, 6.0, 0.5) var max_radius: float = 3.0
@export_range(0.1, 0.6, 0.05) var corner_reach: float = 0.28
@export_range(0.0, 24.0, 1.0) var edge_inset: float = 8.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	var rect_size: Vector2 = size
	if rect_size.x <= edge_inset * 2.0 or rect_size.y <= edge_inset * 2.0:
		return

	var reach: float = minf(rect_size.x, rect_size.y) * corner_reach
	if reach <= 0.0:
		return

	var step: float = maxf(cell_size, 4.0)
	var min_x: float = edge_inset
	var max_x: float = rect_size.x - edge_inset
	var min_y: float = edge_inset
	var max_y: float = rect_size.y - edge_inset
	var rows: int = int(ceilf((max_y - min_y) / step)) + 1
	var cols: int = int(ceilf((max_x - min_x) / step)) + 1

	for row: int in range(rows):
		var y: float = min_y + float(row) * step
		if y > max_y:
			continue
		var x_offset: float = step * 0.5 if (row % 2) == 1 else 0.0
		for col: int in range(cols):
			var x: float = min_x + float(col) * step + x_offset
			if x > max_x:
				continue
			# Fade dot radius outward from top-right and bottom-left corners.
			var dist_tr: float = Vector2(max_x - x, y - min_y).length()
			var dist_bl: float = Vector2(x - min_x, max_y - y).length()
			var nearest: float = minf(dist_tr, dist_bl)
			if nearest >= reach:
				continue
			var strength: float = 1.0 - (nearest / reach)
			var radius: float = max_radius * strength
			if radius >= 0.6:
				draw_circle(Vector2(x, y), radius, dot_color)
