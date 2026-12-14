class_name MenuChains
extends Control
## The two chains the title menu hangs from: from the sign (`backdrop.chain_anchors()`, viewport pixels) down
## behind the plates to the bottom of `last_plate`.

const INK := Color(0.078, 0.063, 0.071)
const IRON := Color(0.52, 0.42, 0.44)
const LINK_PX := 13.0

var backdrop: Node3D
var first_plate: Control
var last_plate: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if backdrop == null or first_plate == null or not first_plate.is_visible_in_tree():
		return
	var anchors: PackedVector2Array = backdrop.call(&"chain_anchors")
	var to_local: Transform2D = get_global_transform().affine_inverse()
	var top_left: Vector2 = to_local * first_plate.get_global_position()
	var width: float = first_plate.size.x
	var low: float = (to_local * last_plate.get_global_position()).y + last_plate.size.y * 0.5
	for i: int in anchors.size():
		var from: Vector2 = to_local * anchors[i]
		var hook := Vector2(top_left.x + width * (0.14 if i == 0 else 0.86), top_left.y + 8.0)
		_chain(from, hook)
		_chain(hook, Vector2(hook.x, low))


func _chain(from: Vector2, to: Vector2) -> void:
	var length: float = from.distance_to(to)
	if length < 2.0:
		return
	var along: Vector2 = (to - from) / length
	var across: Vector2 = along.orthogonal()
	var count: int = int(ceilf(length / LINK_PX))
	for i: int in count:
		var a: Vector2 = from + along * (LINK_PX * i)
		var b: Vector2 = from + along * minf(LINK_PX * (i + 1) + 3.0, length)
		var half: float = 4.0 if i % 2 == 0 else 1.4
		var loop := PackedVector2Array([a + across * half, b + across * half, b - across * half,
				a - across * half, a + across * half])
		draw_polyline(loop, INK, 4.5, true)
		draw_polyline(loop, IRON, 1.8, true)
