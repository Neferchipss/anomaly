extends Node3D
## Proof stub for #227: emits the satchel, grapple and Rage signals (the abilities are not needed)
## and feeds one real input event so the prompts pick that device's glyphs.

@export var satchels: int = 2
@export var gamepad: bool = false


func _ready() -> void:
	Events.weapon_mode_changed.emit(&"rifle")
	Events.ammo_changed.emit(&"rifle", 32, 160)
	Events.player_health_changed.emit(85.0, 100.0)
	Events.rage_ended.emit()
	Events.rage_changed.emit(100.0)
	Events.satchels_changed.emit(satchels)
	Events.grapple_target_changed.emit(self)
	if gamepad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_BACK
		button.pressed = true
		Input.parse_input_event(button)
	else:
		var key := InputEventKey.new()
		key.pressed = true
		Input.parse_input_event(key)
