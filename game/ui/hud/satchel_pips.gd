extends Control
## Draws the satchel slots: filled sandy blocks for carried charges, dark troughs for the rest.

const COL_INK := Color("141012")
const COL_FILL := Color("c1ac91")
const COL_HIGHLIGHT := Color("f4ecdf")
const COL_EMPTY := Color("281819")
const SKEW := 0.18
const GAP := 8.0

var _filled: int = 0
var _slots: int = 3


func set_filled(filled: int, slots: int) -> void:
	_filled = filled
	_slots = slots
	queue_redraw()


func _draw() -> void:
	var lean: float = size.y * SKEW
	var width: float = (size.x - lean - GAP * float(_slots - 1)) / float(_slots)
	for i: int in range(_slots):
		var x: float = float(i) * (width + GAP)
		var points := PackedVector2Array([
			Vector2(x + lean, 0.0),
			Vector2(x + lean + width, 0.0),
			Vector2(x + width, size.y),
			Vector2(x, size.y),
		])
		var filled: bool = i < _filled
		draw_colored_polygon(points, COL_FILL if filled else COL_EMPTY)
		if filled:
			draw_line(Vector2(x + lean, 4.0), Vector2(x + lean + width - 2.0, 4.0), COL_HIGHLIGHT, 3.0)
		points.append(points[0])
		draw_polyline(points, COL_INK, 3.0)
