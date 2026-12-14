class_name ComicButton
extends MetalPlate
## A title-menu button: the UI kit's metal plate. It rests on steel (rust when `secondary_style`) and clamps
## over to the dark `powered` plate on focus or hover, so keyboard, mouse and pad share one selected look.
## No halo on the title, where the one glowing thing is the DEADPUMP sign; panels over it set `halo`.

@export var secondary_style: bool = false
@export var font_size_px: int = 24
@export var skew_x: float = 0.06
## The full-strength glow on the focused plate (screens other than the title).
@export var halo: bool = false

var _is_highlighted: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	kind = "rust" if secondary_style else "steel"
	seed = hash(name) % 997
	slant_deg = rad_to_deg(atan(skew_x)) * 0.5
	add_theme_font_size_override(&"font_size", font_size_px)
	focus_entered.connect(_set_highlighted.bind(true))
	focus_exited.connect(_set_highlighted.bind(false))
	mouse_entered.connect(_on_mouse_entered)
	_set_highlighted(has_focus())


func is_highlighted() -> bool:
	return _is_highlighted


## The kit's margins, shallower top and bottom so the whole column fits under the sign.
func _apply_margins() -> void:
	var box: StyleBoxEmpty = PlateArt.text_box(slant_deg)
	box.content_margin_left = 30.0
	box.content_margin_right = 30.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(style, box)


## The plate's own look, without the halo.
func _sync() -> void:
	super()
	if _art.glow and not halo:
		_art.glow = false


func _set_highlighted(on: bool) -> void:
	_is_highlighted = on


func _on_mouse_entered() -> void:
	if focus_mode != Control.FOCUS_NONE:
		grab_focus()
