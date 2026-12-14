class_name WeldBar
extends Control
## A weld seam as a bar: a cold groove, a bead welded up to `value` (0..1) in `color`, and a glow at
## the moving tip that cools when the value stops.

const BEAD := preload("res://ui/kit/textures/weld.png")
const GLOW := preload("res://ui/kit/textures/glow.png")
const COOL_S := 0.6

@export_range(0.0, 1.0) var value: float = 0.0:
	set(v):
		var next: float = clampf(v, 0.0, 1.0) if is_finite(v) else 0.0
		if next == value:
			return
		var filled: bool = next >= 1.0 and value > 0.0
		value = next
		heat = 1.0
		set_process(true)
		queue_redraw()
		# a seam that welds shut while you watch; a slider's rail has the slider's own ticks
		if filled and is_visible_in_tree() and not get_parent() is Slider:
			UiSfx.play(&"weld")
@export var color: Color = Color(0.835, 0.345, 0.475):
	set(v):
		color = v
		queue_redraw()

## 1 = the tip is hot (just moved), 0 = cold.
var heat: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	custom_minimum_size = Vector2(64, 18)
	set_process(false)


func _process(delta: float) -> void:
	heat = maxf(0.0, heat - delta / COOL_S)
	queue_redraw()
	if heat == 0.0:
		set_process(false)


func _draw() -> void:
	draw_rect(Rect2(-3, -2, size.x + 6, size.y + 4), Color(PlateArt.CREAM, 0.55), false, 1.0)
	draw_rect(Rect2(-2, -1, size.x + 4, size.y + 2), PlateArt.INK)
	var k: float = size.y / BEAD.get_height()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	draw_texture_rect(BEAD, Rect2(0, 0, size.x / k, BEAD.get_height()), true, Color(0.30, 0.24, 0.28))
	var filled: float = size.x * value
	if filled > 0.5:
		draw_texture_rect(BEAD, Rect2(0, 0, filled / k, BEAD.get_height()), true, color.lightened(0.15))
	draw_set_transform(Vector2.ZERO)
	if heat > 0.0 and value > 0.0:
		var r: float = size.y * 1.6
		var tip := Vector2(filled, size.y * 0.5)
		draw_texture_rect(GLOW, Rect2(tip - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(color.lightened(0.25), heat))
		draw_texture_rect(GLOW, Rect2(tip - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9), false, Color(1, 1, 1, heat))
