extends Node3D
## Proof capture only: test arena + HUD with the ending opened through `Events.level_completed`.
## `unfinished` lists levels left without a time.

@export var unfinished: Array[StringName] = []

const TIMES: Dictionary[StringName, float] = {
	&"level_1": 161.4, &"level_2": 248.0, &"level_3": 305.7, &"level_4": 372.2, &"level_5": 298.0,
}


func _ready() -> void:
	# The screenshot rig is pausable by default; keep it ticking while the screen pauses the tree.
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == &"ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	# A proof run must never read or write the player's own save.
	var path: String = "user://progress_ending_proof.cfg"
	var cfg := ConfigFile.new()
	for id: StringName in TIMES:
		if not unfinished.has(id):
			cfg.set_value(id, "completed", true)
			cfg.set_value(id, "best_time", TIMES[id])
	cfg.save(path)
	Progress._shared = Progress.new(path)
	Events.level_completed.emit.call_deferred(&"level_5", 312.4)
