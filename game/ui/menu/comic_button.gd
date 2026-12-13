class_name ComicButton
extends Button
## Angled comic-book menu button styled strictly in the DEADPUMP art-bible palette.
## Swaps normal style on focus so keyboard, mouse, and gamepad share one vivid #ff2d3a active state.

const COL_INK := Color("141012")
const COL_BG_IDLE := Color("312b2df2")
const COL_BG_ACTIVE := Color("ff2d3aff")
const COL_BG_PRESSED := Color("a81523ff")
const COL_BG_SECONDARY := Color("281819eb")
const COL_BORDER_IDLE := Color("141012ff")
const COL_BORDER_SUBTLE := Color("956544ff")
const COL_TEXT := Color("f4ecdf")
const COL_TEXT_ACTIVE := Color("f4ecdf")

@export var secondary_style: bool = false
@export var font_size_px: int = 28
@export var skew_x: float = 0.18

var _style_idle: StyleBoxFlat
var _style_active: StyleBoxFlat
var _style_pressed: StyleBoxFlat
var _is_highlighted: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_build_styles()
	add_theme_font_size_override("font_size", font_size_px)
	add_theme_color_override("font_color", COL_TEXT)
	add_theme_color_override("font_focus_color", COL_TEXT_ACTIVE)
	add_theme_color_override("font_hover_color", COL_TEXT_ACTIVE)
	add_theme_color_override("font_pressed_color", COL_TEXT_ACTIVE)
	add_theme_color_override("font_outline_color", COL_INK)
	add_theme_constant_override("outline_size", 7)

	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	mouse_entered.connect(_on_mouse_entered)
	_apply_visual_state(has_focus())


func _draw() -> void:
	if not _is_highlighted:
		return
	# Crisp angled off-white comic focus wedge on the left edge (Persona 5 / FMF2 accent).
	var h: float = size.y
	var slant: float = h * skew_x
	var x0: float = 10.0
	var bar_w: float = 8.0
	var poly := PackedVector2Array([
		Vector2(x0 + slant * 0.72, 8.0),
		Vector2(x0 + bar_w + slant * 0.72, 8.0),
		Vector2(x0 + bar_w, h - 8.0),
		Vector2(x0, h - 8.0),
	])
	draw_colored_polygon(poly, COL_TEXT)
	draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), COL_INK, 2.0, true)


func is_highlighted() -> bool:
	return _is_highlighted


func _build_styles() -> void:
	_style_idle = _make_box(
		COL_BG_SECONDARY if secondary_style else COL_BG_IDLE,
		COL_BORDER_SUBTLE if secondary_style else COL_BORDER_IDLE,
		4,
		22.0,
		5,
	)
	_style_active = _make_box(COL_BG_ACTIVE, COL_INK, 4, 34.0, 6)
	_style_pressed = _make_box(COL_BG_PRESSED, COL_INK, 4, 30.0, 2)

	add_theme_stylebox_override("normal", _style_idle)
	add_theme_stylebox_override("hover", _style_active)
	add_theme_stylebox_override("pressed", _style_pressed)
	add_theme_stylebox_override("hover_pressed", _style_pressed)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _make_box(bg: Color, border: Color, border_px: int, margin_left: float, shadow_px: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = border_px
	box.border_width_top = border_px
	box.border_width_right = border_px
	box.border_width_bottom = border_px
	box.content_margin_left = margin_left
	box.content_margin_top = 10.0
	box.content_margin_right = 22.0
	box.content_margin_bottom = 10.0
	box.skew = Vector2(skew_x, 0.0)
	box.shadow_color = COL_INK
	box.shadow_size = shadow_px
	box.shadow_offset = Vector2(float(shadow_px), float(shadow_px))
	return box


func _apply_visual_state(highlighted: bool) -> void:
	_is_highlighted = highlighted
	add_theme_stylebox_override("normal", _style_active if highlighted else _style_idle)
	queue_redraw()


func _on_focus_entered() -> void:
	_apply_visual_state(true)


func _on_focus_exited() -> void:
	_apply_visual_state(false)


func _on_mouse_entered() -> void:
	if focus_mode != Control.FOCUS_NONE:
		grab_focus()
