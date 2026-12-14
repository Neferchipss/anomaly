extends Node3D
## Proof capture only (#2298): the Level Clear card with Upgrades opened over it.


func _ready() -> void:
	# The screenshot rig is pausable by default; keep it ticking while the card pauses the tree.
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == &"ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	# A proof run must never write to the player's own save.
	Progress._shared = Progress.new("user://progress_proof.cfg")
	Progress.shared().reset()
	var card := (load("res://ui/level_clear/level_clear_screen.tscn") as PackedScene).instantiate() as LevelClearScreen
	add_child(card)
	card.open.call_deferred(&"level_1", 161.4)
	card.open_upgrades.call_deferred()
