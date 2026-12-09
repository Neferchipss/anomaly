extends RefCounted
## Headless tests for the Jackal Pouncer's voice (#383).

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const AudioScene := preload("res://audio/jackal_pouncer_audio.tscn")
const AudioScript := preload("res://audio/jackal_pouncer_audio.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")
const EnemySynth := preload("res://enemies/base/enemy_audio_synth.gd")

var _failed: Array[String] = []
## [cue, pouncer, player, physics frame]
var _played: Array[Array] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_whistle_starts_on_the_tell_frame_and_matches_its_length() -> void:
	var world := _make_world()
	var audio: AudioScript = _make_audio(world)
	var pouncer: PouncerScript = _spawn(world, Vector3(0.0, 0.0, 10.0))
	var tells: Array[int] = []
	pouncer.tell_started.connect(func(_d: float) -> void: tells.append(Engine.get_physics_frames()))
	await _tree().physics_frame
	_check(pouncer.start_crouch(), "crouch did not start")
	var whistles: Array[Array] = _of(&"whistle")
	_check(tells.size() == 1 and whistles.size() == 1, "expected 1 tell and 1 whistle, got %d / %d" % [tells.size(), whistles.size()])
	if whistles.size() == 1 and tells.size() == 1:
		_check(whistles[0][3] == tells[0], "whistle on frame %d, tell on %d" % [whistles[0][3], tells[0]])
		var player: AudioStreamPlayer3D = whistles[0][2]
		_check(String(player.bus).to_lower() == "sfx", "whistle not on the SFX bus")
		var wav := player.stream as AudioStreamWAV
		_check(absf(wav.get_length() - Tune.data.pouncer_tell_s) <= 0.05,
			"whistle %.3f s, tell %.3f s" % [wav.get_length(), Tune.data.pouncer_tell_s])
		var info: Dictionary = CombatSynth.analyze_stream(wav)
		var bins: PackedFloat32Array = info["envelope_bins"]
		_check(info["peak"] > 0.5 and info["peak"] < 0.95, "whistle peak %.2f" % info["peak"])
		_check(_mean(bins, 48, 64) > _mean(bins, 0, 16), "the whistle must swell toward the take-off")
		_check(_zcr_of_part(wav, 0.75, 1.0) > 2.5 * _zcr_of_part(wav, 0.0, 0.25), "the whistle must rise about two octaves")
	# the placeholder whistle and the stock presence loop are ours to silence
	await _tree().physics_frame
	await _tree().physics_frame
	var stock := pouncer.get_node("Whistle") as AudioStreamPlayer3D
	_check(stock.volume_db <= -60.0, "the placeholder whistle must be muted")
	_check(not pouncer.is_presence_audio_playing(), "the generic presence loop must be stopped")
	pouncer.apply_stagger(1.0)
	audio.step(1.0 / 60.0)
	_check(audio.active_count(&"whistle") == 0, "a cancelled crouch must cut the whistle")
	_cleanup(world)


func test_each_signal_plays_its_sound() -> void:
	var world := _make_world()
	var audio: AudioScript = _make_audio(world)
	var pouncer: PouncerScript = _spawn(world, Vector3(0.0, 0.0, 10.0))
	_check(audio.tracked_count() == 1, "a Pouncer spawned after the controller must be picked up")
	pouncer.tell_started.emit(Tune.data.pouncer_tell_s)
	pouncer.leap_started.emit(Vector3.ZERO)
	pouncer.landed.emit()
	pouncer.parried.emit(null, 1.5)
	pouncer.bottle_burst.emit(&"bottle_l")
	_check(_cues() == [&"whistle", &"whoosh", &"landing", &"parried", &"burst"], "got %s" % [_cues()])
	for entry: Array in _played:
		var player: AudioStreamPlayer3D = entry[2]
		_check(String(player.bus).to_lower() == "sfx", "%s not on the SFX bus" % entry[0])
		_check(player.playing or DisplayServer.get_name() == "headless", "%s is not playing" % entry[0])
	_check(audio.active_count(&"whoosh") == 0, "landing must end the whoosh")
	_played.clear()
	pouncer.apply_damage(9999.0, null, false)
	_check(_cues() == [&"death"], "a killing hit plays the death cry once, got %s" % [_cues()])
	pouncer.free()
	_check(audio.tracked_count() == 0, "freed Pouncer still tracked")
	_check(audio.active_count(&"death") == 1, "the death cry must outlive the body")
	_cleanup(world)


func test_bottle_burst_is_louder_and_sharper_than_a_normal_hit() -> void:
	var burst: AudioStreamWAV = CombatSynth.build_pouncer_bottle_burst()
	var body: AudioStreamWAV = CombatSynth.build_body_hit()
	var weak: AudioStreamWAV = CombatSynth.build_weakpoint_hit(false)
	var b: Dictionary = CombatSynth.analyze_stream(burst)
	var h: Dictionary = CombatSynth.analyze_stream(body)
	var w: Dictionary = CombatSynth.analyze_stream(weak)
	_check(b["peak"] < 0.96, "burst clips: %.3f" % b["peak"])
	_check(b["peak"] > h["peak"] and b["rms"] > h["rms"] and b["rms"] > w["rms"],
		"burst peak/rms %.3f/%.3f vs body %.3f/%.3f, weakpoint rms %.3f" % [b["peak"], b["rms"], h["peak"], h["rms"], w["rms"]])
	_check(b["zero_crossing_hz"] > h["zero_crossing_hz"] * 3.0, "burst must be far brighter than a body hit")
	var tune := Tune.data
	for cue_db: float in [tune.jackal_pouncer_audio_whistle_db, tune.jackal_pouncer_audio_whoosh_db,
			tune.jackal_pouncer_audio_landing_db, tune.jackal_pouncer_audio_parried_db, tune.jackal_pouncer_audio_death_db]:
		_check(tune.jackal_pouncer_audio_burst_db >= cue_db + 3.0 - tune.jackal_pouncer_audio_volume_jitter_db * 2.0,
			"the burst must be the loudest Pouncer cue")


func test_idle_hiss_is_a_seamless_loop_unlike_the_claws() -> void:
	var hiss: AudioStreamWAV = CombatSynth.build_pouncer_hiss_loop()
	var claw: AudioStreamWAV = EnemySynth.get_cue_stream(&"jackal_claw")
	_check(hiss.loop_mode == AudioStreamWAV.LOOP_FORWARD and hiss.loop_end == hiss.data.size() / 2, "hiss must loop its whole length")
	_check(not hiss.stereo, "hiss must be mono for 3D")
	var h: Dictionary = CombatSynth.analyze_stream(hiss)
	var c: Dictionary = CombatSynth.analyze_stream(claw)
	_check(h["rms"] > 0.02 and h["peak"] < 0.95, "hiss rms %.3f peak %.2f" % [h["rms"], h["peak"]])
	_check(h["zero_crossing_hz"] > 2.0 * c["zero_crossing_hz"], "hiss ZCR %.0f must be well above the Claw's %.0f" % [h["zero_crossing_hz"], c["zero_crossing_hz"]])


func test_only_two_idle_loops_at_once_nearest_win() -> void:
	var world := _make_world()
	var audio: AudioScript = _make_audio(world)
	var near: PouncerScript = _spawn(world, Vector3(0.0, 0.0, 6.0))
	var mid: PouncerScript = _spawn(world, Vector3(4.0, 0.0, 10.0))
	var far: PouncerScript = _spawn(world, Vector3(-8.0, 0.0, 14.0))
	var farthest: PouncerScript = _spawn(world, Vector3(10.0, 0.0, 18.0))
	_check(Tune.data.jackal_pouncer_audio_max_idle_loops == 2, "cap should be 2")
	var most: int = 0
	for _i: int in 60:
		audio.step(1.0 / 60.0)
		most = maxi(most, audio.active_loop_count())
	_check(most == 2, "4 Pouncers should fill but never pass 2 loops, saw %d" % most)
	_check(_loop_near(audio, near) and _loop_near(audio, mid), "the two nearest must win")
	_check(not _loop_near(audio, far) and not _loop_near(audio, farthest), "far Pouncers must stay quiet")
	# a leaping Pouncer isn't circling: it hands its hiss on
	near.start_crouch()
	for _i: int in 30:
		audio.step(1.0 / 60.0)
	_check(_loop_near(audio, far) and not _loop_near(audio, near), "a crouching Pouncer must hand its hiss to the next nearest")
	_check(audio.active_loop_count() == 2, "still exactly 2 loops")
	mid.free()
	for _i: int in 30:
		audio.step(1.0 / 60.0)
	_check(_loop_near(audio, farthest), "a dead Pouncer's hiss goes to the next one")
	_check(audio.active_loop_count() == 2, "still exactly 2 loops after a death")
	_cleanup(world)


func _loop_near(audio: AudioScript, pouncer: Node3D) -> bool:
	for child: Node in audio.get_children():
		var player := child as AudioStreamPlayer3D
		if player != null and child.name.begins_with("hiss") and player.playing \
				and player.volume_db > Tune.data.jackal_pouncer_audio_idle_db - 3.0 \
				and player.global_position.distance_to(pouncer.global_position + Vector3.UP * 1.2) < 0.1:
			return true
	return false


func _zcr_of_part(wav: AudioStreamWAV, from_frac: float, to_frac: float) -> float:
	var n: int = wav.data.size() / 2
	var i0: int = int(from_frac * n)
	var i1: int = int(to_frac * n)
	var crossings: int = 0
	var prev: int = 0
	for i: int in range(i0, i1):
		var v: int = wav.data.decode_s16(i * 2)
		if prev != 0 and v != 0 and (v > 0) != (prev > 0):
			crossings += 1
		if v != 0:
			prev = v
	return float(crossings) / 2.0 / (float(i1 - i0) / float(wav.mix_rate))


func _make_world() -> Node3D:
	_played.clear()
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


func _make_audio(world: Node3D) -> AudioScript:
	var audio: AudioScript = AudioScene.instantiate()
	audio.sound_played.connect(func(cue: StringName, pouncer: Node, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, pouncer, player, Engine.get_physics_frames()]))
	world.add_child(audio)
	return audio


func _spawn(world: Node3D, at: Vector3) -> PouncerScript:
	var pouncer: PouncerScript = PouncerScene.instantiate()
	pouncer.ai_enabled = false
	pouncer.position = at
	world.add_child(pouncer)
	var pool: Node = pouncer.get_attack_token_pool()
	if pool != null:
		pool.set(&"allow_when_no_camera", true)
	return pouncer


func _of(cue: StringName) -> Array[Array]:
	return _played.filter(func(e: Array) -> bool: return e[0] == cue)


func _cues() -> Array:
	return _played.map(func(e: Array) -> StringName: return e[0])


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
