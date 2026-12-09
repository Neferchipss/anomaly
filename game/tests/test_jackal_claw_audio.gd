extends RefCounted
## Headless tests for the Jackal Claw's voice and foley (#366).

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const AudioScene := preload("res://audio/jackal_claw_audio.tscn")
const AudioScript := preload("res://audio/jackal_claw_audio.gd")
const SynthScript := preload("res://audio/sfx/jackal_claw/jackal_claw_sfx_synth.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")

var _failed: Array[String] = []
## [cue, claw, player, physics frame]
var _played: Array[Array] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_baked_wavs_are_present_unclipped_and_wind_up_rises() -> void:
	for cue: StringName in SynthScript.TAKES:
		for take: int in SynthScript.TAKES[cue]:
			var path := "res://audio/sfx/jackal_claw/%s_%d.wav" % [cue, take + 1]
			var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
			if wav == null:
				_failed.append("missing %s" % path)
				continue
			var info: Dictionary = CombatSynth.analyze_stream(wav)
			_check(not wav.stereo, "%s must be mono for 3D" % path)
			_check(info["peak"] > 0.5 and info["peak"] <= 0.95, "%s peak %.2f" % [path, info["peak"]])
			if cue == &"windup":
				var bins: PackedFloat32Array = info["envelope_bins"]
				_check(info["duration_s"] <= 0.55, "%s longer than the tell" % path)
				_check(bins[0] + bins[1] + bins[2] > 0.3, "%s must be audible from its first moments" % path)
				_check(_mean(bins, 40, 56) > _mean(bins, 4, 20), "%s must swell, unlike the decaying chime" % path)


func test_wind_up_starts_on_the_tell_tick_for_both_swipes() -> void:
	var world := _make_world()
	var claw: JackalClaw = _spawn(world, Vector3.ZERO)
	var audio: AudioScript = _make_audio(world)
	var tells: Array[int] = []
	claw.swipe_tell_started.connect(func(_i: int, _d: float) -> void: tells.append(Engine.get_physics_frames()))
	claw.ai_enabled = true
	_check(claw.start_combo_now(), "combo did not start")
	for _i: int in 120:
		if tells.size() >= 2:
			break
		await _tree().physics_frame
	var windups: Array[Array] = _of(&"windup")
	_check(tells.size() == 2 and windups.size() == 2, "expected 2 tells and 2 wind-ups, got %d / %d" % [tells.size(), windups.size()])
	for i: int in mini(tells.size(), windups.size()):
		_check(windups[i][3] == tells[i], "wind-up %d on frame %d, tell on %d" % [i, windups[i][3], tells[i]])
		var player: AudioStreamPlayer3D = windups[i][2]
		_check(String(player.bus).to_lower() == "sfx", "wind-up not on SFX bus")
		_check(player.stream in audio.get_streams(&"windup"), "wrong stream for wind-up")
	_cleanup(world)


func test_swipe_hit_miss_and_parry_play_their_sounds() -> void:
	var world := _make_world()
	var audio: AudioScript = _make_audio(world)
	var claw: JackalClaw = _spawn(world, Vector3.ZERO)
	_check(audio.tracked_count() == 1, "a Claw spawned after the controller must be picked up")
	claw.swipe_struck.emit(1, false)
	claw.swipe_struck.emit(2, true)
	claw.parried.emit(null, 1.5)
	_check(_cues() == [&"swipe", &"hit", &"parried"], "got %s" % [_cues()])
	_check(audio.active_count(&"hit") == 0, "parry must cut the swipe sounds")

	# the bridge parry lands inside the strike: the Claw is staggered when `swipe_struck` arrives
	_played.clear()
	claw.ai_enabled = true
	claw.start_combo_now()
	claw.try_parry(null)
	claw.swipe_struck.emit(1, true)
	_check(_cues() == [&"windup", &"parried"], "parried swipe must not play a hit, got %s" % [_cues()])
	_check(audio.active_count(&"windup") == 0, "parry must cut the wind-up")
	_cleanup(world)


func test_pain_weakpoint_and_death() -> void:
	var world := _make_world()
	var audio: AudioScript = _make_audio(world)
	var claw: JackalClaw = _spawn(world, Vector3.ZERO)
	claw.apply_damage(1.0, null, false)
	claw.apply_damage(1.0, null, false) # inside the gap
	claw.apply_damage(1.0, null, true) # weakpoint cuts in
	claw.apply_damage(1.0, null, true)
	_check(_cues() == [&"pain", &"pain_weak"], "got %s" % [_cues()])
	_check(audio.active_count(&"pain") == 0, "weakpoint yelp replaces the body yelp")
	_check(Tune.data.jackal_claw_audio_pain_weak_db > Tune.data.jackal_claw_audio_pain_db + 3.0,
		"weakpoint pain must be louder even with volume jitter")
	_played.clear()
	claw.apply_damage(9999.0, null, false)
	_check(_cues() == [&"death"], "a killing hit plays the death cry only, got %s" % [_cues()])
	claw.free()
	_check(audio.tracked_count() == 0, "freed Claw still tracked")
	_check(audio.active_count(&"death") == 1, "the death cry must outlive the body")
	_cleanup(world)


func test_snarls_are_capped_varied_and_repeat() -> void:
	var world := _make_world()
	var audio: AudioScript = _make_audio(world)
	for i: int in 6:
		_spawn(world, Vector3(float(i) * 1.5, 0.0, 3.0))
	var most: int = 0
	for _i: int in 600: # 10 s of game time
		audio.step(1.0 / 60.0)
		most = maxi(most, audio.active_count(&"snarl"))
	_check(Tune.data.jackal_claw_audio_max_snarls == 3, "cap should be 3")
	_check(most == 3, "6 Jackals should fill but never pass 3 snarls, saw %d" % most)
	var snarls: Array[Array] = _of(&"snarl")
	_check(snarls.size() > 6, "snarls must repeat, got %d" % snarls.size())
	var speakers: Dictionary = {}
	for entry: Array in snarls:
		speakers[entry[1]] = true
	_check(speakers.size() >= 4, "the cap must not hand every snarl to the same Jackals")
	var pitches: Dictionary = {}
	for voice: Node in audio.get_children():
		if voice.name.begins_with("snarl"):
			pitches[(voice as AudioStreamPlayer3D).pitch_scale] = true
	_check(pitches.size() == 3, "snarls should differ in pitch")
	_cleanup(world)


func _make_world() -> Node3D:
	_played.clear()
	var world := Node3D.new()
	_tree().root.add_child(world)
	return world


func _make_audio(world: Node3D) -> AudioScript:
	var audio: AudioScript = AudioScene.instantiate()
	audio.sound_played.connect(func(cue: StringName, claw: Node, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, claw, player, Engine.get_physics_frames()]))
	world.add_child(audio)
	return audio


func _spawn(world: Node3D, at: Vector3) -> JackalClaw:
	var claw: JackalClaw = ClawScene.instantiate()
	claw.ai_enabled = false
	claw.apply_gravity = false
	claw.auto_cleanup_on_death = false
	claw.position = at
	world.add_child(claw)
	var pool: Node = claw.get_attack_token_pool()
	if pool != null:
		pool.set(&"allow_when_no_camera", true)
	return claw


func _of(cue: StringName) -> Array[Array]:
	return _played.filter(func(e: Array) -> bool: return e[0] == cue)


## Cues played, snarls aside (they run on their own timer).
func _cues() -> Array:
	return _played.map(func(e: Array) -> StringName: return e[0]).filter(func(c: StringName) -> bool: return c != &"snarl")


func _mean(values: PackedFloat32Array, from: int, to: int) -> float:
	var sum: float = 0.0
	for i: int in range(from, to):
		sum += values[i]
	return sum / float(to - from)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(world: Node) -> void:
	for p: Node in _tree().get_nodes_in_group(&"attack_token_pool"):
		p.call(&"clear_all")
	world.get_parent().remove_child(world)
	world.free()
