extends RefCounted
## #2265: losing focus while the opening film or the iced tea comic holds the tree paused opens the
## pause card; ending either one must not unpause behind it.

const DEMO := "res://ui/film/demo/demo_film.tres"
const LEVEL_1 := "res://levels/level1/level_1.tscn"
const BAZAAR := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")

enum End { PLAYED_OUT, SKIPPED, TIMED_OUT }

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_focus_loss_behind_the_film_played_out_stays_paused() -> void:
	await _opening(End.PLAYED_OUT, true)


func test_focus_loss_behind_the_film_skipped_stays_paused() -> void:
	await _opening(End.SKIPPED, true)


## The level never counts as taken over: `_end()` itself lets go of the pause.
func test_focus_loss_behind_the_film_that_stops_waiting_stays_paused() -> void:
	await _opening(End.TIMED_OUT, true)


func test_the_film_without_focus_loss_ends_unpaused() -> void:
	for how: End in [End.PLAYED_OUT, End.SKIPPED, End.TIMED_OUT]:
		await _opening(how, false)


func test_focus_loss_behind_the_iced_tea_skipped_stays_paused() -> void:
	await _iced_tea(true, true)


func test_focus_loss_behind_the_iced_tea_played_out_stays_paused() -> void:
	await _iced_tea(false, true)


func test_the_iced_tea_without_focus_loss_ends_unpaused() -> void:
	await _iced_tea(true, false)
	await _iced_tea(false, false)


func _opening(how: End, lose_focus: bool) -> void:
	var tree: SceneTree = _tree()
	await tree.process_frame
	var mouse_before: Input.MouseMode = Input.mouse_mode
	OpeningRun.preload_level = false
	OpeningRun.film_path = DEMO
	# A stand-in Level 1 as the current scene, with the real pause menu in it.
	var level := Node.new()
	level.scene_file_path = LEVEL_1
	var menu: Node = PAUSE_MENU.instantiate()
	level.add_child(menu)
	var before: Node = tree.current_scene
	tree.root.add_child(level)
	tree.current_scene = level
	var run: OpeningRun = OpeningRun.new_game(tree, func() -> Error: return OK, LEVEL_1)
	run.set_process(false)
	var player := run.player as FilmPlayer
	player.auto_advance = false
	var frames: int = 0
	while player.is_preparing() and frames < 600:
		frames += 1
		await tree.process_frame
	run._on_panel_started(OpeningRun.LAUNCH_AT_SHOT)
	run._process(0.016)
	if not tree.paused:
		fail("setup: the film should hold the level paused")
	if lose_focus:
		menu.call(&"_on_window_focus_lost")
		if not menu.is_menu_open():
			fail("setup: focus loss should open the pause card")
	if how == End.SKIPPED:
		player.skip()
	else:
		if how == End.TIMED_OUT:
			run.max_wait_s = 0.0
		run._handed_over = true
		run._on_comic_finished()
	for i: int in 20:
		if run.is_finished():
			break
		run._process(0.1)
	if not run.is_finished():
		fail("the run should end (%s)" % End.keys()[how])
	_check(tree, menu, lose_focus, "film %s" % End.keys()[how])
	level.free()
	tree.current_scene = before
	await tree.process_frame
	Input.mouse_mode = mouse_before
	OpeningRun.film_path = OpeningRun.FILM_PATH
	OpeningRun.preload_level = true


func _iced_tea(skip_it: bool, lose_focus: bool) -> void:
	var tree: SceneTree = _tree()
	await tree.process_frame
	var mouse_before: Input.MouseMode = Input.mouse_mode
	L3IcedTea.reset_run()
	var bazaar: Node = (load(BAZAAR) as PackedScene).instantiate()
	tree.root.add_child(bazaar)
	await tree.physics_frame
	var menu: Node = PAUSE_MENU.instantiate()
	bazaar.add_child(menu)
	var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
	tea.order()
	if not tea.is_ordering() or not tree.paused:
		fail("setup: the order should stop the world")
	if lose_focus:
		menu.call(&"_on_window_focus_lost")
		if not menu.is_menu_open():
			fail("setup: focus loss should open the pause card")
	if skip_it:
		tea.skip()
	else:
		tea.comic.auto_advance = false
		var guard: int = 0
		while tea.comic.playing and guard < 2000:
			tea.comic.advance(0.05)
			if tea.comic.index < 0:
				await tree.process_frame
			guard += 1
		tea._process(L3IcedTea.SILENCE_S + 0.1)
	if tea.is_ordering():
		fail("the order should be over")
	_check(tree, menu, lose_focus, "iced tea %s" % ("skipped" if skip_it else "played out"))
	bazaar.free()
	L3IcedTea.reset_run()
	Input.mouse_mode = mouse_before


func _check(tree: SceneTree, menu: Node, lost_focus: bool, what: String) -> void:
	if lost_focus:
		if not menu.is_menu_open():
			fail("%s: the pause card should still be open" % what)
		if not tree.paused:
			fail("%s: the tree should stay paused behind the card" % what)
		menu.resume()
		if menu.is_menu_open() or tree.paused:
			fail("%s: Resume should close the card and unpause" % what)
	elif tree.paused or menu.is_menu_open():
		fail("%s: without focus loss it should end unpaused" % what)
	tree.paused = false
