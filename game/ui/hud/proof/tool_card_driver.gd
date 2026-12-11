extends Node3D
## Proof driver for #833: points the HUD's ToolGetCard at a private Progress (never the real save),
## then fires `tool_unlocked` for `tool` so the card shows.

@export var tool: StringName = &"grapple"
@export var gamepad: bool = false


func _ready() -> void:
	var path := "user://proof_tool_card.cfg"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	for node: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node is ToolGetCard:
			(node as ToolGetCard).progress = Progress.new(path)
			(node as ToolGetCard).set_gamepad(gamepad)
	Events.tool_unlocked.emit(tool)
