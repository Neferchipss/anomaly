extends Node3D
## Proof capture only: test arena + HUD. `show_pause` opens the pause menu on a chosen level's feat,
## otherwise an arena clear awards 2 skill points so the prompt shows.

@export var show_pause: bool = false
@export var level_id: StringName = &"level_2"


func _ready() -> void:
	# Spawned scenes sit below the rig's target root, so look up the whole chain.
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == "ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	Events.weapon_mode_changed.emit(&"rifle")
	Events.ammo_changed.emit(&"rifle", 28, 160)
	if show_pause:
		var menu: PauseMenu = $Hud/PauseMenu as PauseMenu
		menu.level_id = level_id
		menu.call_deferred(&"pause")
	else:
		Events.skill_point_awarded.emit.call_deferred(&"arena:proof", 2)
