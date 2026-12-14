extends RefCounted
## #2239: on a fresh PC the big NEW GAME button (PLAY) plays the opening film before Level 1.

const MainMenuScene := preload("res://ui/menu/main_menu.tscn")
const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const LEVEL_1 := "res://levels/level1/level_1.tscn"
const DIR := "user://test_first_new_game_saves"
const PROGRESS := "user://test_first_new_game_progress.cfg"

var _failed: Array[String] = []
var _went_to: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _slots() -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	var files: Dictionary = {}
	for key: String in SaveSlotsScript.FILE_KEYS:
		files[key] = "user://test_first_new_game_%s.cfg" % key
	s.set(&"file_paths", files)
	s.set(&"reload_systems", func() -> void: pass)
	s.set(&"change_scene", func(path: String) -> Error:
		_went_to.append(path)
		return OK)
	return s


func _clean() -> void:
	var paths: Array[String] = [PROGRESS]
	for key: String in SaveSlotsScript.FILE_KEYS:
		paths.append("user://test_first_new_game_%s.cfg" % key)
	for path: String in paths:
		for file: String in [path, path + ".tmp", path + ".bak"]:
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)


func test_play_button_on_a_fresh_pc_plays_the_opening_then_level_1() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_clean()
	_went_to.clear()
	OpeningRun.preload_level = false
	OpeningRun.film_path = ""
	var slots: Node = _slots()
	var menu: Control = MainMenuScene.instantiate() as Control
	menu.set("save_slots", slots)
	menu.set("progress", Progress.new(PROGRESS))
	tree.root.add_child(menu)
	await tree.process_frame
	var play: Button = menu.get_node("%PlayButton") as Button
	if play.text != "NEW GAME":
		fail("a fresh PC should read NEW GAME, got '%s'" % play.text)
	play.pressed.emit()
	# A title theme still playing (another test file's) fades out before the opening starts.
	var began: int = Time.get_ticks_msec()
	while menu.call(&"get_opening") == null and Time.get_ticks_msec() - began < 8000:
		await tree.process_frame
	var run: OpeningRun = menu.call(&"get_opening")
	if run == null:
		fail("the first NEW GAME should play the opening")
	else:
		run.player.auto_advance = false
		if not _went_to.is_empty():
			fail("Level 1 should not start under the first panels, went %s" % [_went_to])
		run.player.skip()
		await tree.process_frame
		run._process(0.016)
		if _went_to != [LEVEL_1]:
			fail("after the opening NEW GAME should start Level 1, went %s" % [_went_to])
		if slots.call(&"is_empty", 0):
			fail("starting the game should write the autosave")
		if is_instance_valid(run):
			run.queue_free()
	menu.queue_free()
	slots.free()
	OpeningRun.preload_level = true
	OpeningRun.film_path = OpeningRun.FILM_PATH
	_clean()
	await tree.process_frame
