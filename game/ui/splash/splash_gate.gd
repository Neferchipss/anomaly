extends Node
## Autoload `Splash`: puts the DEADPUMP splash over the title, once per launch. Returning to the
## title later, or starting on any other scene (tools, proofs, smoke test), shows nothing.

const MouseOwnerScript := preload("res://ui/mouse/mouse_owner.gd")
const MENU_PATH := "res://ui/menu/main_menu.tscn"
const SPLASH_SCENE := "res://ui/splash/splash.tscn"

var _shown: bool = false


func _ready() -> void:
	MouseOwnerScript.install(self)
	if DisplayServer.get_name() == "headless" or "--smoke" in OS.get_cmdline_user_args():
		return
	# The main scene is not current yet while the autoloads get ready.
	await get_tree().process_frame
	var scene: Node = get_tree().current_scene
	if scene != null:
		maybe_show(scene.scene_file_path)


## The splash if `scene_path` is the title and none was shown yet, else null.
func maybe_show(scene_path: String) -> Node:
	if _shown or scene_path != MENU_PATH:
		return null
	_shown = true
	var splash: Node = (load(SPLASH_SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(splash)
	return splash
