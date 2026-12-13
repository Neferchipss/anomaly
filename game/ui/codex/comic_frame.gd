extends Control
## The comic panel border round an enemy's entrance.

const INK := Color("141012")
const CREAM := Color("f4ecdf")


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(-7.0), INK, false, 14.0)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-17.0), CREAM, false, 2.0)
