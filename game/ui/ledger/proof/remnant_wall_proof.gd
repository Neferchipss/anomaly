extends Node3D
## Proof capture only (#1075): the Ledger page's Remnants board. Shots 0-1: Level 1 with 2/5 found
## (1280x720, 2560x1440); shots 2-3: Level 2 with 5/5 found.

const PageScene := preload("res://ui/ledger/ledger_page.tscn")
const SkillsScript := preload("res://autoload/skills.gd")

var _rig: Node
var _page: Control
var _applied: int = -1
var _ledger: Node


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", "user://remnant_wall_proof_skills.cfg")
	add_child(skills)
	_ledger = load("res://autoload/ledger.gd").new()
	_ledger.autosave = false
	for id: StringName in [&"l1_boot", &"l1_work_card"]:
		_ledger.report_remnant(&"level_1", id)
	for id: StringName in [&"l2_tin_cup", &"l2_spectacles", &"l2_key_ring", &"l2_spoon", &"l2_dog_tag"]:
		_ledger.report_remnant(&"level_2", id)
	_page = PageScene.instantiate()
	_page.set("ledger", _ledger)
	_page.set("skills", skills)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_page)
	await get_tree().process_frame
	_page.call(&"open", &"level_1", "Abandoned Outskirts")


func _physics_process(_delta: float) -> void:
	if _rig == null or _page == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	get_window().size = Vector2i(2560, 1440) if index % 2 == 1 else Vector2i(1280, 720)
	if index >= 2:
		_page.call(&"open", &"level_2", "Outpost 1")
