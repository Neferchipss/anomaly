extends Node3D
## Proof-capture helper spawned by screenshot_rig.tscn as a child of MainMenu.
## Switches MainMenu into the requested subpanel so each proof shot captures cleanly.

## The level select proof reads its own file, never the player's save.
const PROOF_SAVE := "user://progress_proof.cfg"

@export_enum("main", "demos", "options", "levels", "credits", "credits_scrolled", "midgame", "pad_ledger_focus", "pad_rebind", "levels_max") var target_panel: String = "main"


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
			cfg.set_value("meta", "format", Progress.FORMAT)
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
		"levels_max":
			# The worst case for the cards (#2126): every level finished at 99:59, every count full
			# with its tick, Contraband found, the Point earned and both badges on every level.
			var full := ConfigFile.new()
			full.set_value("meta", "format", Progress.FORMAT)
			for id: StringName in Progress.LEVELS:
				full.set_value(String(id), "completed", true)
				full.set_value(String(id), "best_time", 5999.0)
			full.save(PROOF_SAVE)
			menu.set("progress", Progress.new(PROOF_SAVE))
			var full_ledger: Node = load("res://autoload/ledger.gd").new()
			full_ledger.autosave = false
			var ideas: Node = load("res://systems/bad_ideas/bad_ideas.gd").new()
			ideas.autosave = false
			ideas.debug_override = true
			var badges: Dictionary = {}
			for id: String in Ledger.LEVEL_IDS:
				var totals: Dictionary = Ledger.totals(StringName(id))
				for i: int in range(int(totals["salvage"])):
					full_ledger.report_salvage(StringName(id), StringName("s%d" % i))
				for i: int in range(int(totals["remnants"])):
					full_ledger.report_remnant(StringName(id), StringName("r%d" % i))
				for i: int in range(int(totals["secrets"])):
					full_ledger.report_secret(StringName(id), StringName("x%d" % i), i == 0)
				full_ledger.report_contraband(StringName(id), &"dump")
				badges[id] = ["dead_weight", "paper_skin"]
			ideas.set("_badges", badges)
			menu.set("ledger", full_ledger)
			for row: Node in menu.get("_level_rows"):
				row.set("bad_ideas", ideas)
			menu.call("open_levels")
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
