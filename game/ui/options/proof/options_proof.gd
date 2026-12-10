extends Node3D
## Proof capture only: test arena + the real pause menu with Options open. Each shot's
## camera x (0..7) picks the state, so one spec captures every section.

const SettingsScript := preload("res://ui/options/settings.gd")

@onready var _pause_menu: CanvasLayer = $PauseMenu
var _state: int = -1


func _ready() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == "ScreenshotRig":
		parent_node.process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Never write to the player's own settings while capturing.
	SettingsScript.shared().path = "user://settings_proof.cfg"
	SettingsScript.shared().reset_bindings()
	_pause_menu.call_deferred(&"open_options")


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or roundi(camera.global_position.x) == _state:
		return
	var options: CanvasLayer = _pause_menu.get_node("%OptionsMenu")
	if not options.is_open():
		return
	_state = roundi(camera.global_position.x)
	options.cancel_rebind()
	match _state:
		0, 1, 2, 3:
			options.show_tab(_state)
		6:
			options.show_tab(4)  # AUDIO
		7:
			options.show_tab(0)
			options._reset_buttons[0].grab_focus()
			options._reset_buttons[0].pressed.emit()  # armed
		4:
			options.show_tab(1)
			options.start_rebind(&"jump", &"kbm")
		5:
			options.show_tab(1)
			options.start_rebind(&"jump", &"kbm")
			options.offer_event(SettingsScript.decode_event("key:%d" % KEY_Q))
