extends Node3D
## Proof helper for #1507, spawned by screenshot_rig.tscn as a child of MainMenu: Levels 1-3 finished, so the
## level select shows them and the open boss row.

const SAVE := "user://proof_1507_progress.cfg"


func _ready() -> void:
	call_deferred("_apply")


func _apply() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", Progress.FORMAT)
	var times: Array[float] = [402.0, 388.0, 415.0]
	for i: int in times.size():
		cfg.set_value(Progress.LEVELS[i], "completed", true)
		cfg.set_value(Progress.LEVELS[i], "best_time", times[i])
	cfg.save(SAVE)
	var menu: Node = get_parent()
	menu.set("progress", Progress.new(SAVE))
	menu.call("open_levels")
