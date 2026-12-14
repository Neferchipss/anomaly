extends RefCounted
## #2118: one loudness for the whole game. Music up in quiet stretches, down under the boss, ducked 5 dB
## (80 ms in, 250 ms out) under the sounds that must cut through; a Master limiter under -1 dB; the two
## cinematics' sound tracks play.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const CombatFxScene := preload("res://audio/combat_audio.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func runner() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_master_limiter_keeps_true_peak_under_minus_one() -> void:
	AudioBusesScript.ensure_loaded()
	var ceiling: float = 0.0
	for i: int in AudioServer.get_bus_effect_count(0):
		var effect := AudioServer.get_bus_effect(0, i) as AudioEffectHardLimiter
		if effect != null and AudioServer.is_bus_effect_enabled(0, i):
			ceiling = effect.ceiling_db
	if ceiling > -1.0:
		fail("Master hard limiter ceiling is %.1f dB, need -1 or lower" % ceiling)


func test_combat_audio_carries_the_mix_and_cinematic_nodes() -> void:
	var audio: Node = CombatFxScene.instantiate()
	for child: String in ["MusicMix", "CinematicAudio"]:
		if audio.get_node_or_null(child) == null:
			fail("combat_audio.tscn has no %s child" % child)
	audio.free()


func test_music_level_follows_the_game() -> void:
	var mix: Node = _mix()
	var quiet: float = mix.call(&"target_db")
	Events.arena_started.emit(&"test_arena")
	var fight: float = mix.call(&"target_db")
	var weakpoints: Array[int] = [3, 3, 1]
	Events.boss_started.emit(weakpoints)
	var boss: float = mix.call(&"target_db")
	Events.boss_defeated.emit()
	var after: float = mix.call(&"target_db")
	if not (quiet > fight and fight > boss and is_equal_approx(after, quiet)):
		fail("expected quiet > fight > boss and quiet after, got %s %s %s %s" % [quiet, fight, boss, after])
	mix.free()


func test_duck_is_5_db_in_80_ms_and_out_in_250_ms() -> void:
	var mix: Node = _mix()
	var voice := AudioStreamPlayer.new()
	voice.stream = load("res://audio/sfx/combat/sfx_combat_parry_clang_01.ogg")
	runner().root.add_child(voice)
	voice.play()
	mix.call(&"advance", 0.04)
	_near(mix.get(&"duck_db"), -2.5, "half way down after 40 ms")
	mix.call(&"advance", 0.04)
	_near(mix.get(&"duck_db"), -5.0, "down after 80 ms")
	voice.stop()
	mix.call(&"advance", 0.125)
	_near(mix.get(&"duck_db"), -2.5, "half way up after 125 ms")
	mix.call(&"advance", 0.125)
	_near(mix.get(&"duck_db"), 0.0, "back after 250 ms")
	voice.free()
	mix.free()


func test_voice_and_heartbeat_cut_through_but_gunfire_does_not() -> void:
	var mix: Node = _mix()
	for path: String in ["res://audio/cinematic/opening/voice_01.ogg", "res://audio/sfx/combat/sfx_combat_parry_chime_01.ogg"]:
		if not mix.call(&"is_cut_through", load(path)):
			fail("%s should duck the music" % path)
	if mix.call(&"is_cut_through", load("res://audio/sfx/weapons/sfx_weapon_dry_fire_01.ogg")):
		fail("a weapon sound must not duck the music")
	var heartbeat := LowHealthHeartbeat.new()
	if not mix.call(&"is_cut_through", heartbeat.get_player().stream):
		fail("the low-health heartbeat should duck the music")
	heartbeat.free()
	mix.free()


func test_flyover_and_closing_play_their_sound_tracks() -> void:
	var audio: Node = load("res://audio/cinematic_audio.gd").new()
	runner().root.add_child(audio)
	var flyover: Node = load("res://levels/cinematics/flyover.gd").new()
	runner().root.add_child(flyover)
	if audio.get_node_or_null(^"Flyover") == null:
		fail("no flyover sound")
	var closing: Node = load("res://levels/cinematics/closing_cinematic.gd").new()
	runner().root.add_child(closing)
	if audio.get_node_or_null(^"HeartStops") == null or audio.get_node_or_null(^"SecondLight") == null:
		fail("no closing sounds")
	flyover.free()
	closing.free()
	audio.free()


func _mix() -> Node:
	var mix: Node = load("res://audio/music_mix.gd").new()
	runner().root.add_child(mix)
	return mix


func _near(got: float, want: float, what: String) -> void:
	if absf(got - want) > 0.05:
		fail("%s: expected %.2f dB, got %.2f" % [what, want, got])


func test_comic_voice_and_sounds_are_lifted_to_cinematic_loudness() -> void:
	# the CombatFx autoload carries the one CinematicAudio of the running game
	var comic: Node = load("res://ui/cinematic/comic_player.tscn").instantiate()
	runner().root.add_child(comic)
	var voice := AudioStreamPlayer.new()
	comic.add_child(voice)
	_near(voice.volume_db, 1.5, "a comic voice or sound")
	var other := AudioStreamPlayer.new()
	runner().root.add_child(other)
	_near(other.volume_db, 0.0, "any other player")
	other.free()
	comic.free()


func test_boss_trims_the_effects_by_2_db_and_the_ceiling_leaves_room() -> void:
	var mix: Node = _mix()
	var weakpoints: Array[int] = [3, 3, 1]
	Events.boss_started.emit(weakpoints)
	mix.call(&"advance", 1.0)
	_near(_sfx_trim_db(), -2.0, "effects under the boss")
	Events.boss_defeated.emit()
	mix.call(&"advance", 1.0)
	_near(_sfx_trim_db(), 0.0, "effects after the boss")
	mix.free()
	_near(AudioBusesScript.MASTER_CEILING_DB, -2.5, "Master ceiling")


func _sfx_trim_db() -> float:
	var bus: int = AudioBusesScript.find_bus_index(AudioBusesScript.BUS_SFX)
	for i: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i).resource_name == "BossTrim":
			return (AudioServer.get_bus_effect(bus, i) as AudioEffectAmplify).volume_db
	return 99.0
