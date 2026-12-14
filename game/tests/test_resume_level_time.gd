extends RefCounted
## A resumed level keeps its clock (#2111). A save keeps the level exit's time; loading it sets the clock back, so
## finishing after CONTINUE sends the whole run, not only the part since the load. A save made before this has no
## clock: the finish then sends no time, the level still counts as completed and the best time stays as it was,
## and the level cleared card shows no time and no NEW BEST.
## Every save here is a temp file under user://; the real autoloads never see these saves.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const LevelExitScript := preload("res://levels/level1/level_exit.gd")
const ProgressScript := preload("res://player/progress.gd")
const SCREEN_SCENE := preload("res://ui/level_clear/level_clear_screen.tscn")

const DIR := "user://test_resume_time"
const PROGRESS := "user://test_resume_time_progress.cfg"
const LEVEL := "res://levels/level1/level_1.tscn"

var _failed: Array[String] = []
var _times: Array[float] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _clean() -> void:
	for q: String in [PROGRESS, PROGRESS + ".tmp", PROGRESS + ".bak"]:
		if FileAccess.file_exists(q):
			DirAccess.remove_absolute(q)
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)


## The real Skills hears the same Events; mute it so finishing here pays nothing into its save.
func _mute_real_skills(muted: bool) -> void:
	var real: Node = _tree().root.get_node_or_null(^"Skills")
	if real == null:
		return
	var handler := Callable(real, &"_on_level_completed")
	if muted and Events.level_completed.is_connected(handler):
		Events.level_completed.disconnect(handler)
	elif not muted and not Events.level_completed.is_connected(handler):
		Events.level_completed.connect(handler)


## A SaveSlots on a temp folder that never writes or changes scene.
func _slots() -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	var paths: Dictionary = {}
	for key: String in SaveSlotsScript.FILE_KEYS:
		paths[key] = DIR.path_join("none_%s.cfg" % key)  # Nothing there: the real saves are never read.
	paths["progress"] = PROGRESS
	s.set(&"file_paths", paths)
	s.set(&"autosave_enabled", false)
	s.set(&"reload_systems", func() -> void: pass)
	s.set(&"change_scene", func(_path: String) -> Error: return OK)
	return s


## A level with just its exit (always open), in the tree.
func _level(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = name
	var exit: Area3D = LevelExitScript.new()
	exit.name = "LevelExit"
	exit.set(&"level_id", &"level_1")
	root.add_child(exit)
	_tree().root.add_child(root)
	return root


func _exit_of(root: Node) -> Area3D:
	return root.get_node(^"LevelExit") as Area3D


## Walks a player into the exit and returns the time it sent (or -2 if it sent none).
func _finish(root: Node) -> float:
	_times.clear()
	var player := CharacterBody3D.new()
	player.add_to_group(&"player")
	root.add_child(player)
	_exit_of(root).call(&"_try_finish", player)
	return _times[0] if not _times.is_empty() else -2.0


func _on_level_completed(_id: StringName, time_sec: float) -> void:
	_times.append(time_sec)


func _drop(node: Node) -> void:
	if node == null:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _begin() -> Progress:
	_clean()
	_mute_real_skills(true)
	Events.level_completed.connect(_on_level_completed)
	return ProgressScript.new(PROGRESS)


func _end(progress: Progress) -> void:
	if Events.level_completed.is_connected(progress._on_level_completed):
		Events.level_completed.disconnect(progress._on_level_completed)
	Events.level_completed.disconnect(_on_level_completed)
	_mute_real_skills(false)
	_clean()


func test_resume_keeps_the_level_clock() -> void:
	var progress: Progress = _begin()
	var tree: SceneTree = _tree()
	var old_scene: Node = tree.current_scene
	var playing: Node3D = _level("PlayedLevel")
	tree.current_scene = playing
	_exit_of(playing).set(&"elapsed_s", 300.0)
	var slots: Node = _slots()
	slots.set(&"level_path", LEVEL)
	var data: Dictionary = slots.call(&"capture")
	tree.current_scene = old_scene
	_drop(playing)
	if float(data.get("level_time_s", 0.0)) < 300.0:
		fail("the save keeps %s as the level time, expected 300" % str(data.get("level_time_s")))

	var resumed: Node3D = _level("ResumedLevel")
	slots.call(&"apply_resume", resumed, data)
	var exit: Area3D = _exit_of(resumed)
	if float(exit.get(&"elapsed_s")) < 300.0:
		fail("after loading, the level clock is %.1f, expected at least 300" % float(exit.get(&"elapsed_s")))
	var sent: float = _finish(resumed)
	if sent < 300.0:
		fail("finishing after CONTINUE sent %.1f s, expected at least 300" % sent)
	if progress.best_time(&"level_1") < 300.0:
		fail("best time %.1f, expected the whole run (at least 300)" % progress.best_time(&"level_1"))
	_drop(resumed)
	_drop(slots)
	_end(progress)


func test_old_save_without_a_clock_keeps_the_best_time() -> void:
	var progress: Progress = _begin()
	Events.level_completed.emit(&"level_1", 200.0)  # An earlier full run.
	var slots: Node = _slots()
	var resumed: Node3D = _level("OldSaveLevel")
	slots.call(&"apply_resume", resumed, {"level": LEVEL, "arena": "", "cleared": [], "checkpoint": {}})
	_exit_of(resumed).set(&"elapsed_s", 40.0)  # Only the part after the load.
	var sent: float = _finish(resumed)
	if sent > 0.0:
		fail("an old save sent %.1f s as the level time; it must send no time" % sent)
	if not progress.is_completed(&"level_1"):
		fail("the level must still count as completed")
	if absf(progress.best_time(&"level_1") - 200.0) > 0.01:
		fail("the best time became %.1f; it must stay 200" % progress.best_time(&"level_1"))
	_drop(resumed)

	# A level never finished before: completed, with no best time.
	var fresh: Progress = ProgressScript.new(PROGRESS + ".fresh.cfg")
	fresh.reset()
	var again: Node3D = _level("OldSaveFirstClear")
	slots.call(&"apply_resume", again, {"level": LEVEL, "arena": "", "cleared": [], "checkpoint": {}})
	_exit_of(again).set(&"elapsed_s", 25.0)
	_finish(again)
	if not fresh.is_completed(&"level_1") or fresh.best_time(&"level_1") != ProgressScript.NO_TIME:
		fail("a first clear from an old save: completed %s, best %.1f (expected completed, no time)"
				% [fresh.is_completed(&"level_1"), fresh.best_time(&"level_1")])
	Events.level_completed.disconnect(fresh._on_level_completed)
	for q: String in [PROGRESS + ".fresh.cfg", PROGRESS + ".fresh.cfg.tmp", PROGRESS + ".fresh.cfg.bak"]:
		if FileAccess.file_exists(q):
			DirAccess.remove_absolute(q)
	_drop(again)
	_drop(slots)
	_end(progress)


func test_clear_card_shows_no_time_and_no_new_best_for_an_old_save() -> void:
	var tree: SceneTree = _tree()
	Progress.shared().reset()
	tree.paused = false
	var screen := SCREEN_SCENE.instantiate() as LevelClearScreen
	screen.allow_scene_change = false
	screen.scene_exists = func(_path: String) -> bool: return false
	tree.root.add_child(screen)
	await tree.process_frame
	Events.level_completed.emit(&"level_1", ProgressScript.NO_TIME)
	await tree.process_frame
	if not screen.is_open():
		fail("the card must still open for a completed level")
	var time_text: String = (screen.get_node("%TimeLabel") as Label).text
	if time_text != "--:--":
		fail("the card shows %s as the time; it must show no time" % time_text)
	var best_text: String = (screen.get_node("%BestLabel") as Label).text
	if best_text != "--:--":
		fail("the card shows %s as the best; a run with no time is no record" % best_text)
	if (screen.get_node("%NewBestLabel") as Label).visible:
		fail("the card must not say NEW BEST for a run with no time")
	screen.go_to_main_menu()
	tree.paused = false
	screen.get_parent().remove_child(screen)
	screen.free()
	Progress.shared().reset()
