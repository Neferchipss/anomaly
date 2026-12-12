extends RefCounted
## The final boss's own music (#1686): the Layer plan in audio/music/SUNO-PROMPTS.md, row by row.
## Events are emitted in fight order and `advance()` is stepped by hand, so no audio has to play.

const BOSS_MUSIC_PATH := "res://audio/boss_music.tscn"
const COMBAT_MUSIC_PATH := "res://audio/combat_music.tscn"
const STAGE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const L1 := "res://audio/music/arena_l1/"
## Stand-ins play at the arena loop's tempo (140 BPM, 4/4).
const BAR_S := 240.0 / 140.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(path: String = BOSS_MUSIC_PATH) -> Node:
	var packed := load(path) as PackedScene
	if packed == null:
		fail("cannot load %s" % path)
		return null
	var inst: Node = packed.instantiate()
	if path == BOSS_MUSIC_PATH:
		inst.set(&"auto_advance", false)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(inst)
	await tree.process_frame # the runner's root is ready only after a frame
	return inst


func _despawn(inst: Node) -> void:
	inst.get_parent().remove_child(inst)
	inst.free()


## `advance()` in small steps, the way frames would.
func _run(music: Node, seconds: float) -> void:
	var left: float = seconds
	while left > 0.00001:
		var step: float = minf(left, 0.05)
		music.call(&"advance", step)
		left -= step


func _active(music: Node, expected: Array, context: String) -> void:
	var actual: Array = music.call(&"get_active_layers")
	if str(actual) != str(expected):
		fail("%s: expected %s, got %s" % [context, str(expected), str(actual)])


func _gain(music: Node, layer: StringName) -> float:
	return float(music.call(&"get_layer_gain", layer))


func _near(actual: float, expected: float, context: String, tolerance: float = 0.02) -> void:
	if absf(actual - expected) > tolerance:
		fail("%s: expected %.3f, got %.3f" % [context, expected, actual])


func _start_phase_1(music: Node) -> void:
	Events.boss_started.emit([4, 3, 4] as Array[int])
	Events.boss_phase_changed.emit(1)
	_run(music, float(music.call(&"get_bar_s")) + 0.6)


func _cut_anchors() -> void:
	Events.boss_weakpoint_destroyed.emit(&"anchor_3", 0)


func test_layer_plan_in_fight_order() -> void:
	var music: Node = await _spawn()
	if music == null:
		return
	_active(music, [], "before the fight")

	Events.boss_started.emit([4, 3, 4] as Array[int])
	_active(music, [&"boss_p1_horn"], "boss_started")
	_run(music, 0.5)
	_near(_gain(music, &"boss_p1_horn"), 0.5, "horn halfway through its 1.0 s fade in", 0.06)

	# Phase 1: the drop waits for the next bar line.
	var bar: float = music.call(&"get_bar_s")
	Events.boss_phase_changed.emit(1)
	_active(music, [&"boss_p1_horn"], "phase 1 before the bar line")
	_run(music, bar - 0.5 - 0.05)
	_active(music, [&"boss_p1_horn"], "just before the bar line")
	_run(music, 0.1)
	_active(music, [&"boss_p1_horn", &"boss_p1_low", &"boss_p1_gtr"], "phase 1 drop")

	# The breath: drums and guitars out in 0.5 s, the horn hangs at -3 dB.
	_run(music, 2.0)
	Events.boss_window.emit(4.0)
	_active(music, [&"boss_p1_horn"], "window after phase 1")
	_run(music, 0.55)
	_near(_gain(music, &"boss_p1_low"), 0.0, "drums gone after 0.5 s")
	_near(_gain(music, &"boss_p1_gtr"), 0.0, "guitars gone after 0.5 s")
	_near(_gain(music, &"boss_p1_horn"), db_to_linear(-3.0), "horn -3 dB in the window")
	_run(music, 3.45)

	# Phase 2: on a bar line, one bar of crossfade from the horn bed.
	Events.boss_phase_changed.emit(2)
	_active(music, [&"boss_p1_horn"], "phase 2 before the bar line")
	_run(music, bar + 0.05)
	_active(music, [&"boss_p2"], "phase 2")
	_run(music, bar)
	_near(_gain(music, &"boss_p2"), 1.0, "p2 full after a bar")
	_near(_gain(music, &"boss_p1_horn"), 0.0, "horn gone after a bar")

	# Window after Climb: duck -9 dB, then silence over the 4 s window.
	Events.boss_window.emit(4.0)
	_run(music, 0.3)
	if _gain(music, &"boss_p2") > db_to_linear(-9.0) + 0.01 or _gain(music, &"boss_p2") < 0.2:
		fail("p2 should duck to about -9 dB first, got %.3f" % _gain(music, &"boss_p2"))
	_run(music, 3.75)
	_near(_gain(music, &"boss_p2"), 0.0, "p2 silent at the end of the window")
	_active(music, [], "end of window 2")

	# Phase 3: hard cut on a bar line, 0.5 s crossfade.
	Events.boss_phase_changed.emit(3)
	_run(music, bar + 0.05)
	_active(music, [&"boss_p3"], "phase 3")
	_run(music, 0.5)
	_near(_gain(music, &"boss_p3"), 1.0, "p3 full after 0.5 s")

	# A cable that is not the last one changes nothing.
	Events.boss_weakpoint_destroyed.emit(&"anchor_1", 2)
	_active(music, [&"boss_p3"], "third cable left")

	# The 4th cut: the finisher at once, no wait for a bar line.
	_cut_anchors()
	_active(music, [&"boss_finisher"], "iris opens")
	_run(music, 0.55)
	_near(_gain(music, &"boss_finisher"), 1.0, "finisher full after 0.5 s")

	# The kill: true silence for 1.5 s, then boss_end over 4 s.
	Events.boss_weakpoint_destroyed.emit(&"iris", 0)
	Events.boss_phase_changed.emit(4)
	Events.boss_defeated.emit()
	# NEFER's killing hit, when it is in, plays before the silence; the stand-in is nothing.
	var hit: Array = music.call(&"get_stem_paths", &"boss_finisher_hit")
	_active(music, [] if hit.is_empty() else [&"boss_finisher_hit"], "boss_defeated")
	if not hit.is_empty():
		_run(music, (load(hit[0]) as AudioStream).get_length())
	if not (music.call(&"get_audible_layers") as Array).is_empty():
		fail("something is audible right at the kill: %s" % str(music.call(&"get_audible_layers")))
	for i: int in 29: # 1.45 s of the 1.5 s
		_run(music, 0.05)
		if bool(music.call(&"is_any_player_playing")):
			fail("a player runs %.2f s into the silence" % ((i + 1) * 0.05))
			break
	_run(music, 0.15)
	_active(music, [&"boss_end"], "after the silence")
	_run(music, 1.9)
	_near(_gain(music, &"boss_end"), 0.5, "boss_end halfway through its 4 s fade", 0.05)
	_run(music, 2.1)
	_near(_gain(music, &"boss_end"), 1.0, "boss_end full")
	Events.boss_defeated.emit()
	_near(_gain(music, &"boss_end"), 1.0, "a second boss_defeated must not restart boss_end")
	_despawn(music)


func test_finisher_that_runs_out_hands_back_to_phase_3() -> void:
	var music: Node = await _spawn()
	if music == null:
		return
	_start_phase_1(music)
	Events.boss_phase_changed.emit(2)
	_run(music, 4.0)
	Events.boss_phase_changed.emit(3)
	_run(music, 3.0)
	_cut_anchors()
	var length: float = (load(music.call(&"get_stem_paths", &"boss_finisher")[0]) as AudioStream).get_length()
	_run(music, length - 0.2)
	_active(music, [&"boss_finisher"], "finisher still playing")
	_run(music, 0.4)
	_active(music, [&"boss_p3"], "finisher over, boss alive")
	_despawn(music)


func test_cables_all_cut_during_the_window_open_on_the_finisher() -> void:
	var music: Node = await _spawn()
	if music == null:
		return
	_start_phase_1(music)
	Events.boss_phase_changed.emit(2)
	_run(music, 4.0)
	Events.boss_window.emit(4.0)
	_cut_anchors()
	_active(music, [], "cut during the window: the breath goes on")
	_run(music, 4.0)
	Events.boss_phase_changed.emit(3)
	_active(music, [&"boss_finisher"], "phase 3 starts with the iris open")
	_despawn(music)


func test_checkpoint_restart_replays_the_phase_from_bar_1() -> void:
	var music: Node = await _spawn()
	if music == null:
		return
	_start_phase_1(music)
	Events.boss_phase_changed.emit(2)
	_run(music, 6.0)
	Events.boss_window.emit(4.0)
	_run(music, 2.0)
	Events.boss_phase_changed.emit(2) # what the controller does on restart_requested
	_active(music, [&"boss_p2"], "restart in phase 2")
	_near(float(music.call(&"get_bed_time_s")), 0.0, "p2 from bar 1", 0.001)
	_run(music, 0.6)
	_near(_gain(music, &"boss_p2"), 1.0, "p2 back at full")

	Events.boss_phase_changed.emit(3)
	_run(music, 3.0)
	_cut_anchors()
	Events.boss_phase_changed.emit(3)
	_active(music, [&"boss_p3"], "restart in phase 3 after the iris opened")
	_near(float(music.call(&"get_bed_time_s")), 0.0, "p3 from bar 1", 0.001)
	_despawn(music)


func test_stand_ins_bus_volume_and_loops() -> void:
	var music: Node = await _spawn()
	if music == null:
		return
	var expected: Dictionary = {
		&"boss_p1_horn": [L1 + "ambience.ogg"],
		&"boss_p1_low": [L1 + "wave1.ogg"],
		&"boss_p1_gtr": [L1 + "wave2.ogg"],
		&"boss_p2": [L1 + "wave3.ogg", L1 + "wave1.ogg"],
		&"boss_p3": [L1 + "rage.ogg"],
		&"boss_finisher": [L1 + "rage.ogg"],
		&"boss_finisher_hit": [],
		&"boss_end": [L1 + "ambience.ogg"],
	}
	# With NEFER's files in, each layer plays its own file instead.
	for layer: StringName in expected:
		var real: String = "res://audio/music/boss_heart/%s.ogg" % layer
		var want: Array = [real] if ResourceLoader.exists(real) else expected[layer]
		var got: Array = music.call(&"get_stem_paths", layer)
		if str(got) != str(want):
			fail("%s plays %s, expected %s" % [layer, str(got), str(want)])
	if not ResourceLoader.exists("res://audio/music/boss_heart/boss_p1_horn.ogg"):
		_near(float(music.call(&"get_bar_s")), BAR_S, "stand-in bar length", 0.001)
	if music.call(&"get_music_bus") != &"Music":
		fail("expected the Music bus, got %s" % str(music.call(&"get_music_bus")))
	_start_phase_1(music)
	_near(float(music.call(&"get_layer_volume_db", &"boss_p1_low")), Tune.data.music_boss_db, "layer trim from Tune")
	for player: Node in music.get_children():
		var stream: AudioStream = (player as AudioStreamPlayer).stream
		var subs: Array = [stream]
		if stream is AudioStreamSynchronized:
			subs = []
			for i: int in (stream as AudioStreamSynchronized).stream_count:
				subs.append((stream as AudioStreamSynchronized).get_sync_stream(i))
		var one_shot: bool = String(player.name).begins_with("boss_finisher")
		for sub: AudioStreamOggVorbis in subs:
			if sub.loop == one_shot:
				fail("%s: loop should be %s" % [player.name, str(not one_shot)])
	if not (load(L1 + "rage.ogg") as AudioStreamOggVorbis).loop:
		fail("the arena's own rage.ogg must keep looping")
	_despawn(music)


func test_stage_has_one_boss_music_and_combat_music_goes_quiet() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node = (load(STAGE_PATH) as PackedScene).instantiate()
	tree.root.add_child(stage)
	await tree.process_frame
	var found: Array[Node] = stage.find_children("BossMusic*", "", true, false)
	if found.size() != 1:
		fail("expected exactly one BossMusic in l5_boss_heart.tscn, found %d" % found.size())

	var combat: Node = await _spawn(COMBAT_MUSIC_PATH)
	Events.arena_started.emit(&"before_boss")
	combat.call(&"advance_fades", 1.0)
	Events.boss_started.emit([4, 3, 4] as Array[int])
	_quiet(combat, "boss_started")
	Events.wave_started.emit(&"before_boss", 2)
	_quiet(combat, "a wave on the boss stage")
	Events.rage_activated.emit()
	_quiet(combat, "Rage")
	Events.rage_ended.emit()
	_quiet(combat, "Rage over")
	Events.boss_defeated.emit()
	Events.rage_activated.emit()
	_quiet(combat, "after boss_defeated")
	Events.rage_ended.emit()
	# The next ordinary arena brings it back.
	Events.arena_started.emit(&"after_boss")
	combat.call(&"advance_fades", 1.0)
	if str(combat.call(&"get_audible_layers")) != str([&"wave_1"]):
		fail("next arena: expected wave_1, got %s" % str(combat.call(&"get_audible_layers")))
	Events.arena_cleared.emit(&"after_boss")
	_despawn(combat)
	_despawn(stage)


func _quiet(combat: Node, context: String) -> void:
	combat.call(&"advance_fades", 1.0)
	var heard: Array = combat.call(&"get_audible_layers", 0.001)
	if not heard.is_empty() or (combat.call(&"get_audio_player") as AudioStreamPlayer).playing:
		fail("CombatMusic audible after %s: %s" % [context, str(heard)])
