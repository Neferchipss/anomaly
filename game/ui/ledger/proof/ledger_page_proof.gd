extends Node3D
## Proof capture only (#656): the real main menu, Level 1's Ledger page with a mix of found and
## missing items, over private Ledger and Skills saves. Shot 0 is 1280x720, shot 1 is 2560x1440.

const MenuScene := preload("res://ui/menu/main_menu.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const PROGRESS := "user://ledger_page_proof_progress.cfg"
const SKILLS := "user://ledger_page_proof_skills.cfg"

var _rig: Node
var _menu: Control
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	DirAccess.remove_absolute(SKILLS)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS)
	add_child(skills)
	skills.call(&"award", &"fun:level_1", 1)
	var cfg := ConfigFile.new()
	cfg.set_value("level_1", "completed", true)
	cfg.save(PROGRESS)
	var ledger: Node = load("res://autoload/ledger.gd").new()
	ledger.autosave = false
	for i: int in range(7):
		ledger.report_salvage(&"level_1", StringName("s%d" % i))
	for id: StringName in [&"l1_boot", &"l1_work_card", &"l1_radio_battery"]:
		ledger.report_remnant(&"level_1", id)
	ledger.report_secret(&"level_1", &"open", false)
	_menu = MenuScene.instantiate()
	_menu.set(&"skills", skills)
	_menu.set(&"ledger", ledger)
	_menu.set(&"progress", Progress.new(PROGRESS))
	add_child(_menu)
	await get_tree().process_frame
	_menu.call(&"open_levels")
	var row: Node = _menu.get_node(^"%LevelsList").get_child(0)
	_menu.call(&"open_ledger_page", &"level_1", row)


func _physics_process(_delta: float) -> void:
	if _rig == null or _menu == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	get_window().size = Vector2i(2560, 1440) if index >= 1 else Vector2i(1280, 720)
