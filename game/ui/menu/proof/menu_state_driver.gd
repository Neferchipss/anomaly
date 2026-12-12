extends Node3D
## Proof-capture helper spawned by screenshot_rig.tscn as a child of MainMenu.
## Switches MainMenu into the requested subpanel so each proof shot captures cleanly.

## The level select proof reads its own file, never the player's save.
const PROOF_SAVE := "user://progress_proof.cfg"

@export_enum("main", "demos", "options", "levels", "credits", "credits_scrolled", "midgame", "pad_ledger_focus", "pad_rebind") var target_panel: String = "main"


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
		"levels", "pad_ledger_focus":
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
			if target_panel == "pad_ledger_focus":
				# Down to row 2, right onto its Ledger button: controller buttons only.
				_pad(JOY_BUTTON_DPAD_DOWN)
				_pad(JOY_BUTTON_DPAD_RIGHT)
		"pad_rebind":
			# Options -> BINDINGS -> reload's gamepad side -> A: listening for a button.
			menu.call("open_options")
			_pad(JOY_BUTTON_RIGHT_SHOULDER)
			var binds: Dictionary = menu.get_node("%OptionsMenu").get("_bind_buttons")
			var target: Control = binds["reload/kbm"]
			for i: int in range(40):
				if get_viewport().gui_get_focus_owner() == target:
					break
				_pad(JOY_BUTTON_DPAD_DOWN)
			_pad(JOY_BUTTON_DPAD_RIGHT)
			_pad(JOY_BUTTON_A)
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


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		get_tree().root.push_input(ev)
