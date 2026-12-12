extends Node3D
## Proof driver for #1290: points the HUD's FirstUseHints at a private Progress (never the real
## save), then shows `hint`.

@export var hint: StringName = &"parry"
@export var gamepad: bool = false


func _ready() -> void:
	var path := "user://proof_first_use_hint.cfg"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	for node: Node in get_tree().root.find_children("*", "Label", true, false):
		if node is FirstUseHints:
			var hints: FirstUseHints = node
			hints.progress = Progress.new(path)
			hints.set_gamepad(gamepad)
			hints.try_show(hint)
