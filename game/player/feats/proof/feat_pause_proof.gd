extends Node3D
## Proof shot (#1870): the real Level 3 with its player, the Brute feat paid, and the pause menu open over it.
## Sets the tracker's paid list in memory only, so no save is written.

const LevelScene := preload("res://levels/level3/level_3.tscn")
const PauseScene := preload("res://ui/pause/pause_menu.tscn")


func _ready() -> void:
	# The pause below would freeze the rig too.
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == "ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	var tree: SceneTree = get_tree()
	var level: Node = LevelScene.instantiate()
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	tree.root.add_child.call_deferred(level)
	await level.ready
	tree.current_scene = level
	var tracker: FeatTracker = level.find_children("*", "FeatTracker", true, false)[0]
	tracker._done = {&"level_3": true}
	var menu: PauseMenu = level.find_children("*", "PauseMenu", true, false).pop_front()
	if menu == null:
		menu = PauseScene.instantiate()
		level.add_child(menu)
	menu.pause()
