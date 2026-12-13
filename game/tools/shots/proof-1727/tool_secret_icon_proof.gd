extends Node3D
## #1727 proof: the real main menu opens Level 1's Ledger page with both Secrets found, the Tool
## Secret under its real id `l1_tool`, and the grapple owned, so the Tool Secret shows its tool icon.
## Private Ledger and Skills saves; shot 0 is 1280x720, shot 1 is 2560x1440.

const MenuScene := preload("res://ui/menu/main_menu.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const PROGRESS := "user://tool_secret_icon_proof_progress.cfg"
const SKILLS := "user://tool_secret_icon_proof_skills.cfg"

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
	skills.call(&"_give_tool", &"grapple")
	var cfg := ConfigFile.new()
	cfg.set_value("level_1", "completed", true)
	cfg.save(PROGRESS)
	var ledger: Node = load("res://autoload/ledger.gd").new()
	ledger.autosave = false
	for i: int in range(4):
		ledger.report_salvage(&"level_1", StringName("s%d" % i))
	ledger.report_secret(&"level_1", &"l1_open", false)
	ledger.report_secret(&"level_1", &"l1_tool", true)
	_menu = MenuScene.instantiate()
	_menu.set(&"skills", skills)
	_menu.set(&"ledger", ledger)
	_menu.set(&"progress", Progress.new(PROGRESS))
	add_child(_menu)
	await get_tree().process_frame
	_menu.call(&"open_levels")
	var row: Node = _menu.get_node(^"%LevelsList").get_child(0)
	_menu.call(&"open_ledger_page", &"level_1", row)
	await get_tree().process_frame
	var icons: Array[Node] = _menu.find_children("ToolIcon", "Label", true, false)
	print("[tool secret proof] grapple owned: ", skills.call(&"is_tool_available", &"grapple"), ", tool icons shown: ", icons.size())


func _physics_process(_delta: float) -> void:
	if _rig == null or _menu == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	get_window().size = Vector2i(2560, 1440) if index >= 1 else Vector2i(1280, 720)
