extends PanelContainer
## "<key> GRAPPLE" chip under the screen centre third, shown only while the grapple has a target
## (`grapple_target_changed`, wired by hud.gd).

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const GRAPPLE_ACTION := &"grapple"

var _gamepad: bool = false

@onready var _key_label: Label = %GrappleKeyLabel


func _ready() -> void:
	visible = false


func set_target(point: Node3D) -> void:
	visible = point != null
	if visible:
		refresh_glyph()


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	refresh_glyph()


func refresh_glyph() -> void:
	_key_label.text = InputGlyphsScript.get_action_label(GRAPPLE_ACTION, _gamepad)


func get_glyph() -> String:
	return _key_label.text
