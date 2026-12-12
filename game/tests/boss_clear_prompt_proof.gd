extends Node3D
## Proof capture only (#1289): test arena + the real HUD, then `boss_defeated`, so the real `Skills`
## autoload pays the boss clear and the HUD prompt shows it. The player's save is left alone.


func _ready() -> void:
	# Spawned scenes sit below the rig's target root, so look up the whole chain.
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == "ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	Skills.save_path = "user://boss_clear_prompt_proof.cfg"
	Skills._paid.clear()
	Events.weapon_mode_changed.emit(&"rifle")
	Events.ammo_changed.emit(&"rifle", 28, 160)
	Events.boss_defeated.emit.call_deferred()
