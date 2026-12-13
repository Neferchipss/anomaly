class_name PlateLabel
extends Label
## The same plate as `MetalPlate`, not a button: titles, names, signs. Text, alignment and autowrap
## are the Label's own.

@export_enum("enamel", "rust", "steel", "shut", "riveted", "powered") var kind: String = "enamel":
	set(v):
		kind = v
		_art.kind = StringName(v)
		add_theme_color_override(&"font_color", PlateArt.TEXT.get(StringName(v), PlateArt.INK))
@warning_ignore("shadowed_global_identifier")
@export var seed: int = 0:
	set(v):
		seed = v
		_art.plate_seed = v
@export var slant_deg: float = 0.0:
	set(v):
		slant_deg = v
		_art.slant_deg = v
		add_theme_stylebox_override(&"normal", PlateArt.text_box(v))
@export var glow: bool = false:
	set(v):
		glow = v
		_art.glow = v

var _art := PlateArt.new()


func _init() -> void:
	add_child(_art, false, Node.INTERNAL_MODE_FRONT)
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_override(&"font", PlateArt.STENCIL)
	add_theme_font_size_override(&"font_size", 26)
	add_theme_stylebox_override(&"normal", PlateArt.text_box(0.0))
	kind = kind


func shown_kind() -> StringName:
	return _art.kind
