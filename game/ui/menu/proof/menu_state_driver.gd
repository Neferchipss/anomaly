extends Node3D
## Proof-capture helper spawned by screenshot_rig.tscn as a child of MainMenu.
## Switches MainMenu into the requested subpanel so each proof shot captures cleanly.

## The level select proof reads its own file, never the player's save.
const PROOF_SAVE := "user://progress_proof.cfg"

@export_enum("main", "demos", "options", "levels", "credits", "credits_scrolled", "midgame") var target_panel: String = "main"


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
			# Two levels at different progress: a private Ledger, never the player's save.
			var ledger: Node = load("res://autoload/ledger.gd").new()
			ledger.autosave = false
			for i: int in range(10):
				ledger.report_salvage(&"level_1", StringName("s%d" % i))
			for i: int in range(3):
				ledger.report_remnant(&"level_1", StringName("r%d" % i))
			ledger.report_secret(&"level_1", &"open", false)
			ledger.report_contraband(&"level_1", &"dump")
			for i: int in range(4):
				ledger.report_salvage(&"level_2", StringName("s%d" % i))
			ledger.report_remnant(&"level_2", &"r0")
			menu.set("ledger", ledger)
			menu.call("open_levels")
		"midgame":
			var save := ConfigFile.new()
			save.set_value("level_1", "completed", true)
			save.set_value("level_1", "best_time", 161.4)
			save.save(PROOF_SAVE)
			menu.set("progress", Progress.new(PROOF_SAVE))
			menu.call("refresh_play_entry")
			menu.call("open_main")
		"credits", "credits_scrolled":
			menu.call("open_credits")
			if target_panel == "credits_scrolled":
				await get_tree().process_frame
				await get_tree().process_frame
				menu.call("get_credits_screen").call("scroll_by", 1100.0)
		_:
			if menu.has_method("open_main"):
				menu.call("open_main")
