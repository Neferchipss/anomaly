extends Node3D
## Proof capture only (#1086): the real main menu, then its Upgrades screen, each once with keyboard
## hints and once with pad hints. Shot index: 0 menu keys, 1 menu pad, 2 Upgrades keys, 3 Upgrades pad.

const MenuScene := preload("res://ui/menu/main_menu.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const PATH := "user://hints_proof.cfg"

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


func _physics_process(_delta: float) -> void:
	if _rig == null or _menu == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	if index >= 2:
		_menu.call(&"open_upgrades")
	if index % 2 == 1:
		var ev := InputEventJoypadButton.new()
		ev.button_index = JOY_BUTTON_X
		ev.pressed = true
		get_tree().root.push_input(ev)
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_F13
		key.pressed = true
		get_tree().root.push_input(key)
