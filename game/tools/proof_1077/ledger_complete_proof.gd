extends Node3D
## Proof helper for #1077, spawned by screenshot_rig.tscn as a child of MainMenu: a private,
## debug-filled Ledger one find short of 100% (or with that last find done), then the level select.

@export var last_find_done: bool = false


func _ready() -> void:
	call_deferred("_apply")


func _apply() -> void:
	var menu: Node = get_parent()
	var ledger: Node = load("res://autoload/ledger.gd").new()
	ledger.autosave = false
	var last: StringName = Progress.LEVELS[Progress.LEVELS.size() - 1]
	for level: StringName in Progress.LEVELS:
		for i: int in 12:
			ledger.report_salvage(level, StringName("s%d" % i))
		for i: int in 5:
			ledger.report_remnant(level, StringName("r%d" % i))
		ledger.report_secret(level, &"open", false)
		if level != last:
			ledger.report_secret(level, &"tool", true)
	for i: int in 6:
		ledger.report_contraband(Progress.LEVELS[i % 5], StringName("c%d" % i))
	if last_find_done:
		ledger.report_secret(last, &"tool", true)
	menu.set("ledger", ledger)
	menu.call("open_levels")
