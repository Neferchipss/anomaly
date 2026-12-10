extends Node3D
## Proof capture only: test arena + HUD with the card opened through `Events.level_completed`.

@export var level_id: StringName = &"level_1"


func _ready() -> void:
	# The screenshot rig is pausable by default; keep it ticking while the card pauses the tree.
	# Also works when spawned below the rig's target root (`spawn_scene` shots).
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == &"ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	# A proof run must never write to the player's own save.
	Progress._shared = Progress.new("user://progress_proof.cfg")
	Progress.shared().reset()
	Events.level_completed.emit.call_deferred(level_id, 161.4)
