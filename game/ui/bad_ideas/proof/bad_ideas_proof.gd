extends Node3D
## Proof capture only (#1069): the real main menu with Level 1 finished and two Looks ideas unlocked
## (Ink Only on, Red Ink Everywhere off, the rest locked). Shot 0 is the level select row with its
## Bad Ideas button, shot 1 the card at 1280x720, shot 2 the card at 2560x1440. Private saves only.

const MenuScene := preload("res://ui/menu/main_menu.tscn")
const PROGRESS := "user://bad_ideas_proof_progress.cfg"
const SAVE := "user://bad_ideas_proof.json"

var _rig: Node
var _menu: Control
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	var cfg := ConfigFile.new()
	cfg.set_value("level_1", "completed", true)
	cfg.save(PROGRESS)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	BadIdeas.save_path = SAVE
	BadIdeas.autosave = false
	BadIdeas.reset()
	BadIdeas.on_contraband(&"level_1", &"c1")
	BadIdeas.on_contraband(&"level_1", &"c2")
	BadIdeas.set_active(&"ink_only", true)
	_menu = MenuScene.instantiate()
	_menu.set(&"progress", Progress.new(PROGRESS))
	add_child(_menu)
	await get_tree().process_frame
	_menu.call(&"open_levels")


func _physics_process(_delta: float) -> void:
	if _rig == null or _menu == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	get_window().size = Vector2i(2560, 1440) if index >= 2 else Vector2i(1280, 720)
	if index >= 1:
		var row: Node = _menu.get_node(^"%LevelsList").get_child(0)
		if get_tree().root.find_children("*", "Control", false, false).any(func(c: Node) -> bool: return c is BadIdeasPanel and c.visible):
			return
		row.call(&"open_bad_ideas")
