extends RefCounted

const ProgressScript := preload("res://player/progress.gd")
const TEST_PATH := "user://progress_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_fresh_save_unlocks_only_level_1() -> void:
	_expect_defaults(_fresh(), "missing file")
	_cleanup()


func test_complete_unlocks_next_keeps_best_time_and_reloads() -> void:
	var p: ProgressScript = _fresh()
	Events.level_completed.emit(&"level_1", 90.0)
	if not p.is_completed(&"level_1") or not p.is_unlocked(&"level_2"):
		fail("completing level 1 must unlock level 2")
	if p.is_completed(&"level_2") or p.is_unlocked(&"level_3"):
		fail("level 3 must stay locked")
	Events.level_completed.emit(&"level_1", 70.0)
	Events.level_completed.emit(&"level_1", 80.0)
	if not is_equal_approx(p.best_time(&"level_1"), 70.0):
		fail("best time should be the lowest run, got %f" % p.best_time(&"level_1"))

	var again := ProgressScript.new(TEST_PATH)
	if not again.is_completed(&"level_1") or not again.is_unlocked(&"level_2") \
			or again.is_unlocked(&"level_3") or not is_equal_approx(again.best_time(&"level_1"), 70.0):
		fail("reload from disk gave different answers")
	_cleanup()


func test_reset_and_unknown_level() -> void:
	var p: ProgressScript = _fresh()
	Events.level_completed.emit(&"level_9", 10.0)
	if p.is_completed(&"level_9") or p.is_unlocked(&"level_9"):
		fail("unknown level ids are ignored")
	Events.level_completed.emit(&"level_1", 10.0)
	p.reset()
	_expect_defaults(p, "after reset")
	_expect_defaults(ProgressScript.new(TEST_PATH), "reload after reset")
	_cleanup()


func test_corrupt_file_falls_back_to_defaults() -> void:
	for garbage: String in [
		"[level_1\ncompleted=tru {{{",
		"[level_1]\ncompleted=\"yes\"\nbest_time=\"fast\"\n",
	]:
		_cleanup()
		var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
		file.store_string(garbage)
		file.close()
		_expect_defaults(ProgressScript.new(TEST_PATH), "corrupt file")
	_cleanup()


func test_player_creates_the_listener_away_from_the_real_save() -> void:
	var player: Node = (load("res://player/player.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(player)
	if ProgressScript.shared().path == ProgressScript.PATH:
		fail("headless runs must not use the player's own save")
	Events.level_completed.emit(&"level_1", 33.0)
	if not ProgressScript.shared().is_unlocked(&"level_2"):
		fail("the shared save must hear level_completed")
	ProgressScript.shared().reset()
	player.free()


func _fresh() -> ProgressScript:
	_cleanup()
	return ProgressScript.new(TEST_PATH)


func _cleanup() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


func _expect_defaults(p: ProgressScript, what: String) -> void:
	for id: StringName in ProgressScript.LEVELS:
		if p.is_completed(id) or p.best_time(id) >= 0.0 or p.is_unlocked(id) != (id == &"level_1"):
			fail("%s: wrong default for %s" % [what, id])
