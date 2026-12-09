extends RefCounted
## Headless tests for the Herald's sounds (#474): every signal plays its sound, the presence loop
## starts on spawn and stops on death, and the loop stands apart from the other enemy loops.

const HeraldScene := preload("res://enemies/herald/herald.tscn")
const AudioScript := preload("res://audio/herald_audio.gd")
const SynthScript := preload("res://audio/sfx/herald/herald_sfx_synth.gd")
const BruteSynth := preload("res://audio/sfx/brute/brute_sfx_synth.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")
const EnemySynth := preload("res://enemies/base/enemy_audio_synth.gd")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_sounds_are_mono_unclipped_and_the_loop_is_seamless() -> void:
	for cue: StringName in SynthScript.CUES:
		var wav: AudioStreamWAV = SynthScript.get_stream(cue)
		_check(wav != null, "no stream for %s" % cue)
		if wav == null:
			continue
		var info: Dictionary = CombatSynth.analyze_stream(wav)
		print("[HERALD-AUDIO] %s: %.2f s, peak %.3f (%.1f dBFS), rms %.3f, zcr %.0f Hz" % [
			cue, info["duration_s"], info["peak"], 20.0 * log(maxf(info["peak"], 0.00001)) / log(10.0),
			info["rms"], info["zero_crossing_hz"]])
		_check(not wav.stereo, "%s must be mono for 3D" % cue)
		_check(info["peak"] > 0.7 and info["peak"] <= 0.97, "%s peak %.2f" % [cue, info["peak"]])
		_check(info["rms"] > 0.05, "%s is nearly silent" % cue)
		if cue in SynthScript.LOOPS:
			_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s must loop" % cue)
			var last: int = wav.data.size() / 2 - 1
			var jump: int = absi(wav.data.decode_s16(0) - wav.data.decode_s16(last * 2))
			var worst: int = 0
			for i: int in last:
				worst = maxi(worst, absi(wav.data.decode_s16((i + 1) * 2) - wav.data.decode_s16(i * 2)))
			_check(jump <= worst, "%s loop point clicks (%d > %d)" % [cue, jump, worst])
		else:
			_check(wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s must not loop" % cue)


func test_presence_loop_is_distinct_from_the_other_enemy_loops() -> void:
	var herald: Dictionary = CombatSynth.analyze_stream(SynthScript.get_stream(&"presence"))
	var others: Dictionary = {
		"claw": EnemySynth.get_cue_stream(EnemySynth.CUE_JACKAL_CLAW),
		"pouncer": EnemySynth.get_cue_stream(EnemySynth.CUE_JACKAL_POUNCER),
		"brute": BruteSynth.get_stream(&"presence"),
	}
	for key: String in others:
		var other: Dictionary = CombatSynth.analyze_stream(others[key])
		print("[HERALD-AUDIO] presence zcr %.0f Hz vs %s %.0f Hz" % [herald["zero_crossing_hz"], key, other["zero_crossing_hz"]])
		var ratio: float = herald["zero_crossing_hz"] / maxf(other["zero_crossing_hz"], 1.0)
		_check(ratio < 0.85 or ratio > 1.18, "presence zcr %.0f too close to %s %.0f" % [
			herald["zero_crossing_hz"], key, other["zero_crossing_hz"]])


func test_presence_is_placeable_from_30_m() -> void:
	var world := _make_world()
	var herald: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = herald.get_node("HeraldAudio")
	var presence: AudioStreamPlayer3D = audio.get_player(&"presence")
	_check(presence.max_distance >= 60.0, "presence fades out at %.0f m" % presence.max_distance)
	var at_30_db: float = presence.volume_db + 20.0 * log(presence.unit_size / 30.0) / log(10.0)
	var claw_at_30_db: float = Tune.data.enemy_audio_loop_volume_db \
		+ 20.0 * log(Tune.data.enemy_audio_loop_unit_size_m / 30.0) / log(10.0)
	_check(at_30_db > -14.0, "presence only %.1f dB at 30 m" % at_30_db)
	_check(at_30_db > claw_at_30_db + 6.0, "presence %.1f dB vs claw loop %.1f dB at 30 m" % [at_30_db, claw_at_30_db])
	_check(String(presence.bus).to_lower() == "sfx", "presence not on the SFX bus")
	_cleanup(world)


func test_presence_starts_on_spawn_and_stops_on_death() -> void:
	var world := _make_world()
	var herald: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = herald.get_node("HeraldAudio")
	_check(audio.is_presence_playing(), "presence loop did not start on spawn")
	_check(audio.get_player(&"presence").stream == SynthScript.get_stream(&"presence"), "wrong presence stream")
	herald.call(&"_die", null, false)
	_check(bool(herald.get(&"is_dead")), "herald did not die")
	_check(not audio.is_presence_playing(), "presence kept playing after death")
	herald.emit_signal(&"blast_fired", false)
	_check(not audio.get_player(&"blast").playing, "a dead Herald must not blast")
	_cleanup(world)


func test_each_signal_plays_its_sound() -> void:
	var world := _make_world()
	var herald: Node3D = _spawn(world)
	await _tree().physics_frame
	var audio: AudioScript = herald.get_node("HeraldAudio")
	var played: Array[StringName] = []
	audio.sound_played.connect(func(cue: StringName, _p: AudioStreamPlayer3D) -> void: played.append(cue))
	var ally := Node3D.new()
	world.add_child(ally)
	var base_pitch: float = audio.get_player(&"presence").pitch_scale
	herald.emit_signal(&"cable_attached", ally)
	_check(audio.get_player(&"attach").playing, "cable_attached did not snap")
	_check(is_equal_approx(audio.get_player(&"attach").pitch_scale, base_pitch), "attach should be at normal pitch")
	herald.emit_signal(&"cable_removed", ally, &"died")
	_check(audio.get_player(&"removed").playing, "cable_removed did not play")
	herald.emit_signal(&"cable_removed", ally, &"burst")
	_check(audio.get_player(&"attach").pitch_scale < base_pitch * 0.8, "burst removal should be the attach snap pitched down")
	herald.emit_signal(&"blast_tell_started", 0.7)
	var tell: AudioStreamPlayer3D = audio.get_player(&"tell")
	_check(tell.playing, "blast_tell_started did not play the howl")
	_check(absf(tell.stream.get_length() / tell.pitch_scale - 0.7) < 0.01, "tell howl does not last duration_s")
	herald.emit_signal(&"blast_tell_started", 1.4)
	_check(absf(tell.stream.get_length() / tell.pitch_scale - 1.4) < 0.01, "tell howl does not follow a longer duration_s")
	herald.emit_signal(&"blast_fired", true)
	_check(audio.get_player(&"blast").playing, "blast_fired did not play the blast")
	_check(not tell.playing, "the howl should end with the blast")
	herald.emit_signal(&"crown_broken")
	_check(audio.get_player(&"crown").playing, "crown_broken did not play the shriek")
	_check(audio.is_presence_playing(), "a Herald with a blown crown still hums")
	_check(played == [&"attach", &"removed", &"attach", &"tell", &"tell", &"blast", &"crown"], "played %s" % str(played))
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
	# only one Herald may live: clear any left behind by another test, or ours is rejected as a duplicate
	for stale: Node in _tree().get_nodes_in_group(&"herald"):
		stale.get_parent().remove_child(stale)
		stale.free()
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", false)
	world.add_child(herald)
	return herald


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(world: Node) -> void:
	for p: Node in _tree().get_nodes_in_group(&"attack_token_pool"):
		p.call(&"clear_all")
	world.get_parent().remove_child(world)
	world.free()
