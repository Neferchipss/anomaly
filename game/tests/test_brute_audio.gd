extends RefCounted
## Headless tests for the Brute's sounds (#413): presence loop from spawn to death, fire loop with a
## wind-down on the sweep signals, the drum shatter, and the stomp / charge stubs.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AudioScript := preload("res://audio/brute_audio.gd")
const SynthScript := preload("res://audio/sfx/brute/brute_sfx_synth.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")
const EnemySynth := preload("res://enemies/base/enemy_audio_synth.gd")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_sounds_are_mono_unclipped_and_loops_are_seamless() -> void:
	for cue: StringName in SynthScript.CUES:
		var wav: AudioStreamWAV = SynthScript.get_stream(cue)
		_check(wav != null, "no stream for %s" % cue)
		if wav == null:
			continue
		var info: Dictionary = CombatSynth.analyze_stream(wav)
		print("[BRUTE-AUDIO] %s: %.2f s, peak %.3f (%.1f dBFS), rms %.3f, zcr %.0f Hz" % [
			cue, info["duration_s"], info["peak"], 20.0 * log(maxf(info["peak"], 0.00001)) / log(10.0),
			info["rms"], info["zero_crossing_hz"]])
		_check(not wav.stereo, "%s must be mono for 3D" % cue)
		_check(info["peak"] > 0.7 and info["peak"] <= 0.95, "%s peak %.2f" % [cue, info["peak"]])
		_check(info["rms"] > 0.05, "%s is nearly silent" % cue)
		if cue in SynthScript.LOOPS:
			_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s must loop" % cue)
			var last: int = wav.data.size() / 2 - 1
			var jump: int = absi(wav.data.decode_s16(0) - wav.data.decode_s16(last * 2))
			# percussive loops jump at every shot: the seam may not be worse than the worst jump inside
			var worst: int = 0
			for i: int in last:
				worst = maxi(worst, absi(wav.data.decode_s16((i + 1) * 2) - wav.data.decode_s16(i * 2)))
			_check(jump <= worst, "%s loop point clicks (%d > %d)" % [cue, jump, worst])
		else:
			_check(wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s must not loop" % cue)
	_check(absf(SynthScript.get_stream(&"fire").get_length() - 1.0) < 0.01, "fire loop should be 1 s (14 ticks)")
	_check(SynthScript.get_stream(&"shatter").get_length() >= 1.2, "shatter should ring for over a second")
	_check(SynthScript.get_stream(&"shatter").get_length() <= 2.5, "shatter should not drag")


func test_presence_loop_is_distinct_from_claw_and_pouncer_loops() -> void:
	var brute: Dictionary = CombatSynth.analyze_stream(SynthScript.get_stream(&"presence"))
	var claw: Dictionary = CombatSynth.analyze_stream(EnemySynth.get_cue_stream(EnemySynth.CUE_JACKAL_CLAW))
	var pouncer: Dictionary = CombatSynth.analyze_stream(EnemySynth.get_cue_stream(EnemySynth.CUE_JACKAL_POUNCER))
	_check(brute["zero_crossing_hz"] < claw["zero_crossing_hz"] * 0.9,
		"presence zcr %.0f vs claw %.0f" % [brute["zero_crossing_hz"], claw["zero_crossing_hz"]])
	_check(brute["zero_crossing_hz"] < pouncer["zero_crossing_hz"] * 0.25,
		"presence zcr %.0f vs pouncer %.0f" % [brute["zero_crossing_hz"], pouncer["zero_crossing_hz"]])


func test_presence_is_placeable_from_30_m() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	var presence: AudioStreamPlayer3D = audio.get_player(&"presence")
	_check(presence.max_distance >= 60.0, "presence fades out at %.0f m" % presence.max_distance)
	# inverse-distance gain at 30 m, against the quiet bed the Claw loop leaves at the same distance
	var at_30_db: float = presence.volume_db + 20.0 * log(presence.unit_size / 30.0) / log(10.0)
	var claw_at_30_db: float = Tune.data.enemy_audio_loop_volume_db \
		+ 20.0 * log(Tune.data.enemy_audio_loop_unit_size_m / 30.0) / log(10.0)
	_check(at_30_db > -14.0, "presence only %.1f dB at 30 m" % at_30_db)
	_check(at_30_db > claw_at_30_db + 6.0, "presence %.1f dB vs claw loop %.1f dB at 30 m" % [at_30_db, claw_at_30_db])
	_check(presence.panning_strength > 1.0, "presence must pan")
	_check(String(presence.bus).to_lower() == "sfx", "presence not on the SFX bus")
	_cleanup(world)


func test_presence_starts_on_spawn_and_stops_on_death() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	_check(audio.is_presence_playing(), "presence loop did not start on spawn")
	_check(audio.get_player(&"presence").stream == SynthScript.get_stream(&"presence"), "wrong presence stream")
	brute.emit_signal(&"gatling_sweep_started", 1.6)
	_check(audio.is_fire_playing(), "fire should be running mid-sweep")
	brute.call(&"_die", null, false)
	_check(bool(brute.get(&"is_dead")), "brute did not die")
	_check(not audio.is_presence_playing(), "presence kept playing after death")
	_check(not audio.is_fire_playing(), "fire kept playing after death")
	_cleanup(world)


func test_fire_loop_follows_the_sweep_with_a_wind_down() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	var played: Array[StringName] = []
	audio.sound_played.connect(func(cue: StringName, _p: AudioStreamPlayer3D) -> void: played.append(cue))
	_check(not audio.is_fire_playing(), "fire must be silent before the sweep")
	brute.emit_signal(&"gatling_spinup_started", 1.0)
	_check(not audio.is_fire_playing(), "fire must not start with the spin-up (the whine owns it)")
	brute.emit_signal(&"gatling_sweep_started", 1.6)
	_check(audio.is_fire_playing(), "fire loop did not start on gatling_sweep_started")
	_check(audio.get_player(&"fire").stream == SynthScript.get_stream(&"fire"), "wrong fire stream")
	_check(audio.is_presence_playing(), "presence should keep going under the fire")
	brute.emit_signal(&"gatling_sweep_ended")
	_check(not audio.is_fire_playing(), "fire loop did not stop on gatling_sweep_ended")
	_check(audio.get_player(&"winddown").playing, "wind-down did not play on gatling_sweep_ended")
	_check(str(played) == str([&"fire", &"winddown"]), "played %s" % str(played))
	# a second sweep cuts the wind-down tail and fires again
	brute.emit_signal(&"gatling_sweep_started", 1.6)
	_check(audio.is_fire_playing() and not audio.get_player(&"winddown").playing, "second sweep did not restart cleanly")
	_cleanup(world)


func test_drum_break_plays_the_shatter_and_ends_the_fire() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	brute.emit_signal(&"gatling_sweep_started", 1.6)
	# what the Brute does when the drum breaks mid-sweep: cancel the sweep, then announce the break
	brute.call(&"_on_drum_hitbox_broken", &"feed_drum")
	var shatter: AudioStreamPlayer3D = audio.get_player(&"shatter")
	_check(shatter.playing, "drum break did not play the shatter")
	_check(shatter.stream == SynthScript.get_stream(&"shatter"), "wrong shatter stream")
	_check(not audio.is_fire_playing(), "fire kept going after the drum broke")
	_check(not audio.get_player(&"winddown").playing, "wind-down should give way to the shatter")
	_check(shatter.volume_db > audio.get_player(&"fire").volume_db, "shatter must be the loudest cue")
	_check(audio.is_presence_playing(), "a Brute with a broken drum still rumbles")
	_cleanup(world)


func test_wind_down_is_silent_for_a_brute_that_died_mid_sweep() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	brute.emit_signal(&"gatling_sweep_started", 1.6)
	brute.call(&"_die", null, false)
	brute.emit_signal(&"gatling_sweep_ended")
	_check(not audio.get_player(&"winddown").playing, "a dead Brute must not wind down")
	_cleanup(world)


func test_stomp_and_charge_stubs_exist_and_are_silent() -> void:
	var world := _make_world()
	var brute: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = brute.get_node("BruteAudio")
	_check(audio.has_method(&"play_stomp") and audio.has_method(&"play_charge"), "stubs missing")
	audio.play_stomp()
	audio.play_charge()
	_check(not audio.is_fire_playing() and not audio.get_player(&"shatter").playing, "stubs must stay silent for now")
	_cleanup(world)


func _make_world() -> Node3D:
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	_tree().root.add_child(world)
	return world


func _spawn(world: Node3D) -> Node3D:
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	world.add_child(brute)
	return brute


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(world: Node) -> void:
	for p: Node in _tree().get_nodes_in_group(&"attack_token_pool"):
		p.call(&"clear_all")
	world.get_parent().remove_child(world)
	world.free()
