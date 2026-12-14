extends Node3D
## #2034 proof: the real loading screen for `level_number` with its picture, plates and a tip, the weld
## drawn up to `progress`. For `tools/screenshot_rig.tscn` (`spawn_scene`).

@export var level_number: int = 2
@export var progress: float = 0.7


func _ready() -> void:
	var screen: LoadingScreen = (load(LoadingScreen.SCENE_PATH_LOADING) as PackedScene).instantiate()
	add_child(screen)
	var catalog: Array = (load("res://ui/menu/main_menu.gd") as GDScript).get(&"LEVEL_CATALOG")
	screen.show_level({"number": level_number, "name": String(catalog[level_number - 1]["name"])})
	screen.start_tips([&"grapple"], false)
	screen.set_active(false)
	screen.set_progress(progress)
