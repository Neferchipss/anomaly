extends RefCounted
## #2238: NEW GAME's title screen is freed by the level load it starts, so `launch` turns invalid before the opening
## ends. The run must still take over the flyover. A replay (no launch) only fades.

const DEMO := "res://ui/film/demo/demo_film.tres"

var _failed: Array[String] = []


## Stands in for the title screen.
class Menu extends Node:
	var launched: int = 0

	func start_level() -> Error:
		launched += 1
		return OK


class FakeFlyover extends Node:
	var skips: int = 0

	func skip() -> void:
		skips += 1


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_a_film_that_outlives_the_title_still_takes_over_the_flyover() -> void:
	await _run_past_the_title(false)


func test_a_late_skip_after_the_launch_takes_over_the_flyover() -> void:
	await _run_past_the_title(true)


func test_a_replay_only_fades_at_the_end() -> void:
	OpeningRun.film_path = DEMO
	var level: Array = _level()
	var run: OpeningRun = OpeningRun.replay(_tree())
	run.set_process(false)
	(run.player as FilmPlayer).auto_advance = false
	run._on_comic_finished()
	run._process(1.0)
	for i: int in 10:
		run._process(1.0)
		if run.is_finished():
			break
	if not run.is_finished():
		fail("a replay must fade and end")
	if (level[1] as FakeFlyover).skips != 0:
		fail("a replay must not touch a flyover")
	await _cleanup(level)


## The film launches the level, the title is freed, then the film ends (watched out or skipped).
func _run_past_the_title(skip_it: bool) -> void:
	OpeningRun.preload_level = false
	OpeningRun.film_path = DEMO
	var menu := Menu.new()
	_tree().root.add_child(menu)
	var level: Array = _level()
	var run: OpeningRun = OpeningRun.new_game(_tree(), menu.start_level, (level[0] as Node).scene_file_path)
	run.set_process(false)
	var player := run.player as FilmPlayer
	player.auto_advance = false
	var frames: int = 0
	while player.is_preparing() and frames < 600:
		frames += 1
		await _tree().process_frame
	run._on_panel_started(OpeningRun.LAUNCH_AT_SHOT)
	if menu.launched != 1:
		fail("the level must start at shot %d" % OpeningRun.LAUNCH_AT_SHOT)
	menu.free()
	if skip_it:
		player.skip()
	else:
		run._handed_over = true
		run._on_comic_finished()
	for i: int in 3:
		run._process(0.016)
	if run.skipped != skip_it:
		fail("skipped should be %s" % skip_it)
	if (level[1] as FakeFlyover).skips != 1:
		fail("the flyover must be skipped once, got %d" % (level[1] as FakeFlyover).skips)
	run.queue_free()
	await _cleanup(level)


## A stand-in level as the current scene: [level, flyover, the scene before].
func _level() -> Array:
	var level := Node.new()
	level.scene_file_path = "res://levels/level1/level_1.tscn"
	var flyover := FakeFlyover.new()
	flyover.name = "Flyover"
	level.add_child(flyover)
	var before: Node = _tree().current_scene
	_tree().root.add_child(level)
	_tree().current_scene = level
	return [level, flyover, before]


func _cleanup(level: Array) -> void:
	_tree().current_scene = level[2]
	(level[0] as Node).queue_free()
	await _tree().process_frame
	OpeningRun.film_path = OpeningRun.FILM_PATH
	OpeningRun.preload_level = true
