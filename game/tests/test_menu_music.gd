extends RefCounted
## #2139: title, credits and level clear music, with short generated streams in place of the files.

const MenuScene := preload("res://ui/menu/main_menu.tscn")
const ClearScene := preload("res://ui/level_clear/level_clear_screen.tscn")
const CreditsScene := preload("res://ui/menu/credits_screen.tscn")
const PATH := "res://audio/menu_music.gd"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _wav() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(8000)
	wav.data = data
	return wav


## The script, pointed at an empty folder so a real theme on disk changes nothing.
func _music(with_streams: bool) -> GDScript:
	var music := load(PATH) as GDScript
	if music == null:
		fail("res://audio/menu_music.gd is missing")
		return null
	music.call(&"reset")
	music.set(&"folder", "res://tests/no_such_music/")
	if with_streams:
		music.set(&"overrides", {&"title": _wav(), &"credits": _wav(), &"level_clear": _wav()})
	return music


func _done(music: GDScript) -> void:
	music.call(&"reset")
	music.set(&"folder", "res://audio/music/menu/")


func _menu() -> MainMenu:
	await _tree().process_frame
	var menu := MenuScene.instantiate() as MainMenu
	menu.allow_scene_change = false
	menu.allow_quit = false
	_tree().root.add_child(menu)
	await _tree().process_frame
	return menu


func _player(music: GDScript) -> AudioStreamPlayer:
	return music.call(&"player")


func _expect(music: GDScript, track: StringName, when: String) -> void:
	var now: StringName = music.call(&"current_track")
	if now != track:
		fail("%s: expected '%s', got '%s'" % [when, track, now])


func test_title_plays_looping_on_the_music_bus_and_never_restarts_between_title_screens() -> void:
	var music := _music(true)
	if music == null:
		return
	var menu: MainMenu = await _menu()
	_expect(music, &"title", "title screen")
	var player := _player(music)
	if not player.playing:
		fail("the title theme is not playing")
	if player.bus != &"Music":
		fail("the title theme is on bus %s" % player.bus)
	if (player.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_FORWARD:
		fail("the title theme does not loop")
	var starts: int = music.get(&"starts")
	menu.open_levels()
	menu.open_main()
	menu.open_options()
	menu.open_main()
	menu.open_codex()
	_expect(music, &"title", "after level select, options and Codex")
	if int(music.get(&"starts")) != starts:
		fail("the title theme restarted %d times" % (int(music.get(&"starts")) - starts))
	menu.free()
	_done(music)


func test_credits_play_theirs_and_back_returns_to_the_title() -> void:
	var music := _music(true)
	if music == null:
		return
	var menu: MainMenu = await _menu()
	menu.open_credits()
	_expect(music, &"credits", "credits")
	if (_player(music).stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_FORWARD:
		fail("the credits theme does not loop")
	menu.get_credits_screen().close()
	_expect(music, &"title", "back from the credits")
	menu.free()
	# Credits with no title behind them (the ending): closing them leaves silence.
	music.call(&"stop")
	var credits := CreditsScene.instantiate() as CreditsScreen
	credits.visible = false
	_tree().root.add_child(credits)
	await _tree().process_frame
	_expect(music, &"", "hidden credits (closing cinematic)")
	credits.open()
	_expect(music, &"credits", "ending credits")
	credits.close()
	_expect(music, &"", "ending credits closed")
	credits.free()
	_done(music)


func test_new_game_fades_the_title_out_in_0_8_s_before_the_opening() -> void:
	var music := _music(true)
	if music == null:
		return
	var preload_was: bool = OpeningRun.preload_level
	OpeningRun.preload_level = false
	var menu: MainMenu = await _menu()
	menu.allow_scene_change = true
	menu.begin_new_game()
	if menu.get_opening() != null:
		fail("the opening started over the title theme")
	var player := _player(music)
	music.call(&"step", 0.4)
	if not player.playing or player.volume_db >= -3.0 or player.volume_db < -12.0:
		fail("half way through the fade: playing %s at %.1f dB" % [player.playing, player.volume_db])
	music.call(&"step", 0.41)
	if player.playing:
		fail("the title theme still plays after 0.8 s")
	await _tree().create_timer(1.0, true, false, true).timeout
	var opening: OpeningRun = menu.get_opening()
	if opening == null:
		fail("the opening never started")
	else:
		opening.free()
	menu.free()
	OpeningRun.preload_level = preload_was
	_done(music)


func test_continue_fades_the_title_behind_the_loading_screen() -> void:
	var music := _music(true)
	if music == null:
		return
	var menu: MainMenu = await _menu()
	menu.launch_scene(MainMenu.LEVEL_1_SCENE)
	_expect(music, &"title", "the moment of Continue")
	if music.call(&"is_audible"):
		fail("Continue did not start the fade")
	music.call(&"step", 0.81)
	_expect(music, &"", "0.8 s after Continue")
	menu.free()
	_done(music)


func test_level_clear_card_plays_its_one_shot_and_leaving_fades_it() -> void:
	var music := _music(true)
	if music == null:
		return
	await _tree().process_frame
	var card := ClearScene.instantiate() as LevelClearScreen
	card.allow_scene_change = false
	_tree().root.add_child(card)
	card.open(&"level_1", 90.0)
	_expect(music, &"level_clear", "card landed")
	if (_player(music).stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED:
		fail("the level clear sting loops")
	card.go_to_main_menu()
	if music.call(&"is_audible"):
		fail("leaving the card did not fade its music")
	card.free()
	_done(music)


func test_missing_files_play_nothing() -> void:
	var music := _music(false)
	if music == null:
		return
	var menu: MainMenu = await _menu()
	_expect(music, &"", "title with no file")
	menu.open_credits()
	_expect(music, &"", "credits with no file")
	music.call(&"level_clear")
	_expect(music, &"", "level clear with no file")
	if _player(music).playing:
		fail("something plays with no files")
	menu.free()
	_done(music)
