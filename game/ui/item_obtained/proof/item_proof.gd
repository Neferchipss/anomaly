extends Node3D
## Proof driver for #1957: the ITEM OBTAINED screen for `item`, on a private `Progress`.

const SCREEN := preload("res://ui/item_obtained/item_obtained_screen.tscn")

@export var item: StringName = &"grapple"
@export var gamepad: bool = false


func _ready() -> void:
	# the screen pauses the tree; the screenshot rig above must keep running
	get_tree().current_scene.process_mode = Node.PROCESS_MODE_ALWAYS
	var path := "user://proof_item_obtained.cfg"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var screen: ItemObtainedScreen = SCREEN.instantiate()
	screen.progress = Progress.new(path)
	add_child(screen)
	screen.set_gamepad(gamepad)
	Events.tool_unlocked.emit(item)
