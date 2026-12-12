extends Node
## Which device the player used last, so HUD prompts show the matching glyph.
## Same rule as `Player/Look`, kept here because the HUD never reads player nodes.

signal changed(gamepad: bool)

const GROUP: StringName = &"input_device"

var using_gamepad: bool = false


func _ready() -> void:
	# the device is still tracked in a paused menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.is_pressed():
		_set_gamepad(true)
	elif event is InputEventJoypadMotion:
		# the threshold keeps a drifting stick from taking over from the mouse
		if absf((event as InputEventJoypadMotion).axis_value) >= Tune.data.look_device_axis_threshold:
			_set_gamepad(true)
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		_set_gamepad(false)


func _set_gamepad(gamepad: bool) -> void:
	if gamepad == using_gamepad:
		return
	using_gamepad = gamepad
	changed.emit(gamepad)
