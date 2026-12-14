extends PanelContainer
## "<key> GRAPPLE" chip under the screen centre third, shown only while the grapple has a target
## (`grapple_target_changed`, wired by hud.gd).

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const GRAPPLE_ACTION := &"grapple"

const REASON_TEXT := {&"too_far": "TOO FAR", &"blocked": "BLOCKED", &"locked": "RELOADING"}
const CHIP_TIME_S := 0.6

var _gamepad: bool = false
var _has_target: bool = false
var _chip_left: float = 0.0
var _hooked_to: Node = null

@onready var _key_label: Label = %GrappleKeyLabel
@onready var _verb_label: Label = $Row/VerbLabel
@onready var _key_chip: Control = $Row/KeyChip


func _ready() -> void:
	HudPlate.behind(self, &"enamel", Vector4(20, 4, 24, 4), false, 7)
	visible = false


func _process(delta: float) -> void:
	if _hooked_to == null or not is_instance_valid(_hooked_to):
		var found: Node = get_tree().get_first_node_in_group(&"grapple_ability")
		if found != null and found.has_signal(&"press_failed"):
			_hooked_to = found
			found.connect(&"press_failed", show_failure)
	if _chip_left > 0.0:
		_chip_left -= delta
		if _chip_left <= 0.0:
			_chip_left = 0.0
			_show_normal()


func set_target(point: Node3D) -> void:
	_has_target = point != null
	if _chip_left > 0.0:
		return
	_show_normal()


func _show_normal() -> void:
	_key_chip.visible = true
	_verb_label.text = "GRAPPLE"
	visible = _has_target
	if visible:
		refresh_glyph()


## Failed press: a 0.6 s chip with the reason (`too_far`, `blocked`, `locked`); other reasons show nothing.
func show_failure(reason: StringName) -> void:
	if not REASON_TEXT.has(reason):
		return
	_key_chip.visible = false
	_verb_label.text = REASON_TEXT[reason]
	_chip_left = CHIP_TIME_S
	visible = true


func get_chip_text() -> String:
	return _verb_label.text if _chip_left > 0.0 else ""


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	refresh_glyph()


func refresh_glyph() -> void:
	_key_label.text = InputGlyphsScript.get_action_label(GRAPPLE_ACTION, _gamepad)


func get_glyph() -> String:
	return _key_label.text
