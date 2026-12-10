extends Node3D
## Proof capture only: test arena + HUD with the real pause menu open.

const PauseMenuScript := preload("res://ui/pause/pause_menu.gd")

@export var mode: StringName = &"rifle"
@export var in_mag: int = 28
@export var reserve: int = 160

@onready var _pause_menu: PauseMenuScript = $Hud/PauseMenu as PauseMenuScript


func _ready() -> void:
	# ScreenshotRig is pausable by default; keep it ticking while SceneTree is truly paused.
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == "ScreenshotRig":
		parent_node.process_mode = Node.PROCESS_MODE_ALWAYS
	Events.weapon_mode_changed.emit(mode)
	Events.ammo_changed.emit(mode, in_mag, reserve)
	_pause_menu.call_deferred(&"pause")


## The shot camera's x picks the panel: x >= 5 shows the MAIN MENU confirm, anything else the plain menu.
func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or not _pause_menu.is_menu_open():
		return
	var want: bool = cam.global_position.x >= 5.0
	if want and not _pause_menu.is_confirm_open():
		_pause_menu.open_confirm(&"main_menu")
	elif not want and _pause_menu.is_confirm_open():
		_pause_menu.close_confirm()
