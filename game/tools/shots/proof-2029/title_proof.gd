extends Node3D
## #2029 proof: splash, title, save slots (LOAD GAME), NEW GAME confirm and Credits, one shot each, over a
## private save folder. Also prints the GPU time of the title's frame.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const MenuScene := preload("res://ui/menu/main_menu.tscn")
const SplashScene := preload("res://ui/splash/splash.tscn")
const DIR := "user://proof_2029_saves"

var _rig: Node
var _menu: Control
var _splash: CanvasLayer
var _applied := -1
var _frames := 0


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
	var slots: Node = SaveSlotsScript.new()
	slots.set(&"dir", DIR)
	slots.set(&"file_paths", {"skills": "", "progress": "", "ledger": "", "feats": "", "bad_ideas": ""})
	slots.set(&"change_scene", func(_path: String) -> Error: return OK)
	_save(slots, 0, "res://levels/level2/level_2.tscn", "l2_a1_slanted_bazaar", 3725.0)
	_save(slots, 1, "res://levels/level1/level_1.tscn", "l1_a2_windmill_basin", 512.0)
	_save(slots, 3, "res://levels/level3/level_3.tscn", "l3_a2_killing_yard", 1490.0)
	_menu = MenuScene.instantiate()
	_menu.set(&"save_slots", slots)
	_menu.set(&"allow_scene_change", false)
	add_child(_menu)
	_splash = SplashScene.instantiate()
	add_child(_splash)
	(_splash.get_node(^"Hold") as Timer).stop()


func _save(slots: Node, slot: int, level: String, arena: String, seconds: float) -> void:
	slots.set(&"level_path", level)
	slots.set(&"arena_id", arena)
	slots.set(&"play_time_s", seconds)
	slots.call(&"write_slot", slot, slots.call(&"capture"))
	slots.set(&"level_path", "")


func _physics_process(_delta: float) -> void:
	if _rig == null or _menu == null:
		return
	_frames += 1
	var index: int = int(_rig.get(&"_shot_index"))
	if index == 1 and _frames % 30 == 0:
		var rid: RID = (_menu.get_node(^"BackdropContainer/BackdropViewport") as SubViewport).get_viewport_rid()
		var root: RID = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		RenderingServer.viewport_set_measure_render_time(root, true)
		print("[2029] gpu ms backdrop=%.2f root=%.2f" % [RenderingServer.viewport_get_measured_render_time_gpu(rid),
				RenderingServer.viewport_get_measured_render_time_gpu(root)])
	if index == _applied or index < 0:
		return
	_applied = index
	match index:
		1:
			_splash.queue_free()
			(_menu.get_node(^"%PlayButton") as Button).grab_focus()
		2:
			_menu.call(&"open_load_game")
		3:
			(_menu.call(&"get_load_panel") as SaveSlotsPanel).close()
			_menu.call(&"ask_new_game")
		4:
			(_menu.call(&"get_load_panel") as SaveSlotsPanel).close()
			_menu.call(&"open_credits")
