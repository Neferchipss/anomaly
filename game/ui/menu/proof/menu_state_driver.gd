extends Node3D
## Proof-capture helper spawned by screenshot_rig.tscn as a child of MainMenu.
## Switches MainMenu into the requested subpanel so each proof shot captures cleanly.

## The level select proof reads its own file, never the player's save.
const PROOF_SAVE := "user://progress_proof.cfg"

@export_enum("main", "demos", "options", "levels") var target_panel: String = "main"


func _ready() -> void:
	call_deferred("_apply_panel")


func _apply_panel() -> void:
	var menu: Node = get_parent()
	if menu == null:
		return
	match target_panel:
		"demos":
			if menu.has_method("open_demos"):
				menu.call("open_demos")
		"options":
			if menu.has_method("open_options"):
				menu.call("open_options")
		"levels":
			var cfg := ConfigFile.new()
			cfg.set_value("level_1", "completed", true)
			cfg.set_value("level_1", "best_time", 161.4)
			cfg.save(PROOF_SAVE)
			menu.set("progress", Progress.new(PROOF_SAVE))
			menu.call("open_levels")
		_:
			if menu.has_method("open_main"):
				menu.call("open_main")
