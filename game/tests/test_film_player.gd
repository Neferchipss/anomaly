extends RefCounted
## The full-screen film player (#2193): shot order, timing on the music clock, fades, voice, subtitles,
## layout, skipping and missing files.

const PLAYER_PATH := "res://ui/film/film_player.tscn"
const DEMO_PATH := "res://ui/film/demo/demo_film.tres"
const STEP := 0.1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A player on a clock the test drives: no music position unless the test gives one.
func _spawn() -> Node:
	var player: Node = (load(PLAYER_PATH) as PackedScene).instantiate()
	player.auto_advance = false
	player.settings = Settings.new("user://test_film_player.cfg")
	player.settings.set_value(&"story_captions", true)
	player.settings.set_value(&"reduce_flashing", false)
	player.clock_source = func() -> float: return -1.0
	_tree().root.add_child(player)
	await _tree().process_frame
	return player


func _play(player: Node, film: Resource) -> void:
	player.play(film)
	var frames: int = 0
	while player.is_preparing() and frames < 600:
		frames += 1
		await _tree().process_frame


func _run_to(player: Node, target: float) -> void:
	var frames: int = 0
	while player.playing and player.time < target - 0.001 and frames < 2000:
		player.advance(minf(STEP, target - player.time))
		frames += 1


func _free(player: Node) -> void:
	player.queue_free()
	await _tree().process_frame
	await _tree().process_frame


func test_demo_is_three_shots_that_play_in_order_and_on_time() -> void:
	var demo: Resource = load(DEMO_PATH)
	if demo == null or demo.shots.size() != 3:
		fail("the demo must hold three shots")
		return
	var player: Node = await _spawn()
	player.keep_last_camera = true
	var starts: Array = []
	var done: Array[int] = [0]
	var handed: Array[float] = []
	player.shot_started.connect(func(i: int) -> void: starts.append([i, player.time]))
	player.finished.connect(func() -> void: done[0] += 1)
	player.handover.connect(func(_t: Transform3D, fov: float) -> void: handed.append(fov))
	await _play(player, demo)
	_run_to(player, demo.total_duration() - 0.2)
	if done[0] != 0:
		fail("finished too early")
	_run_to(player, demo.total_duration() + 1.0)
	player.skip()
	if starts.size() != 3:
		fail("expected three shot starts, got %s" % str(starts))
	else:
		for i: int in 3:
			if starts[i][0] != i or absf(starts[i][1] - demo.shots[i].start) > STEP + 0.001:
				fail("shot %d should start at %.1f s: %s" % [i, demo.shots[i].start, str(starts[i])])
	if done[0] != 1:
		fail("finished must be emitted once, got %d" % done[0])
	var camera: Camera3D = player.last_camera()
	if handed.size() != 1 or camera == null or not camera.is_inside_tree():
		fail("the last camera must stay alive and be handed over once")
	elif handed[0] <= camera.fov:
		fail("the full-screen fov must be wider than the band's (%.1f <= %.1f)" % [handed[0], camera.fov])
	if not player.warnings.is_empty():
		fail("the demo must play without warnings: %s" % str(player.warnings))
	await _free(player)


func test_the_music_position_is_the_clock_and_a_slow_frame_lands_in_the_right_shot() -> void:
	var demo: Resource = load(DEMO_PATH)
	var player: Node = await _spawn()
	var at: Array[float] = [0.0]
	player.clock_source = func() -> float: return at[0]
	await _play(player, demo)
	# The frames say 0.016 s, the music says more: the music wins.
	at[0] = 1.0
	player.advance(0.016)
	if absf(player.time - 1.0) > 0.001 or player.index != 0:
		fail("time must follow the music: %.3f, shot %d" % [player.time, player.index])
	# A frame so slow that it passes the cut.
	at[0] = demo.shots[1].start + 0.7
	player.advance(0.016)
	if player.index != 1:
		fail("after a slow frame shot 1 should be up, got %d" % player.index)
	var anim: AnimationPlayer = player.shot_node().get_node(^"AnimationPlayer")
	if absf(anim.current_animation_position - 0.7) > 0.02:
		fail("the shot's animation must sit at 0.7 s, is at %.3f" % anim.current_animation_position)
	await _free(player)


func test_fades_go_through_black_and_white_around_the_cut() -> void:
	var demo: Resource = load(DEMO_PATH)
	var cut_black: float = demo.shots[1].start
	var cut_white: float = demo.shots[2].start
	var player: Node = await _spawn()
	await _play(player, demo)
	_run_to(player, 1.5)
	if player.fade_amount() > 0.0:
		fail("no fade in the middle of a shot")
	_run_to(player, cut_black)
	if player.fade_amount() < 0.95 or player.fade_color().r > 0.1:
		fail("the second cut goes through black: %.2f %s" % [player.fade_amount(), player.fade_color()])
	_run_to(player, cut_white)
	if player.fade_amount() < 0.95 or player.fade_color().r < 0.9:
		fail("the third cut goes through white: %.2f %s" % [player.fade_amount(), player.fade_color()])
	player.settings.set_value(&"reduce_flashing", true)
	player.advance(0.0)
	if player.fade_amount() > 0.55:
		fail("reduce flashing must soften the white, got %.2f" % player.fade_amount())
	await _free(player)


func test_voice_and_subtitles_follow_the_clock_and_the_option() -> void:
	var demo: Resource = load(DEMO_PATH)
	var line: Resource = demo.lines[0]
	var sub: Resource = demo.subtitles[0]
	var player: Node = await _spawn()
	await _play(player, demo)
	if player.subtitle_text() != "" or not player.voice_players().is_empty():
		fail("nothing is said before its second")
	_run_to(player, maxf(line.start, sub.start) + 0.2)
	var voices: Array = player.voice_players()
	if voices.size() != 1 or voices[0].bus != &"Master":
		fail("the line must play on Master, got %d players" % voices.size())
	if player.music_player() == null or player.music_player().bus != AudioBuses.BUS_MUSIC:
		fail("the music must play on the Music bus")
	if player.subtitle_text() != sub.text:
		fail("expected the first subtitle, got '%s'" % player.subtitle_text())
	player.settings.set_value(&"story_captions", false)
	player.advance(0.0)
	if player.subtitle_text() != "":
		fail("the subtitle option must hide subtitles")
	player.settings.set_value(&"story_captions", true)
	_run_to(player, sub.start + sub.length + 0.15)
	if player.subtitle_text() == sub.text:
		fail("a subtitle must leave after its length")
	await _free(player)


func test_picture_is_widescreen_with_the_subtitle_in_the_lower_bar() -> void:
	var player: Node = await _spawn()
	for view: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080)]:
		player.layout(view)
		var picture: Rect2 = player.picture_rect()
		var text: Rect2 = player.subtitle_rect()
		if absf(picture.size.x - view.x) > 1.0 or absf(picture.size.x / picture.size.y - 2.39) > 0.01:
			fail("%s: picture must be full width at 2.39:1, got %s" % [view, picture])
		if absf(picture.position.y - (view.y - picture.end.y)) > 1.0:
			fail("%s: the bars must be equal, got %s" % [view, picture])
		if text.position.y < picture.end.y - 0.5 or text.end.y > view.y + 0.5:
			fail("%s: the subtitle must sit in the lower bar, got %s" % [view, text])
		if player.subtitle_font_size() < 28:
			fail("%s: subtitle too small (%d)" % [view, player.subtitle_font_size()])
	await _free(player)


func test_holding_a_key_skips_once() -> void:
	var demo: Resource = load(DEMO_PATH)
	var player: Node = await _spawn()
	var done: Array[int] = [0]
	player.finished.connect(func() -> void: done[0] += 1)
	await _play(player, demo)
	_run_to(player, 1.0)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	player._input(press)
	player._update_hold(0.3)
	if done[0] != 0 or player.hold_progress() < 0.4:
		fail("a short hold must only fill the ring")
	player._update_hold(0.4)
	player.skip()
	if done[0] != 1 or player.playing:
		fail("a held key must skip once, finished %d times" % done[0])
	await _tree().process_frame
	if not player.voice_players().is_empty() or player.music_player().playing:
		fail("a skip must stop the sound")
	await _free(player)


func test_missing_sound_and_shot_warn_once_and_the_film_goes_on() -> void:
	var demo: Resource = load(DEMO_PATH)
	var film := FilmScript.new()
	film.music_path = "res://ui/film/demo/no_music.ogg"
	for i: int in 3:
		var shot := FilmShot.new()
		shot.scene_path = demo.shots[0].scene_path if i != 1 else "res://ui/film/demo/no_shot.tscn"
		shot.start = float(i)
		shot.length = 1.0
		film.shots.append(shot)
		var line := FilmLine.new()
		line.voice_path = "res://ui/film/demo/no_voice.ogg"
		line.start = float(i)
		film.lines.append(line)
	var player: Node = await _spawn()
	var done: Array[int] = [0]
	player.finished.connect(func() -> void: done[0] += 1)
	await _play(player, film)
	_run_to(player, 4.0)
	if done[0] != 1:
		fail("the film must still end, finished %d times" % done[0])
	if player.warnings.size() != 3:
		fail("one warning each for music, shot and voice, got %s" % str(player.warnings))
	await _free(player)
