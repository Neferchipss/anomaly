class_name MetalPlate
extends Button
## A scrap-metal plate button. `kind` is its resting metal; focus or hover clamps it over to
## `powered`. The metal is an internal child drawn behind the button's own text.
##
## Every plate sounds on focus and press (`UiSfx`, #2066); meta `ui_sfx` picks another press sound.
##
## `glow` is the full-strength halo for the one selected thing on a screen; the focused plate has it
## by itself, so set `glow` only for something that is selected without holding focus.

const TEXT_KEYS: Array[StringName] = [&"font_color", &"font_hover_color", &"font_focus_color",
	&"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"]

@export_enum("enamel", "rust", "steel", "shut", "riveted", "powered") var kind: String = "steel":
	set(v):
		kind = v
		_sync()
@warning_ignore("shadowed_global_identifier")
@export var seed: int = 0:
	set(v):
		seed = v
		_art.plate_seed = v
@export var slant_deg: float = 0.0:
	set(v):
		slant_deg = v
		_art.slant_deg = v
		_apply_margins()
@export var glow: bool = false:
	set(v):
		glow = v
		_sync()

## `&"hover"`, `&"focus"` or `&"pressed"` shows that state without input (kit sheet and proofs).
var preview_state: StringName = &"":
	set(v):
		preview_state = v
		_sync()

var _art := PlateArt.new()
var _powered: bool = false
var _clamp: Tween


func _init() -> void:
	add_child(_art, false, Node.INTERNAL_MODE_FRONT)
	add_theme_font_override(&"font", PlateArt.STENCIL)
	add_theme_font_size_override(&"font_size", 26)
	_apply_margins()
	for event: Signal in [focus_entered, focus_exited, mouse_entered, mouse_exited, button_down,
			button_up]:
		event.connect(_sync)
	# Deferred: a colour changed while the button is drawing would never be repainted.
	draw.connect(_sync, CONNECT_DEFERRED)
	_sync()


func _ready() -> void:
	UiSfx.hook(self)


## The metal on show now: `powered` while focused or hovered, else `kind`.
func shown_kind() -> StringName:
	return _art.kind


## True while the full-strength halo is on.
func is_glowing() -> bool:
	return _art.glow


func _apply_margins() -> void:
	var box: StyleBoxEmpty = PlateArt.text_box(slant_deg)
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(style, box)


func _sync() -> void:
	var focused: bool = not disabled and (preview_state == &"focus" or has_focus())
	var hovered: bool = not disabled and (preview_state == &"hover" or is_hovered())
	var down: bool = preview_state == &"pressed" or get_draw_mode() == DRAW_PRESSED \
			or get_draw_mode() == DRAW_HOVER_PRESSED
	var powered: bool = focused or hovered or down
	var shown := StringName("powered" if powered else kind)
	# A disabled plate can hold keyboard focus: it keeps its dead metal but still shows the halo.
	var halo: bool = glow or preview_state == &"focus" or has_focus()
	var tint := Color.WHITE
	if disabled:
		tint = Color(0.48, 0.43, 0.46)
	elif down:
		tint = Color(0.82, 0.76, 0.79)
	# Only assign on change: every assignment redraws, and `draw` leads back here.
	if _art.kind != shown:
		_art.kind = shown
	if _art.glow != halo:
		_art.glow = halo
	if _art.pressed != down:
		_art.pressed = down
	if _art.modulate != tint:
		_art.modulate = tint
	var ink: Color = PlateArt.TEXT.get(shown, PlateArt.INK)
	if disabled:
		ink = Color(0.84, 0.76, 0.79, 0.72)
	if not has_theme_color_override(&"font_color") or get_theme_color(&"font_color") != ink:
		for key: StringName in TEXT_KEYS:
			add_theme_color_override(key, ink)
	if powered != _powered:
		_powered = powered
		if powered:
			_play_clamp()


func _play_clamp() -> void:
	if not is_inside_tree():
		return
	if _clamp != null:
		_clamp.kill()
	_art.clamp_amount = 1.0
	_clamp = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_clamp.tween_property(_art, "clamp_amount", 0.0, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
