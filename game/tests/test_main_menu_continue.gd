extends RefCounted
## #835: PLAY reads NEW GAME / CONTINUE · LEVEL n / PLAY AGAIN from the save, and the DEMOS entry is dev-only.

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const SAVE := "user://test_main_menu_continue.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _progress(done: Array[StringName]) -> Progress:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	var p := Progress.new(SAVE)
	for id: StringName in done:
		Events.level_completed.emit(id, 60.0)
	return p


func _spawn(p: Progress, demos: bool) -> Control:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	menu.set("progress", p)
	menu.set("_force_demos", 1 if demos else 0)
	tree.root.add_child(menu)
	await tree.process_frame
	return menu


func _despawn(menu: Node) -> void:
	menu.get_parent().remove_child(menu)
	menu.free()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func test_new_game_with_empty_progress() -> void:
	var menu: Control = await _spawn(_progress([]), false)
	var btn: Button = menu.get_node("%PlayButton") as Button
	if btn.text != "NEW GAME":
		fail("empty save should read NEW GAME, got '%s'" % btn.text)
	if not String(menu.call("get_play_scene_path")).ends_with("level_1.tscn"):
		fail("NEW GAME should start level_1.tscn")
	_despawn(menu)


func test_continue_after_level_one() -> void:
	var menu: Control = await _spawn(_progress([&"level_1"]), false)
	var btn: Button = menu.get_node("%PlayButton") as Button
	if btn.text != "CONTINUE · LEVEL 2":
		fail("Level 1 done should read 'CONTINUE · LEVEL 2', got '%s'" % btn.text)
	if not String(menu.call("get_play_scene_path")).ends_with("level_2.tscn"):
		fail("CONTINUE should return level_2.tscn, got %s" % menu.call("get_play_scene_path"))
	_despawn(menu)


func test_play_again_when_all_done() -> void:
	var all: Array[StringName] = []
	all.assign(Progress.LEVELS)
	var menu: Control = await _spawn(_progress(all), false)
	var btn: Button = menu.get_node("%PlayButton") as Button
	if btn.text != "PLAY AGAIN":
		fail("all done should read PLAY AGAIN, got '%s'" % btn.text)
	if not String(menu.call("get_play_scene_path")).ends_with("level_1.tscn"):
		fail("PLAY AGAIN should start level_1.tscn")
	_despawn(menu)


func test_demos_hidden_without_debug_or_flag() -> void:
	var menu: Control = await _spawn(_progress([]), false)
	if menu.find_child("DemosButton", true, false) != null:
		fail("DemosButton must not be in the tree")
	if menu.find_child("DemosPanel", true, false) != null:
		fail("DemosPanel must not be in the tree")
	var level_btn: Control = menu.get_node("%LevelSelectButton") as Control
	var options_btn: Control = menu.get_node("%OptionsButton") as Control
	var upgrades_btn: Control = menu.get_node("%UpgradesButton") as Control
	if upgrades_btn.find_valid_focus_neighbor(SIDE_BOTTOM) != options_btn:
		fail("Upgrades bottom neighbour should skip the hidden DEMOS and be Options")
	if options_btn.find_valid_focus_neighbor(SIDE_TOP) != upgrades_btn:
		fail("Options top neighbour should be Upgrades")
	if level_btn.find_valid_focus_neighbor(SIDE_BOTTOM) != upgrades_btn:
		fail("Level select bottom neighbour should be Upgrades")
	_despawn(menu)


func test_demos_present_with_flag() -> void:
	var menu: Control = await _spawn(_progress([]), true)
	if menu.find_child("DemosButton", true, false) == null:
		fail("DemosButton should exist with demos enabled")
	var options_btn: Control = menu.get_node("%OptionsButton") as Control
	if options_btn.find_valid_focus_neighbor(SIDE_TOP) != menu.get_node("%DemosButton"):
		fail("Options top neighbour should be DemosButton when shown")
	_despawn(menu)
