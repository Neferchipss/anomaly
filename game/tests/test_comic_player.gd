extends RefCounted
## The 3D comic player (#2025): timing, transitions, captions, skip, missing sound and freeing.

const PLAYER_SCENE_PATH := "res://ui/cinematic/comic_player.tscn"
const DEMO_PATH := "res://ui/cinematic/demo/demo_comic.tres"
const STEP := 0.1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _spawn() -> Node:
	var player: Node = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate()
	player.set("auto_advance", false)
	player.set("settings", Settings.new("user://test_comic_player.cfg"))
	_tree().root.add_child(player)
	await _tree().process_frame
	return player


func _free(player: Node) -> void:
	player.queue_free()
	await _tree().process_frame
	await _tree().process_frame


## Plays on until `target` seconds of comic time, waiting through background loads.
func _run_to(player: Node, target: float) -> void:
	var frames: int = 0
	while player.playing and player.time < target - 0.001 and frames < 2000:
		player.advance(minf(STEP, target - player.time))
		frames += 1
		if player.live_panels() > 2:
			fail("more than two live panels at %.2f s" % player.time)
		await _tree().process_frame


func test_demo_has_four_pages_eight_panels_and_every_transition() -> void:
	var demo: Resource = load(DEMO_PATH)
	if demo.pages.size() != 4 or demo.panels().size() != 8:
		fail("demo must be 4 pages / 8 panels, got %d / %d" % [demo.pages.size(), demo.panels().size()])
	var used: Dictionary = {}
	for panel: Resource in demo.panels():
		used[panel.transition] = true
		if panel.outline.size() < 4:
			fail("an outline needs four or more corners")
		if not ResourceLoader.exists(panel.scene_path):
			fail("missing scene %s" % panel.scene_path)
	if used.size() != 5:
		fail("demo must use all five transitions, got %s" % str(used.keys()))


func test_panels_start_on_time_stay_as_stills_and_finish_once() -> void:
	var demo: Resource = load(DEMO_PATH)
	var player: Node = await _spawn()
	var starts: Array[float] = []
	var done: Array[int] = [0]
	var handed: Array[Transform3D] = []
	player.panel_started.connect(func(_i: int) -> void: starts.append(player.time))
	player.finished.connect(func() -> void: done[0] += 1)
	player.handover.connect(func(t: Transform3D) -> void: handed.append(t))
	player.play(demo)

	# Panel A 2.5 s, B 2.0 s: at 5 s the third is on, the first two are stills on the same page.
	await _run_to(player, 5.0)
	if player.index != 2:
		fail("at 5.0 s panel 2 should be playing, got %d" % player.index)
	var views: Array = player.page_views()
	if views.size() != 3:
		fail("first page should hold 3 panels, got %d" % views.size())
	elif views[0].is_live() or views[1].is_live() or not views[2].is_live():
		fail("finished panels must be stills, the current one live")
	elif views[0].viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED \
			or views[0].viewport.get_child_count() != 0:
		fail("a finished panel must stop rendering and drop its scene")

	# Page turn at 7.0 s: a new page, with the border-breaking figure on it.
	await _run_to(player, 7.6)
	if player.index != 3 or player.page_views().size() != 1:
		fail("after the page turn page 2 should hold panel 3 alone, got index %d" % player.index)
	elif player.current_view().break_viewport == null:
		fail("the figure panel must break its border")

	await _run_to(player, demo.total_duration() - 0.2)
	if done[0] != 0:
		fail("finished too early")
	elif player.current_view().push < 0.5:
		fail("the last panel should be pushing in, push %.2f" % player.current_view().push)
	await _run_to(player, demo.total_duration() + 1.0)
	player.skip()
	await _tree().process_frame

	var expected: Array[float] = [0.0, 2.5, 4.5, 7.0, 9.5, 11.5, 13.5, 15.5]
	if starts.size() != expected.size():
		fail("expected 8 panel starts, got %s" % str(starts))
	else:
		for i: int in expected.size():
			if absf(starts[i] - expected[i]) > STEP + 0.01:
				fail("panel %d should start at %.1f s, started at %.2f" % [i, expected[i], starts[i]])
	if done[0] != 1:
		fail("finished must be emitted exactly once, got %d" % done[0])
	if handed.size() != 1:
		fail("a final push_in must hand the camera over once, got %d" % handed.size())
	elif handed[0].origin.length() < 0.1:
		fail("handover should carry the panel camera's transform")
	await _free(player)


func _one_panel(length: float) -> ComicScript:
	var panel := ComicPanel.new()
	panel.scene_path = "res://ui/cinematic/demo/placeholder_street.tscn"
	panel.length = length
	panel.caption = "A line of narration."
	var page := ComicPage.new()
	page.panels = [panel]
	var script := ComicScript.new()
	script.pages = [page]
	return script


func _tone(seconds: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	var data := PackedByteArray()
	data.resize(int(22050 * seconds) * 2)
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = data
	return wav


func test_caption_follows_the_voice_and_the_subtitles_option() -> void:
	var script: ComicScript = _one_panel(3.0)
	var panel: ComicPanel = script.pages[0].panels[0]
	panel.voice = _tone(1.0)
	panel.voice_start = 1.0
	var player: Node = await _spawn()
	player.play(script)
	await _run_to(player, 0.5)
	if player.current_view().caption_shown() != "":
		fail("caption must wait for the voice to start")
	await _run_to(player, 1.5)
	if player.current_view().caption_shown() != "A line of narration.":
		fail("caption must show with the voice")
	player.settings.set_value(&"story_captions", false)
	await _run_to(player, 1.7)
	if player.current_view().caption_shown() != "":
		fail("caption must hide when captions are switched off")
	await _free(player)


func test_missing_sounds_and_missing_scene_do_not_stop_the_comic() -> void:
	var script: ComicScript = _one_panel(1.0)
	var panel: ComicPanel = script.pages[0].panels[0]
	panel.scene_path = "res://ui/cinematic/demo/not_there.tscn"
	var silent := ComicSound.new()
	silent.start = 0.2
	panel.sounds = [silent, null]
	var player: Node = await _spawn()
	var done: Array[int] = [0]
	player.finished.connect(func() -> void: done[0] += 1)
	player.play(script)
	await _run_to(player, 2.0)
	if done[0] != 1:
		fail("a comic with no sound and a missing scene must still end, got %d" % done[0])
	await _free(player)


func _key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event


func test_holding_any_key_0_6_s_skips_once_and_releasing_early_does_not() -> void:
	var player: Node = await _spawn()
	player.set_process(false)
	var done: Array[int] = [0]
	player.finished.connect(func() -> void: done[0] += 1)
	player.play(_one_panel(30.0))
	await _run_to(player, 0.2)

	player.get_viewport().push_input(_key(KEY_K, true))
	for i: int in 5:
		player._process(0.1)
	if done[0] != 0 or player.hold_progress() < 0.8:
		fail("0.5 s of holding must fill the ring, not skip (progress %.2f)" % player.hold_progress())
	player.get_viewport().push_input(_key(KEY_K, false))
	player._process(0.1)
	if player.hold_progress() != 0.0:
		fail("letting go must empty the ring")

	player.get_viewport().push_input(_key(KEY_ESCAPE, true))
	for i: int in 6:
		player._process(0.1)
	if done[0] != 1:
		fail("holding 0.6 s must skip, got finished %d times" % done[0])
	player.skip()
	player._process(0.1)
	if done[0] > 1:
		fail("finished must be emitted once, got %d" % done[0])
	await _free(player)


func test_runs_while_the_tree_is_paused() -> void:
	var player: Node = await _spawn()
	player.set("auto_advance", true)
	var was_paused: bool = _tree().paused
	_tree().paused = true
	player.play(_one_panel(30.0))
	var frames: int = 0
	while player.time <= 0.0 and frames < 600:
		await _tree().process_frame
		frames += 1
	var moved: float = player.time
	_tree().paused = was_paused
	if moved <= 0.0:
		fail("the comic must play while the game is paused")
	await _free(player)


func test_freeing_mid_comic_leaves_nothing_behind() -> void:
	var before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var root_children: int = _tree().root.get_child_count()
	var player: Node = await _spawn()
	player.play(load(DEMO_PATH))
	await _run_to(player, 8.0)
	await _free(player)
	# And again before anything has loaded.
	player = await _spawn()
	player.play(load(DEMO_PATH))
	await _free(player)
	var after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if after > before:
		fail("freeing left %d orphan nodes" % (after - before))
	if _tree().root.get_child_count() != root_children:
		fail("freeing left nodes on the root")


func _two_panels(leads: int, black_hold: float = 0.0) -> ComicScript:
	var script: ComicScript = _one_panel(2.0)
	var first: ComicPanel = script.pages[0].panels[0]
	first.transition = leads as ComicPanel.Transition
	first.black_hold = black_hold
	var second: ComicPanel = first.duplicate()
	second.transition = ComicPanel.Transition.PANEL_BREAK
	second.black_hold = 0.0
	script.pages[0].panels.append(second)
	return script


## The final script: a 0.2 s blink between panels, inside the panel's time.
func test_blink_closes_and_opens_around_the_cut() -> void:
	var player: Node = await _spawn()
	player.play(_two_panels(ComicPanel.Transition.BLINK))
	await _run_to(player, 1.8)
	if player.lids_closed() != 0.0:
		fail("eyes must be open before the blink, %.2f" % player.lids_closed())
	await _run_to(player, 1.99)
	if player.lids_closed() < 0.8:
		fail("eyes must be shut at the cut, %.2f" % player.lids_closed())
	await _run_to(player, 2.2)
	if player.index != 1 or player.lids_closed() != 0.0:
		fail("eyes must be open again on the next panel, index %d, %.2f" % [player.index, player.lids_closed()])
	await _free(player)


## The final script: page 3 ends with one long blink and 1 s of black.
func test_black_hold_keeps_the_eyes_shut_for_a_second() -> void:
	var player: Node = await _spawn()
	player.play(_two_panels(ComicPanel.Transition.BLINK, 1.0))
	for at: float in [1.05, 1.5, 1.95]:
		await _run_to(player, at)
		if player.index != 0 or player.lids_closed() < 0.99:
			fail("black must hold from 1.0 to 2.0 s, at %.2f closed %.2f" % [at, player.lids_closed()])
	await _free(player)


## The final script: page 2 ends through full white.
func test_white_out_fills_the_screen_then_clears_and_is_softer_with_reduce_flashing() -> void:
	for reduced: bool in [false, true]:
		var player: Node = await _spawn()
		player.settings.set_value(&"reduce_flashing", reduced)
		player.play(_two_panels(ComicPanel.Transition.WHITE_OUT))
		await _run_to(player, 1.99)
		var peak: float = player.white_amount()
		if (not reduced and peak < 0.95) or (reduced and (peak > 0.5 or peak < 0.4)):
			fail("white at the cut %.2f (reduced %s)" % [peak, reduced])
		await _run_to(player, 2.6)
		if player.white_amount() != 0.0:
			fail("white must clear, %.2f" % player.white_amount())
		player.settings.set_value(&"reduce_flashing", false)
		await _free(player)


func test_black_page_gutters_are_pure_black_and_the_beat_adds_no_colour() -> void:
	var script: ComicScript = _one_panel(5.0)
	script.pages[0].background = ComicPage.Background.BLACK
	script.pages[0].panels[0].pulse_on_beat = true
	var player: Node = await _spawn()
	player.play(script)
	await _run_to(player, 0.2)
	var view: ComicPanelView = player.current_view()
	var background := view.get_parent().get_child(0) as ColorRect
	if background.color != Color.BLACK:
		fail("gutters must be pure black, got %s" % background.color)
	var before: Color = view.border_now()
	player.on_beat()
	if view.border_now() != before:
		fail("a beat must not recolour the border (amber is reserved), got %s" % view.border_now())
	await _free(player)
