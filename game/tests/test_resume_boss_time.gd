extends RefCounted
## #2127: CONTINUE at the boss keeps the stage's clock, in the same `level_time_s` key as a level exit's (#2111).
## A save without it sends no time, and stays without it when saved again after loading.
## Uses the real boss stage; every save here stays in memory or in a temp folder under user://.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const SCENE_PATH := "res://levels/boss/boss_stage.tscn"
const DIR := "user://test_resume_boss_time"

var _failed: Array[String] = []
var _times: Array[float] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_save_at_200_s_finishes_at_230_s() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var slots: Node = _slots()
	var data: Dictionary = await _save_at(tree, slots, 200.0)
	if not is_equal_approx(float(data.get("level_time_s", -1.0)), 200.0):
		fail("the boss save keeps %s as the level time, expected 200" % str(data.get("level_time_s")))
	var sent: float = await _resume_and_finish(tree, slots, data, 30.0)
	if absf(sent - 230.0) > 0.01:
		fail("finishing 30 s after CONTINUE sent %.1f s, expected 230" % sent)
	slots.free()


func test_an_old_save_gets_no_time() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var slots: Node = _slots()
	var sent: float = await _resume_and_finish(tree, slots, _old_save(), 30.0)
	if sent != -1.0:
		fail("an old save sent %.1f s as the boss time; it must send no time (-1)" % sent)
	slots.free()


func test_saving_again_after_an_old_save_still_gets_no_time() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var slots: Node = _slots()
	var stage: Node = await _load_stage(tree)
	var old_scene: Node = tree.current_scene
	tree.current_scene = stage
	slots.call(&"apply_resume", stage, _old_save())
	stage.call(&"_process", 40.0)
	var data: Dictionary = slots.call(&"capture")
	tree.current_scene = old_scene
	await _drop_stage(tree, stage)
	var sent: float = await _resume_and_finish(tree, slots, data, 30.0)
	if sent != -1.0:
		fail("the second CONTINUE sent %.1f s; the run's length is still unknown (-1)" % sent)
	slots.free()


func _old_save() -> Dictionary:
	return {"level": SCENE_PATH, "arena": "", "cleared": [], "checkpoint": {}}


## A SaveSlots that is not in the tree: it never writes a slot, changes scene or reads the real saves.
func _slots() -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	var paths: Dictionary = {}
	for key: String in SaveSlotsScript.FILE_KEYS:
		paths[key] = DIR.path_join("none_%s.cfg" % key)
	s.set(&"file_paths", paths)
	s.set(&"level_path", SCENE_PATH)
	return s


## Plays the stage for `seconds` and returns what a save then holds.
func _save_at(tree: SceneTree, slots: Node, seconds: float) -> Dictionary:
	var stage: Node = await _load_stage(tree)
	var old_scene: Node = tree.current_scene
	tree.current_scene = stage
	stage.set(&"elapsed_s", seconds)
	var data: Dictionary = slots.call(&"capture")
	tree.current_scene = old_scene
	await _drop_stage(tree, stage)
	return data


## Loads `data` into a new stage, plays `seconds`, kills the Heart and returns the time sent (-2 if none).
func _resume_and_finish(tree: SceneTree, slots: Node, data: Dictionary, seconds: float) -> float:
	var stage: Node = await _load_stage(tree)
	slots.call(&"apply_resume", stage, data)
	stage.call(&"_process", seconds)
	_times.clear()
	Events.level_completed.connect(_on_level_completed)
	Events.boss_defeated.emit()
	await tree.create_timer(Tune.data.boss_end_silence_s + 1.0, true, false, true).timeout
	Events.level_completed.disconnect(_on_level_completed)
	await _drop_stage(tree, stage)
	return _times[0] if not _times.is_empty() else -2.0


func _on_level_completed(_id: StringName, time_sec: float) -> void:
	_times.append(time_sec)


## The real stage with its clock stopped, so only the test moves it. The cards would pause the tree.
func _load_stage(tree: SceneTree) -> Node:
	var stage: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	for card: String in ["DeathScreen", "LevelClearScreen", "EndingScreen"]:
		stage.get_node(card).free()
	tree.root.add_child(stage)
	stage.set_process(false)
	for _i: int in range(4):
		await tree.physics_frame
	return stage


func _drop_stage(tree: SceneTree, stage: Node) -> void:
	tree.paused = false
	tree.root.remove_child(stage)
	stage.free()
	for pool: Node in tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		pool.free()
	await tree.physics_frame
