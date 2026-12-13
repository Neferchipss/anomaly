extends Node3D
## #1954 proof: the Tutorials page, or the Upgrades screen on one skill, with its live demo. The
## capture's `settle_frames` picks the moment.

@export var page_entry: StringName = &""
@export var skill: StringName = &""


func _ready() -> void:
	var path: String = "res://ui/tutorials/tutorials_screen.tscn" if page_entry != &"" \
			else "res://ui/skills/upgrades_screen.tscn"
	var screen: Node = (load(path) as PackedScene).instantiate()
	if page_entry != &"":
		screen.set(&"seen_path", "user://tutorials_proof.cfg")
	add_child(screen)
	screen.call(&"open")
	if page_entry != &"":
		(screen.call(&"button_for", page_entry) as Button).grab_focus()
	else:
		(screen.call(&"card", skill) as Button).grab_focus()
