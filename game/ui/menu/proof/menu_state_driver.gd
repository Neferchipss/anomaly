extends Node3D
## Proof-capture helper spawned by screenshot_rig.tscn as a child of MainMenu.
## Switches MainMenu into the requested subpanel so each proof shot captures cleanly.

@export_enum("main", "demos", "options") var target_panel: String = "main"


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
		_:
			if menu.has_method("open_main"):
				menu.call("open_main")
