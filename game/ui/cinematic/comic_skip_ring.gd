class_name ComicSkipRing
extends Control
## The small "hold to skip" ring.

var progress: float = 0.0:
	set(value):
		progress = value
		visible = value > 0.0
		queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	draw_circle(centre, 30.0, Color(0.078, 0.063, 0.071, 0.75))
	draw_arc(centre, 22.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 48,
			Color(0.933, 0.886, 0.792), 7.0, true)
