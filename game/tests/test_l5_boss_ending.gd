extends RefCounted
## #1124: killing the Heart ends Level 5 after a few seconds of silence.

const SCENE_PATH := "res://levels/level5/level_5.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _wait(tree: SceneTree, secs: float) -> void:
	await tree.create_timer(secs, true, false, true).timeout


func _spawn(tree: SceneTree) -> Level5:
	var lvl := (load(SCENE_PATH) as PackedScene).instantiate() as Level5
	tree.root.add_child(lvl)
	await tree.process_frame
	return lvl


func test_completes_once_after_silence() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var lvl := await _spawn(tree)
	var n: Array[int] = [0]
	var at_s: Array[float] = [0.0]
	# The same kind of timer the level waits on, not the wall clock: one slow frame moves the two apart.
	var clock: Array[SceneTreeTimer] = [null]
	var cb := func(id: StringName, _t: float) -> void:
		if id == &"level_5":
			n[0] += 1
			at_s[0] = 60.0 - clock[0].time_left
	Events.level_completed.connect(cb)
	await _wait(tree, 1.0)  # let the level's load hitch pass before timing
	clock[0] = tree.create_timer(60.0, true, false, true) # unscaled, like the level's own wait
	Events.boss_defeated.emit()
	Events.boss_defeated.emit()
	await _wait(tree, 5.0)
	if n[0] != 1:
		fail("expected exactly one level_completed, got %d" % n[0])
	elif at_s[0] < 3.8 or at_s[0] > 4.6:
		fail("completed after %.2f s, expected about 4" % at_s[0])
	Events.boss_defeated.emit()
	await _wait(tree, 0.5)
	if n[0] != 1:
		fail("a later boss_defeated must add nothing, got %d" % n[0])
	Events.level_completed.disconnect(cb)
	lvl.free()


func test_death_in_silence_stops_it() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var lvl := await _spawn(tree)
	var n: Array[int] = [0]
	var cb := func(id: StringName, _t: float) -> void:
		if id == &"level_5":
			n[0] += 1
	Events.level_completed.connect(cb)
	Events.boss_defeated.emit()
	await _wait(tree, 1.0)
	Events.player_died.emit()
	await _wait(tree, 4.0)
	if n[0] != 0:
		fail("a death inside the wait must stop the ending")
	Events.level_completed.disconnect(cb)
	lvl.free()


func test_paused_silence_does_not_complete() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var lvl := await _spawn(tree)
	var n: Array[int] = [0]
	var cb := func(id: StringName, _t: float) -> void:
		if id == &"level_5":
			n[0] += 1
	Events.level_completed.connect(cb)
	await _wait(tree, 0.5)
	Events.boss_defeated.emit()
	tree.paused = true
	await _wait(tree, 5.0)
	var done_while_paused: int = n[0]
	tree.paused = false
	Events.level_completed.disconnect(cb)
	lvl.free()
	if done_while_paused != 0:
		fail("level_completed fired while paused")
