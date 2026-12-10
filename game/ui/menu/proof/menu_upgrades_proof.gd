extends Node3D
## Proof capture only (#711): the real main menu over a private `Skills` save with 2 free points.
## Follows the screenshot rig's shot index: 0 menu, 1 Upgrades open (both 1280x720), 2 and 3 the same at 2560x1440.

const MenuScene := preload("res://ui/menu/main_menu.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const PATH := "user://menu_upgrades_proof.cfg"

var _rig: Node
var _menu: Control
var _skills: Node
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	DirAccess.remove_absolute(PATH)
	_skills = SkillsScript.new()
	_skills.set(&"save_path", PATH)
	add_child(_skills)
	_skills.call(&"award", &"proof", 3)
	_skills.call(&"buy", &"quick_hands")
	_menu = MenuScene.instantiate()
	_menu.set(&"skills", _skills)
	add_child(_menu)
	# Keyboard focus visible on the new button.
	await get_tree().process_frame
	(_menu.get_node(^"%UpgradesButton") as Button).grab_focus()


func _physics_process(_delta: float) -> void:
	if _rig == null or _menu == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	var big: bool = index >= 2
	get_window().size = Vector2i(2560, 1440) if big else Vector2i(1280, 720)
	var screen: Node = _menu.get_node(^"%UpgradesScreen")
	if index % 2 == 1:
		_menu.call(&"open_upgrades")
	elif screen.call(&"is_open"):
		screen.call(&"close")
