extends Control
## Plain dot crosshair with an ink ring so it reads on bright and dark surfaces.

const INK := Color("141012")
const DOT := Color("f4ecdf")


func _draw() -> void:
	draw_circle(Vector2.ZERO, 3.5, INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, 2.0, DOT, true, -1.0, true)
