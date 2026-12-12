class_name RageUnusedIcons
extends Control
## Two comic-ink icons by the Rage bar, shown only while Rage is active: the Rage shot
## (lit until fired or Rage ends) and the Burst (lit until used). Bone-white and Rage red only.
## Driven by Events.rage_activated, rage_shot_spent, rage_burst and rage_ended.

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")

const BURST_ACTION := &"rage"
const COL_INK := Color("141012")
const COL_RAGE_RED := Color("ff2d3a")
const COL_BONE := Color("f4ecdf")
const COL_SPENT := Color("4a3a3a")
const ICON_SIZE := 40.0

var _shot_unused: bool = false
var _burst_unused: bool = false
var _gamepad: bool = false

@onready var _key_label: Label = %BurstKeyLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_shot_spent.connect(_on_rage_shot_spent)
	Events.rage_burst.connect(_on_rage_burst)
	Events.rage_ended.connect(_on_rage_ended)
	refresh_key_prompt()
	_refresh()


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	refresh_key_prompt()


func refresh_key_prompt() -> void:
	if _key_label != null:
		_key_label.text = InputGlyphsScript.get_action_label(BURST_ACTION, _gamepad)


func get_key_text() -> String:
	return _key_label.text if _key_label != null else ""


func is_shot_lit() -> bool:
	return visible and _shot_unused


func is_burst_lit() -> bool:
	return visible and _burst_unused


func _on_rage_activated() -> void:
	_shot_unused = true
	_burst_unused = true
	_refresh()


func _on_rage_shot_spent() -> void:
	_shot_unused = false
	_refresh()


func _on_rage_burst(_position: Vector3, _radius: float) -> void:
	_burst_unused = false
	_refresh()


func _on_rage_ended() -> void:
	_shot_unused = false
	_burst_unused = false
	_refresh()


func _refresh() -> void:
	visible = _shot_unused or _burst_unused
	queue_redraw()


func _draw() -> void:
	_draw_shot(Rect2(Vector2(size.x * 0.5 - ICON_SIZE - 14.0, 0.0), Vector2(ICON_SIZE, ICON_SIZE)))
	_draw_burst(Rect2(Vector2(size.x * 0.5 + 14.0, 0.0), Vector2(ICON_SIZE, ICON_SIZE)))


func _plate(r: Rect2, lit: bool) -> void:
	var fill: Color = Color("590f1c") if lit else Color("1c1416")
	var edge: Color = COL_RAGE_RED if lit else COL_SPENT
	draw_rect(r, fill)
	draw_rect(r, edge, false, 3.0)


## A bullet pointing up with speed lines.
func _draw_shot(r: Rect2) -> void:
	_plate(r, _shot_unused)
	var c: Color = COL_BONE if _shot_unused else COL_SPENT
	var cx: float = r.get_center().x
	var body := PackedVector2Array([
		Vector2(cx, r.position.y + 7.0), Vector2(cx + 7.0, r.position.y + 17.0),
		Vector2(cx + 7.0, r.end.y - 8.0), Vector2(cx - 7.0, r.end.y - 8.0),
		Vector2(cx - 7.0, r.position.y + 17.0)])
	draw_colored_polygon(body, c)
	draw_polyline(body + PackedVector2Array([body[0]]), COL_INK, 2.0)
	if _shot_unused:
		draw_line(Vector2(cx - 13.0, r.position.y + 20.0), Vector2(cx - 13.0, r.end.y - 10.0), COL_RAGE_RED, 2.0)
		draw_line(Vector2(cx + 13.0, r.position.y + 20.0), Vector2(cx + 13.0, r.end.y - 10.0), COL_RAGE_RED, 2.0)


## A starburst: the shockwave.
func _draw_burst(r: Rect2) -> void:
	_plate(r, _burst_unused)
	var c: Color = COL_BONE if _burst_unused else COL_SPENT
	var centre: Vector2 = r.get_center()
	var pts := PackedVector2Array()
	for i: int in range(16):
		var radius: float = 17.0 if i % 2 == 0 else 8.0
		var a: float = TAU * float(i) / 16.0
		pts.append(centre + Vector2(cos(a), sin(a)) * radius)
	draw_colored_polygon(pts, c)
	draw_polyline(pts + PackedVector2Array([pts[0]]), COL_INK, 2.0)
	if _burst_unused:
		draw_circle(centre, 4.0, COL_RAGE_RED)
