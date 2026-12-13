extends Node3D
## #1952 proof: the real title menu with saves (CONTINUE, then NEW GAME and LOAD GAME), its LOAD GAME list
## (autosave, three slots, one damaged, two empty) and the real HUD's SAVED mark. Private save folder; the
## player's own saves are never touched. Shot 0 title, shot 1 slot list, shot 2 HUD mark (1280x720 each).

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const MenuScene := preload("res://ui/menu/main_menu.tscn")
const HudScene := preload("res://ui/hud/hud.tscn")
const DIR := "user://proof_1952_saves"

var _rig: Node
var _slots: Node
var _menu: Control
var _hud: CanvasLayer
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
	_slots = SaveSlotsScript.new()
	_slots.set(&"dir", DIR)
	_slots.set(&"file_paths", {"skills": "", "progress": "", "ledger": "", "feats": "", "bad_ideas": ""})
	_slots.set(&"change_scene", func(_path: String) -> Error: return OK)
	_save(0, "res://levels/level3/level_3.tscn", "l3_a2_killing_yard", ["l3_a1_checkpoint_rampart"], 3725.0)
	_save(1, "res://levels/level1/level_1.tscn", "l1_a2_windmill_basin", ["l1_a1_dry_cistern"], 512.0)
	_save(3, "res://levels/level2/level_2.tscn", "l2_a1_slanted_bazaar", [], 1490.0)
	var broken := FileAccess.open(_slots.call(&"slot_path", 4), FileAccess.WRITE)
	broken.store_string("{ damaged")
	broken.close()
	_menu = MenuScene.instantiate()
	_menu.set(&"save_slots", _slots)
	_menu.set(&"allow_scene_change", false)
	add_child(_menu)
	await get_tree().process_frame
	print("[save slots proof] play: ", (_menu.get_node(^"%PlayButton") as Button).text, ", newest slot: ",
			_slots.call(&"newest_slot"))


func _save(slot: int, level: String, arena: String, cleared: Array, seconds: float) -> void:
	_slots.set(&"level_path", level)
	_slots.set(&"arena_id", arena)
	_slots.get(&"cleared").assign(cleared)
	_slots.set(&"play_time_s", seconds)
	_slots.call(&"write_slot", slot, _slots.call(&"capture"))
	_slots.set(&"level_path", "")


func _physics_process(_delta: float) -> void:
	if _rig == null or _menu == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	if index == 1:
		_menu.call(&"open_load_game")
	elif index == 2:
		_menu.queue_free()
		_hud = HudScene.instantiate() as CanvasLayer
		add_child(_hud)
		var mark: Label = _hud.find_child("SavedMark", true, false) as Label
		mark.set(&"save_slots", _slots)
		mark.set(&"show_seconds", 60.0)
		mark.call(&"_on_saved", 0)
		print("[save slots proof] SAVED mark showing: ", mark.call(&"is_showing"))
