extends Node3D
## Proof capture only: the real Level 2 with the pause menu its HUD now carries, opened.


func _ready() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == "ScreenshotRig":
		parent_node.process_mode = Node.PROCESS_MODE_ALWAYS
	var menus: Array[Node] = find_children("*", "PauseMenu", true, false)
	if not menus.is_empty():
		menus[0].call_deferred(&"pause")
