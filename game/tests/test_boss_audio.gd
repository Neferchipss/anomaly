extends RefCounted
## Headless tests for the boss sound set (#559): each part signal and `boss_*` event plays the right
## cue key, and the parry-chime family appears only on the parryable tells (jab, plasma, lash).
## The boss scenes (#553 and friends) are not required: stub parts carry the contract's signals.

const AudioScript := preload("res://audio/boss_audio.gd")
const SynthScript := preload("res://audio/sfx/boss/boss_sfx_synth.gd")
const CombatSynth := preload("res://audio/combat_sfx_synth.gd")

const REQUIRED_CUES: Array[StringName] = [
	&"slam_windup", &"slam_impact", &"sweep_horn", &"jab_chime", &"arm_tear", &"petals_drop",
	&"geyser_crack", &"plasma_chime", &"flame_roar", &"cable_groan", &"lash_chime", &"lash_crack",
	&"cable_cut", &"iris_open", &"core_crash", &"phase_horn", &"end_silence",
]

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


# ---------------------------------------------------------------- the sounds

func test_every_required_cue_exists_and_is_a_clean_mono_one_shot() -> void:
	for cue: StringName in REQUIRED_CUES:
		_check(cue in SynthScript.CUES, "%s missing from CUES" % cue)
		var wav: AudioStreamWAV = SynthScript.get_stream(cue)
		_check(wav != null, "no stream for %s" % cue)
		if wav == null:
			continue
		var info: Dictionary = CombatSynth.analyze_stream(wav)
		print("[BOSS-AUDIO] %-13s %.2f s, peak %.2f, rms %.3f, chime %.2f" % [
			cue, info["duration_s"], info["peak"], info["rms"], SynthScript.chime_ratio(wav)])
		_check(not wav.stereo, "%s must be mono for 3D" % cue)
		_check(wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s must not loop" % cue)
		_check(info["peak"] <= 0.96, "%s clips (%.2f)" % [cue, info["peak"]])
		_check(info["rms"] > 0.02, "%s is nearly silent" % cue)
	_check(SynthScript.CUES.size() == REQUIRED_CUES.size(), "CUES has %d, expected %d" % [
		SynthScript.CUES.size(), REQUIRED_CUES.size()])


func test_chime_family_is_unmistakable_and_exclusive() -> void:
	for cue: StringName in SynthScript.CUES:
		var ratio: float = SynthScript.chime_ratio(SynthScript.get_stream(cue))
		if cue in SynthScript.CHIME_FAMILY:
			_check(ratio > 0.8, "%s is not built from the chime triad (%.2f)" % [cue, ratio])
		else:
			_check(ratio < 0.05, "%s leaks the chime triad (%.2f)" % [cue, ratio])
	# the family is the player's own parry chime's pitches, bright and high
	var player_chime: float = SynthScript.chime_ratio(CombatSynth.build_parry_chime())
	_check(player_chime > 0.5, "player parry chime no longer on the triad (%.2f): family would drift" % player_chime)
	# the three chimes differ from each other (a jab, a climb, a triplet), so they can be told apart
	var lengths: Array[float] = []
	for cue: StringName in SynthScript.CHIME_FAMILY:
		lengths.append(SynthScript.get_stream(cue).get_length())
	_check(absf(lengths[0] - lengths[1]) > 0.2 and absf(lengths[1] - lengths[2]) > 0.2,
		"chimes should have different lengths: %s" % str(lengths))
	_check(str(AudioScript.CHIME_CUES) == str(SynthScript.CHIME_FAMILY), "chime lists disagree")


func test_only_parryable_attack_kinds_map_to_a_chime() -> void:
	var parryable: Array[StringName] = [&"jab", &"plasma"] # the lash is a cable signal, tested below
	for kind: StringName in AudioScript.TELL_CUES:
		var cue: StringName = AudioScript.TELL_CUES[kind]
		_check((cue in AudioScript.CHIME_CUES) == (kind in parryable),
			"attack %s -> %s breaks the chime rule" % [kind, cue])
	for kind: StringName in [&"slam", &"sweep", &"breath"]:
		_check(not (AudioScript.TELL_CUES[kind] in AudioScript.CHIME_CUES), "%s must not chime" % kind)


# ---------------------------------------------------------------- signals -> keys

func test_arm_signals_play_slam_sweep_jab_and_tear() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var arm: Node3D = rig["arm"]
	arm.emit_signal(&"attack_started", &"slam")
	_check(audio.played == [&"slam_windup"], "slam wind-up: %s" % str(audio.played))
	_check(audio.pending_cues() == [&"slam_impact"], "slam impact should be queued: %s" % str(audio.pending_cues()))
	audio.step(0.5)
	_check(audio.played == [&"slam_windup"], "impact came too early")
	audio.step(1.0)
	_check(audio.played == [&"slam_windup", &"slam_impact"], "impact after the tell: %s" % str(audio.played))
	arm.emit_signal(&"attack_started", &"sweep")
	arm.emit_signal(&"attack_started", &"jab")
	arm.emit_signal(&"destroyed")
	_check(audio.played.slice(2) == [&"sweep_horn", &"jab_chime", &"arm_tear"], "got %s" % str(audio.played))
	arm.emit_signal(&"attack_started", &"not_a_kind")
	_check(audio.played.size() == 5, "an unknown attack kind must be silent")
	_cleanup(rig)


func test_core_signals_play_plasma_breath_petals_and_iris() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var core: Node3D = rig["core"]
	core.emit_signal(&"petals_dropped")
	core.emit_signal(&"attack_started", &"plasma")
	core.emit_signal(&"attack_started", &"breath")
	core.emit_signal(&"iris_opened")
	_check(audio.played == [&"petals_drop", &"plasma_chime", &"flame_roar", &"iris_open"],
		"got %s" % str(audio.played))
	core.emit_signal(&"valve_destroyed", 1)
	core.emit_signal(&"iris_killed")
	_check(audio.played.size() == 4, "valve and iris death are the music's job, not a boss cue")
	_cleanup(rig)


func test_cable_signals_play_groan_lash_and_cut() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var cable: Node3D = rig["cable"]
	cable.emit_signal(&"taut_changed", true)
	cable.emit_signal(&"taut_changed", false)
	_check(audio.played == [&"cable_groan"], "groan only when going taut: %s" % str(audio.played))
	cable.emit_signal(&"lashed")
	_check(audio.played == [&"cable_groan", &"lash_chime"], "lash tell is the chime: %s" % str(audio.played))
	audio.step(1.0)
	_check(audio.played == [&"cable_groan", &"lash_chime", &"lash_crack"], "crack after the tell: %s" % str(audio.played))
	cable.emit_signal(&"cut")
	_check(audio.played.back() == &"cable_cut", "cut: %s" % str(audio.played))
	_cleanup(rig)


func test_geyser_plays_at_its_floor_point() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var positions: Array[Vector3] = []
	audio.sound_played.connect(func(_c: StringName, at: Vector3) -> void: positions.append(at))
	(rig["controller"] as Node3D).emit_signal(&"geyser_started", Vector3(9.0, 0.0, -4.0))
	_check(audio.played == [&"geyser_crack"], "got %s" % str(audio.played))
	_check(positions.size() == 1 and positions[0].distance_to(Vector3(9.0, 0.0, -4.0)) < 0.01, "wrong position %s" % str(positions))
	_cleanup(rig)


func test_no_chime_on_any_non_parryable_tell() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	(rig["arm"] as Node3D).emit_signal(&"attack_started", &"slam")
	(rig["arm"] as Node3D).emit_signal(&"attack_started", &"sweep")
	(rig["core"] as Node3D).emit_signal(&"attack_started", &"breath")
	(rig["cable"] as Node3D).emit_signal(&"taut_changed", true)
	(rig["controller"] as Node3D).emit_signal(&"geyser_started", Vector3.ZERO)
	audio.step(2.0)
	for cue: StringName in audio.played:
		_check(not (cue in AudioScript.CHIME_CUES), "%s chimed on a non-parryable tell" % cue)
	_check(audio.played.size() >= 6, "expected the tells to play, got %s" % str(audio.played))
	_cleanup(rig)


# ---------------------------------------------------------------- events -> keys

func test_boss_events_play_horn_crash_and_end_silence() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var bus: Node = rig["events"]
	bus.emit_signal(&"boss_started", [4, 3, 4] as Array[int])
	_check(audio.played.is_empty(), "boss_started alone is silent")
	bus.emit_signal(&"boss_phase_changed", 1)
	bus.emit_signal(&"boss_phase_changed", 2)
	bus.emit_signal(&"boss_phase_changed", 3)
	_check(audio.played == [&"phase_horn", &"phase_horn", &"phase_horn"], "got %s" % str(audio.played))
	bus.emit_signal(&"boss_weakpoint_destroyed", &"anchor_1", 2)
	bus.emit_signal(&"boss_weakpoint_destroyed", &"valve_0", 0)
	audio.step(2.0)
	_check(audio.played.size() == 3, "only the last anchor crashes the core: %s" % str(audio.played))
	bus.emit_signal(&"boss_weakpoint_destroyed", &"anchor_3", 0)
	_check(audio.pending_cues() == [&"core_crash"], "crash not queued")
	audio.step(1.0)
	_check(audio.played.back() == &"core_crash", "got %s" % str(audio.played))
	bus.emit_signal(&"boss_phase_changed", 4)
	_check(audio.played.size() == 4, "phase 4 (defeated) has no horn")
	(rig["arm"] as Node3D).emit_signal(&"attack_started", &"slam") # a late tell, then the end
	bus.emit_signal(&"boss_defeated")
	_check(audio.played.back() == &"end_silence", "got %s" % str(audio.played))
	_check(audio.is_silenced(), "the hall must stay silent after the end")
	_check(audio.pending_cues().is_empty(), "queued cues must be dropped at the end")
	var count: int = audio.played.size()
	(rig["arm"] as Node3D).emit_signal(&"attack_started", &"jab")
	audio.step(5.0)
	_check(audio.played.size() == count, "something played after the end silence")
	_cleanup(rig)


func test_sounds_use_the_sfx_bus_and_stay_within_the_voice_cap() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var player: AudioStreamPlayer3D = audio.play_cue(&"core_crash", rig["core"] as Node3D)
	_check(player != null, "no player")
	if player != null:
		_check(String(player.bus).to_lower() == "sfx", "bus is %s" % player.bus)
		_check(player.stream == AudioScript.STREAMS[&"core_crash"], "wrong stream")
		_check(player.max_db <= 6.0, "max_db %.1f would exceed the cue level" % player.max_db)
		_check(player.global_position.distance_to((rig["core"] as Node3D).global_position) < 0.01, "not placed at the part")
	for i: int in 40:
		audio.play_cue(&"slam_impact", rig["arm"] as Node3D)
	_check(audio.voice_count() <= AudioScript.MAX_VOICES, "%d voices" % audio.voice_count())
	audio.step(5.0)
	_check(audio.voice_count() == 0, "voices not released after their length")
	_check(audio.play_cue(&"no_such_cue") == null, "unknown cue should not play")
	for cue: StringName in AudioScript.CUE_DB:
		_check(cue in SynthScript.CUES, "CUE_DB has a stray %s" % cue)
	for cue: StringName in SynthScript.CUES:
		_check(AudioScript.CUE_DB.has(cue), "no level for %s" % cue)
	_cleanup(rig)


# ---------------------------------------------------------------- scaffolding

## Controller > (Arm, Core, Cable stubs, BossAudio) plus a stand-in `Events`, all carrying the
## contract's signal names.
func _rig() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	root.name = "BossController"
	root.add_user_signal("geyser_started", [{"name": "at", "type": TYPE_VECTOR3}])
	var arm := _stub("Arm0", [["attack_started", TYPE_STRING_NAME], ["destroyed"]])
	arm.position = Vector3(12.0, 4.0, 0.0)
	var core := _stub("Core", [["attack_started", TYPE_STRING_NAME], ["valve_destroyed", TYPE_INT],
		["iris_killed"], ["petals_dropped"], ["iris_opened"]])
	core.position = Vector3(0.0, 12.0, 0.0)
	var cable := _stub("Cable0", [["cut"], ["lashed"], ["taut_changed", TYPE_BOOL]])
	cable.position = Vector3(-8.0, 18.0, 0.0)
	var bus := Node.new()
	bus.name = "StubEvents"
	bus.add_user_signal("boss_started", [{"name": "w", "type": TYPE_ARRAY}])
	bus.add_user_signal("boss_phase_changed", [{"name": "phase", "type": TYPE_INT}])
	bus.add_user_signal("boss_weakpoint_destroyed", [{"name": "id", "type": TYPE_STRING_NAME}, {"name": "left", "type": TYPE_INT}])
	bus.add_user_signal("boss_defeated")
	var audio: AudioScript = AudioScript.new()
	audio.name = "BossAudio"
	audio.bind_events(bus)
	root.add_child(arm)
	root.add_child(core)
	root.add_child(cable)
	root.add_child(audio)
	tree.root.add_child(bus)
	tree.root.add_child(root)
	await tree.process_frame # the first test runs before the tree's first frame
	return {"controller": root, "audio": audio, "arm": arm, "core": core, "cable": cable, "events": bus}


func _stub(node_name: String, signals: Array) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	for entry: Array in signals:
		var args: Array = []
		if entry.size() > 1:
			args.append({"name": "a", "type": entry[1]})
		n.add_user_signal(entry[0], args)
	return n


func _cleanup(rig: Dictionary) -> void:
	for key: String in ["controller", "events"]:
		var n: Node = rig[key]
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
