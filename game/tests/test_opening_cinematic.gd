extends RefCounted
## #2038: the opening comic assembled from the 11 panels, played on NEW GAME only, skippable at every panel,
## replayable from the credits.

const OPENING := "res://ui/cinematic/opening/opening.tres"
const PLAYER_SCENE := "res://ui/cinematic/comic_player.tscn"
const MainMenuScene := preload("res://ui/menu/main_menu.tscn")
const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const LEVEL_1 := "res://levels/level1/level_1.tscn"
const LEVEL_2 := "res://levels/level2/level_2.tscn"
const DIR := "user://test_opening_saves"
const STEP := 0.25
## The script's lines, word for word (design/decisions/D-013-story/FINAL-OPENING.md).
const LINES: Array[String] = [
	"You asked me for water. I wrote down the time.",
	"We didn't build it. We found it. Crew called it the dead pump.",
	"This was inside: Amber. It doesn't care if you're dead.",
	"Nine's your table number. We had a lot of tables. The rest needed tanks.",
	"You didn't.",
	"It had never run. It started when you did.",
	"It managed one step.",
	"It's still pumping. They'll want what's in you. You'll want what's in them.",
	"Follow the black cables. Stop the pump. Let us lie down.",
	"If this chair's empty when you wake, aim for the amber. Mine too.",
	"I brought your water.",
]
const LENGTHS: Array[float] = [5.0, 5.0, 4.5, 5.5, 3.0, 6.0, 4.0, 5.5, 4.5, 6.0, 6.0]

var _failed: Array[String] = []
var _went_to: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _opening() -> ComicScript:
	return load(OPENING) as ComicScript


func _area(points: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in points.size():
		total += points[i].cross(points[(i + 1) % points.size()])
	return absf(total) * 0.5


func test_eleven_panels_on_four_black_pages_50_to_60_s() -> void:
	var comic: ComicScript = _opening()
	if comic == null:
		fail("opening.tres does not load as a ComicScript")
		return
	var sizes: Array[int] = []
	for page: ComicPage in comic.pages:
		sizes.append(page.panels.size())
		if page.background != ComicPage.Background.BLACK:
			fail("every page needs black gutters")
	if sizes != [4, 3, 3, 1]:
		fail("pages must hold 4, 3, 3 and 1 panels, got %s" % [sizes])
	var panels: Array[ComicPanel] = comic.panels()
	if panels.size() != 11:
		fail("the opening has 11 panels, got %d" % panels.size())
		return
	for i: int in panels.size():
		var panel: ComicPanel = panels[i]
		var path: String = "res://ui/cinematic/opening/p%02d.tscn" % (i + 1)
		if panel.scene_path != path or not ResourceLoader.exists(path):
			fail("panel %d must play %s, got %s" % [i + 1, path, panel.scene_path])
		if panel.animation != &"panel":
			fail("panel %d must play its `panel` animation" % (i + 1))
		if not is_equal_approx(panel.duration(), LENGTHS[i]):
			fail("panel %d must last %.1f s as in the script, got %.2f" % [i + 1, LENGTHS[i], panel.duration()])
		if panel.outline.size() < 4:
			fail("panel %d needs an outline" % (i + 1))
	var total: float = comic.total_duration()
	if total < 50.0 or total > 60.0:
		fail("the opening must run 50 to 60 s, got %.1f" % total)


func test_captions_voice_and_sounds_follow_the_script() -> void:
	var panels: Array[ComicPanel] = _opening().panels()
	for i: int in mini(panels.size(), LINES.size()):
		var panel: ComicPanel = panels[i]
		if panel.caption != LINES[i]:
			fail("panel %d caption must be the line word for word, got '%s'" % [i + 1, panel.caption])
		var voice: String = "res://audio/cinematic/opening/voice_%02d.ogg" % (i + 1)
		if panel.voice == null or panel.voice.resource_path != voice:
			fail("panel %d must speak %s" % [i + 1, voice])
		elif panel.voice_start + panel.voice.get_length() > panel.duration() + 0.001:
			fail("panel %d's voice (%.2f s from %.2f) runs past the panel (%.1f s)" % [i + 1,
					panel.voice.get_length(), panel.voice_start, panel.duration()])
		var track: String = "res://audio/cinematic/opening/sfx_p%02d.ogg" % (i + 1)
		var tracks: Array = panel.sounds.filter(func(s: ComicSound) -> bool:
				return s != null and s.stream != null and s.stream.resource_path == track and s.start == 0.0)
		if tracks.size() != 1:
			fail("panel %d must play its sound track %s from 0.0" % [i + 1, track])
	if panels.size() == 11 and not is_equal_approx(panels[10].voice_start, 2.0):
		fail("panel 11's line starts after its 2 s of nothing")


func test_cuts_and_page_shapes() -> void:
	var panels: Array[ComicPanel] = _opening().panels()
	if panels.size() != 11:
		return
	var expected: Dictionary = {
		3: ComicPanel.Transition.PAGE_TURN, 4: ComicPanel.Transition.BLINK, 5: ComicPanel.Transition.SMASH_CUT,
		6: ComicPanel.Transition.WHITE_OUT, 9: ComicPanel.Transition.BLINK, 10: ComicPanel.Transition.PUSH_IN,
	}
	for i: int in expected:
		if panels[i].transition != expected[i]:
			fail("panel %d must lead on with transition %d, got %d" % [i + 1, expected[i], panels[i].transition])
	for i: int in [0, 1, 2, 7, 8]:
		if panels[i].transition != ComicPanel.Transition.BLINK or not is_equal_approx(panels[i].blink_s, 0.2):
			fail("panel %d leads on with a 0.2 s blink" % (i + 1))
	if not is_equal_approx(panels[9].black_hold, 1.0):
		fail("panel 10 ends in one long blink with 1 s of black")
	var page1: Array = panels.slice(0, 4)
	var wide: Array = page1.map(func(p: ComicPanel) -> float: return p.bounds().size.aspect())
	if wide.max() != wide[3]:
		fail("panel 4 runs widest on page 1, aspects %s" % [wide])
	var areas: Array = panels.slice(4, 7).map(func(p: ComicPanel) -> float: return _area(p.outline))
	if areas.max() != areas[1]:
		fail("panel 6 is the biggest on page 2, areas %s" % [areas])
	if _area(panels[10].outline) < 1920.0 * 1080.0 * 0.9:
		fail("panel 11 fills the screen")
	# No two panels of a page overlap: the gutters stay black.
	for page: ComicPage in _opening().pages:
		for a: int in page.panels.size():
			for b: int in range(a + 1, page.panels.size()):
				if not Geometry2D.intersect_polygons(page.panels[a].outline, page.panels[b].outline).is_empty():
					fail("two panels of a page overlap")


## Plays the real opening to the middle of each panel and holds a key there: the comic ends at once, every time.
func test_holding_a_key_skips_at_every_panel() -> void:
	var comic: ComicScript = _opening()
	var starts: Array[float] = []
	var at: float = 0.0
	for panel: ComicPanel in comic.panels():
		starts.append(at)
		at += panel.duration()
	for i: int in starts.size():
		var player: ComicPlayer = (load(PLAYER_SCENE) as PackedScene).instantiate() as ComicPlayer
		player.auto_advance = false
		player.settings = Settings.new("user://test_opening_cinematic.cfg")
		_tree().root.add_child(player)
		player.set_process(false)
		var done: Array[int] = [0]
		var handed: Array[int] = [0]
		player.finished.connect(func() -> void: done[0] += 1)
		player.handover.connect(func(_t: Transform3D) -> void: handed[0] += 1)
		player.play(comic)
		var target: float = starts[i] + comic.panels()[i].duration() * 0.5
		var frames: int = 0
		while player.playing and player.time < target - 0.001 and frames < 3000:
			player.advance(minf(STEP, target - player.time))
			frames += 1
			await _tree().process_frame
		if player.index != i:
			fail("the comic should be on panel %d at %.1f s, is on %d" % [i + 1, target, player.index + 1])
		var key := InputEventKey.new()
		key.physical_keycode = KEY_SPACE
		key.pressed = true
		player.get_viewport().push_input(key)
		for step: int in 7:
			player._process(0.1)
		if done[0] != 1 or player.playing or handed[0] != 0:
			fail("holding a key on panel %d must end the comic once with no handover (finished %d)" % [i + 1, done[0]])
		player.queue_free()
		await _tree().process_frame
		await _tree().process_frame


func test_played_out_it_hands_its_view_over() -> void:
	var player: ComicPlayer = (load(PLAYER_SCENE) as PackedScene).instantiate() as ComicPlayer
	player.auto_advance = false
	player.settings = Settings.new("user://test_opening_cinematic.cfg")
	_tree().root.add_child(player)
	player.set_process(false)
	var handed: Array[int] = [0]
	player.handover.connect(func(_t: Transform3D) -> void: handed[0] += 1)
	var comic: ComicScript = _opening()
	player.play(comic)
	var frames: int = 0
	while player.playing and frames < 4000:
		player.advance(STEP)
		frames += 1
		await _tree().process_frame
	if player.playing or handed[0] != 1:
		fail("played to the end, the last panel pushes in and hands its view over once (handovers %d)" % handed[0])
	if absf(player.time - comic.total_duration()) > 0.01:
		fail("the comic should run %.1f s, ran %.2f" % [comic.total_duration(), player.time])
	player.queue_free()
	await _tree().process_frame


func _slots() -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	var files: Dictionary = {}
	for key: String in SaveSlotsScript.FILE_KEYS:
		files[key] = "user://test_opening_%s.cfg" % key
	s.set(&"file_paths", files)
	s.set(&"reload_systems", func() -> void: pass)
	s.set(&"change_scene", func(path: String) -> Error:
		_went_to.append(path)
		return OK)
	return s


func _clean() -> void:
	for key: String in SaveSlotsScript.FILE_KEYS:
		var path: String = "user://test_opening_%s.cfg" % key
		for file: String in [path, path + ".tmp", path + ".bak"]:
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)


func _menu(slots: Node) -> Control:
	var menu: Control = MainMenuScene.instantiate() as Control
	menu.set("save_slots", slots)
	_tree().root.add_child(menu)
	await _tree().process_frame
	return menu


func _skip(run: OpeningRun) -> void:
	run.player.skip()
	await _tree().process_frame


func _drop_run(run: OpeningRun) -> void:
	if is_instance_valid(run):
		run.queue_free()
	await _tree().process_frame


func test_new_game_plays_it_then_starts_level_1_and_continue_never_does() -> void:
	_clean()
	OpeningRun.preload_level = false
	OpeningRun.film_path = ""
	var slots: Node = _slots()
	var menu: Control = await _menu(slots)
	# NEW GAME on an empty disk: the opening, and Level 1 only once it is well under way.
	_went_to.clear()
	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	# A title theme still playing (another test file's) fades out before the opening starts.
	var began: int = Time.get_ticks_msec()
	while menu.call(&"get_opening") == null and Time.get_ticks_msec() - began < 8000:
		await _tree().process_frame
	var run: OpeningRun = menu.call(&"get_opening")
	if run == null:
		fail("NEW GAME should play the opening")
	else:
		run.player.auto_advance = false
		if not _went_to.is_empty():
			fail("NEW GAME should not start Level 1 under the first panels, went %s" % [_went_to])
		await _skip(run)
		run._process(0.016)
		if _went_to != [LEVEL_1]:
			fail("after the opening (skipped) NEW GAME should start Level 1, went %s" % [_went_to])
		if not run.skipped:
			fail("a skipped opening should skip the flyover too")
		# Pressing again while it runs starts nothing twice.
		menu.call(&"begin_new_game")
		if _went_to.size() != 1:
			fail("a second NEW GAME press during the opening should do nothing, went %s" % [_went_to])
		await _drop_run(run)

	# CONTINUE loads the newest save straight away, with no opening (scene changes off: the slot's stub records it).
	menu.set("allow_scene_change", false)
	slots.set(&"level_path", LEVEL_2)
	slots.call(&"write_slot", 2, slots.call(&"capture"))
	slots.set(&"level_path", "")
	menu.call(&"refresh_play_entry")
	_went_to.clear()
	(menu.get_node("%PlayButton") as Button).pressed.emit()
	if menu.call(&"get_opening") != null or _went_to.size() != 1:
		fail("CONTINUE must load the save with no opening, went %s" % [_went_to])
	# With scene changes off (tests, tools) NEW GAME starts at once: there is no level to hand over to.
	slots.call(&"delete_slot", 0)
	_went_to.clear()
	menu.call(&"begin_new_game")
	if menu.call(&"get_opening") != null or _went_to != [LEVEL_1]:
		fail("with scene changes off NEW GAME should start Level 1 with no opening, went %s" % [_went_to])
	menu.queue_free()
	slots.free()
	OpeningRun.preload_level = true
	OpeningRun.film_path = OpeningRun.FILM_PATH
	_clean()
	await _tree().process_frame


func test_opening_launches_the_level_during_panel_10() -> void:
	OpeningRun.preload_level = false
	OpeningRun.film_path = ""
	var launched: Array[int] = [0]
	var run: OpeningRun = OpeningRun.new_game(_tree(), func() -> Error:
		launched[0] += 1
		return OK, LEVEL_1)
	run.player.auto_advance = false
	run.set_process(false)
	var comic: ComicScript = run.player.comic
	var panel_10_at: float = 0.0
	for i: int in OpeningRun.LAUNCH_AT_PANEL:
		panel_10_at += comic.panels()[i].duration()
	var frames: int = 0
	while run.player.playing and run.player.time < panel_10_at - 0.3 and frames < 3000:
		run.player.advance(STEP)
		frames += 1
		await _tree().process_frame
	if launched[0] != 0:
		fail("the level should not start loading before panel 10")
	while run.player.playing and run.player.index < OpeningRun.LAUNCH_AT_PANEL and frames < 3000:
		run.player.advance(STEP)
		frames += 1
		await _tree().process_frame
	if launched[0] != 1:
		fail("panel 10 should start the level load behind the comic, launches %d" % launched[0])
	run.player.skip()
	if launched[0] != 1:
		fail("the level starts once")
	await _drop_run(run)
	OpeningRun.preload_level = true
	OpeningRun.film_path = OpeningRun.FILM_PATH


func test_without_a_level_the_last_picture_fades_and_the_run_ends() -> void:
	var run: OpeningRun = OpeningRun.new_game(_tree(), func() -> Error: return ERR_UNAVAILABLE, "")
	run.player.auto_advance = false
	var ended: Array[int] = [0]
	run.done.connect(func() -> void: ended[0] += 1)
	run.player.skip()
	for i: int in 10:
		run._process(0.1)
	if ended[0] != 1 or not run.is_finished():
		fail("with no level coming the comic should fade and the run end once, ended %d" % ended[0])
	await _tree().process_frame


func test_credits_replay_the_opening_and_come_back() -> void:
	_clean()
	OpeningRun.preload_level = false
	OpeningRun.film_path = ""
	var slots: Node = _slots()
	var menu: Control = await _menu(slots)
	var replay: Button = menu.call(&"get_replay_button")
	var credits: CreditsScreen = menu.call(&"get_credits_screen")
	var back: Button = credits.get_back_button()
	if replay == null or replay.text != "REPLAY OPENING":
		fail("the credits need a REPLAY OPENING button")
		menu.queue_free()
		slots.free()
		return
	if replay.get_node_or_null(replay.focus_neighbor_right) != back or back.get_node_or_null(back.focus_neighbor_left) != replay:
		fail("left and right should move between REPLAY OPENING and BACK")
	menu.call(&"open_credits")
	_went_to.clear()
	replay.pressed.emit()
	var run: OpeningRun = menu.call(&"get_opening")
	if run == null or credits.visible:
		fail("REPLAY OPENING should play the opening over the title")
	else:
		run.player.auto_advance = false
		run.player.skip()
		for i: int in 10:
			run._process(0.1)
		await _tree().process_frame
		if not credits.visible or menu.get_viewport().gui_get_focus_owner() != replay:
			fail("after the replay the credits come back with focus on REPLAY OPENING")
		if not _went_to.is_empty():
			fail("a replay must not start a game, went %s" % [_went_to])
	menu.queue_free()
	slots.free()
	OpeningRun.preload_level = true
	OpeningRun.film_path = OpeningRun.FILM_PATH
	_clean()
	await _tree().process_frame


## Panels that share a script and load on two threads at once come up empty now and then, so they queue up.
func test_panels_load_one_at_a_time() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player: ComicPlayer = (load("res://ui/cinematic/comic_player.tscn") as PackedScene).instantiate()
	player.auto_advance = false
	tree.root.add_child(player)
	player.play(OpeningRun.opening())
	var frames: int = 0
	while player.is_loading() and frames < 3000:
		var busy: int = 0
		for panel: ComicPanel in OpeningRun.opening().panels():
			if ResourceLoader.load_threaded_get_status(panel.scene_path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				busy += 1
		if busy > 1:
			fail("%d panels are loading at once" % busy)
			break
		frames += 1
		await tree.process_frame
	if player.is_loading():
		fail("the panels never finished loading")
	tree.root.remove_child(player)
	player.free()
