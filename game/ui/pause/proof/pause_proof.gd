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
