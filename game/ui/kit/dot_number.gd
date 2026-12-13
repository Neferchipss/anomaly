class_name DotNumber
extends Label
## A number in Doto's dot-matrix digits: ammo, points, timers. Set `value`; `min_digits` pads with
## zeros. Size and colour are ordinary Label theme overrides.

const FONT := preload("res://ui/kit/fonts/dot_font.tres")

@export var value: int = 0:
	set(v):
		value = v
		_refresh()
@export var min_digits: int = 1:
	set(v):
		min_digits = v
		_refresh()


func _init() -> void:
	add_theme_font_override(&"font", FONT)
	add_theme_font_size_override(&"font_size", 40)
	add_theme_color_override(&"font_color", PlateArt.HOT)
	_refresh()


func _refresh() -> void:
	var digits: String = str(absi(value)).lpad(min_digits, "0")
	text = "-" + digits if value < 0 else digits
