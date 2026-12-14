class_name ClosingTitlePlate
extends Control
## #2297: the scrap-metal plate behind "Demo finished": a dented steel sheet with rivets, a weld seam and rust
## streaks, ink border and a hard ink shadow, that drops in, bounces, and throws a few cream and rust sparks when
## it lands. Drawn in code (no art file); no amber, cyan, red or green: those keep their gameplay meaning.
## `slam_s` is the seconds since the drop began (negative: not yet); `target` is the control it sits behind.

const DROP_S := 0.6
const SPARK_S := 0.7
const COL_INK := Color("141012")
const COL_STEEL := Color("4d4843")
const COL_LIGHT := Color("7a7268")
const COL_DARK := Color("2b2724")
const COL_CREAM := Color("f4ecdf")
const COL_RUST := Color("d96743")
const PAD := Vector2(70.0, 26.0)

var slam_s: float = -1.0
var target: Control


## 0 at the start of the drop to 1 once it has landed and stopped bouncing.
static func drop_offset(t: float) -> float:
	# Distance still to fall as a share of the full drop (1 at t = 0, 0 on landing), with two small bounces.
	if t <= 0.0:
		return 1.0
	var u: float = clampf(t / DROP_S, 0.0, 1.0)
	if u < 0.62:
		var k: float = u / 0.62
		return 1.0 - k * k
	if u < 0.82:
		var k2: float = (u - 0.62) / 0.2
		return 0.09 * (1.0 - pow(2.0 * k2 - 1.0, 2.0))
	var k3: float = (u - 0.82) / 0.18
	return 0.03 * (1.0 - pow(2.0 * k3 - 1.0, 2.0))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


## The plate on screen: `PAD` around the target's words, not around the target, whose label spans the screen.
func plate_rect() -> Rect2:
	var rect: Rect2 = target.get_global_rect()
	var words_w: float = target.get_minimum_size().x * target.get_global_transform().get_scale().x
	rect.position.x = rect.get_center().x - words_w * 0.5
	rect.size.x = words_w
	return rect.grow_individual(PAD.x, PAD.y, PAD.x, PAD.y)


func _draw() -> void:
	if target == null or not is_instance_valid(target) or slam_s < 0.0:
		return
	var rect: Rect2 = plate_rect()
	rect.position -= get_global_rect().position
	_plate(rect)
	if slam_s > DROP_S * 0.62 and slam_s < DROP_S * 0.62 + SPARK_S:
		_sparks(rect, slam_s - DROP_S * 0.62)


func _plate(rect: Rect2) -> void:
	# hard ink shadow, then the sheet with a bevel (light top and left, dark bottom and right)
	draw_rect(Rect2(rect.position + Vector2(14.0, 14.0), rect.size), COL_INK)
	draw_rect(rect, COL_STEEL)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 8.0)), COL_LIGHT)
	draw_rect(Rect2(rect.position, Vector2(8.0, rect.size.y)), COL_LIGHT)
	draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y - 10.0), Vector2(rect.size.x, 10.0)), COL_DARK)
	draw_rect(Rect2(rect.position + Vector2(rect.size.x - 10.0, 0.0), Vector2(10.0, rect.size.y)), COL_DARK)
	# rust streaks running down from the rivets, fixed per plate
	var rng := RandomNumberGenerator.new()
	rng.seed = 2297
	for i: int in 9:
		var x: float = rect.position.x + rng.randf_range(0.06, 0.94) * rect.size.x
		var h: float = rng.randf_range(0.2, 0.7) * rect.size.y
		draw_rect(Rect2(x, rect.position.y + 10.0, rng.randf_range(3.0, 9.0), h), Color(COL_RUST, 0.28))
	# scratches
	for i: int in 14:
		var a := Vector2(rng.randf_range(0.02, 0.98) * rect.size.x, rng.randf_range(0.05, 0.95) * rect.size.y)
		var b: Vector2 = a + Vector2(rng.randf_range(20.0, 70.0), rng.randf_range(-10.0, 10.0))
		draw_line(rect.position + a, rect.position + b, Color(COL_LIGHT, 0.5), 1.5)
	# a weld seam under the words
	var seam_y: float = rect.end.y - 22.0
	draw_line(Vector2(rect.position.x + 24.0, seam_y), Vector2(rect.end.x - 24.0, seam_y), COL_INK, 7.0)
	draw_line(Vector2(rect.position.x + 24.0, seam_y), Vector2(rect.end.x - 24.0, seam_y), COL_DARK, 3.0)
	# ink border
	draw_rect(rect, COL_INK, false, 6.0)
	# rivets: corners and a pair on each long side
	var inset := Vector2(26.0, 26.0)
	var spots: Array[Vector2] = [
		rect.position + inset, Vector2(rect.end.x - inset.x, rect.position.y + inset.y),
		Vector2(rect.position.x + inset.x, rect.end.y - inset.y), rect.end - inset,
		Vector2(rect.get_center().x - rect.size.x * 0.22, rect.position.y + inset.y),
		Vector2(rect.get_center().x + rect.size.x * 0.22, rect.position.y + inset.y),
	]
	for spot: Vector2 in spots:
		draw_circle(spot + Vector2(2.0, 3.0), 9.0, COL_INK)
		draw_circle(spot, 9.0, COL_LIGHT)
		draw_circle(spot + Vector2(-2.0, -2.0), 3.5, COL_CREAM)
		draw_arc(spot, 9.0, 0.0, TAU, 16, COL_INK, 2.0)


func _sparks(rect: Rect2, t: float) -> void:
	var k: float = t / SPARK_S
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i: int in 22:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var origin := Vector2(rect.get_center().x + side * rect.size.x * 0.5, rect.end.y)
		var ang: float = rng.randf_range(-2.6, -0.5)
		var dir := Vector2(cos(ang), sin(ang))
		var reach: float = rng.randf_range(60.0, 200.0) * k
		var from: Vector2 = origin + dir * reach * 0.6
		var to: Vector2 = origin + dir * reach
		var col: Color = COL_CREAM if i % 3 != 0 else COL_RUST
		draw_line(from, to, Color(col, 1.0 - k), 3.0)
