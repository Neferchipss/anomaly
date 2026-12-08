extends RefCounted
## Headless verification for #229 (Combat audio feedback: parry clang, parryable chime,
## distinct weakpoint hit sound with rapid-pellet coalescing, named bus routing, and test scene).

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/combat_sfx_synth.gd")
const CombatAudioScene := preload("res://audio/combat_audio.tscn")
const CombatAudioScript := preload("res://audio/combat_audio.gd")
const CombatAudioTestScene := preload("res://audio/dev/combat_audio_test.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")
const ParryDummyScene := preload("res://combat/dev/parry_dummy.tscn")
const ParryBoltScene := preload("res://combat/dev/parry_bolt.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)


func test_named_buses_exist_and_players_route_to_sfx() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	for bus_name: StringName in [AudioBusesScript.BUS_MUSIC, AudioBusesScript.BUS_SFX, AudioBusesScript.BUS_UI]:
		var resolved: StringName = AudioBusesScript.resolve_bus_name(bus_name)
		_check(AudioServer.get_bus_index(resolved) != -1, "Missing audio bus %s" % String(bus_name))

	var players: Array[AudioStreamPlayer] = audio.get_all_players()
	_check(players.size() >= 6, "Expected pre-allocated voice pool, got %d" % players.size())
	for player: AudioStreamPlayer in players:
		_check(
			String(player.bus).to_lower() == "sfx",
			"Expected voice %s on sfx bus, got %s" % [player.name, String(player.bus)],
		)

	_cleanup_node(audio)


func test_synthesised_streams_are_valid_unclipped_and_distinct() -> void:
	var clang: AudioStreamWAV = SynthScript.build_parry_clang()
	var chime: AudioStreamWAV = SynthScript.build_parry_chime()
	var weakpoint: AudioStreamWAV = SynthScript.build_weakpoint_hit(false)
	var rage_wp: AudioStreamWAV = SynthScript.build_weakpoint_hit(true)
	var body: AudioStreamWAV = SynthScript.build_body_hit()

	var clang_info: Dictionary = SynthScript.analyze_stream(clang)
	var chime_info: Dictionary = SynthScript.analyze_stream(chime)
	var wp_info: Dictionary = SynthScript.analyze_stream(weakpoint)
	var rage_info: Dictionary = SynthScript.analyze_stream(rage_wp)
	var body_info: Dictionary = SynthScript.analyze_stream(body)

	for pair: Array in [
		["clang", clang_info],
		["chime", chime_info],
		["weakpoint", wp_info],
		["rage_weakpoint", rage_info],
		["body", body_info],
	]:
		var label: String = pair[0]
		var info: Dictionary = pair[1]
		_check(int(info["sample_count"]) > 1000, "%s PCM buffer unexpectedly short" % label)
		_check(float(info["peak"]) >= 0.45 and float(info["peak"]) <= 0.96, "%s peak out of safe range: %.3f" % [label, float(info["peak"])])
		_check(float(info["rms"]) > 0.04, "%s RMS energy too quiet: %.4f" % [label, float(info["rms"])])

	# Weakpoint hit must be unmistakably brighter and longer than a dull body hit.
	var wp_zcr: float = float(wp_info["zero_crossing_hz"])
	var body_zcr: float = float(body_info["zero_crossing_hz"])
	_check(
		wp_zcr > body_zcr * 2.5,
		"Expected weakpoint ZCR (%.0f Hz) >> body ZCR (%.0f Hz)" % [wp_zcr, body_zcr],
	)
	_check(
		float(wp_info["duration_s"]) > float(body_info["duration_s"]) * 1.5,
		"Expected weakpoint ring longer than dry body thud",
	)
	# Chime must be bright/high-frequency and clang must sustain longer than weakpoint hit.
	_check(float(chime_info["zero_crossing_hz"]) > 1400.0, "Chime ZCR too low: %.0f Hz" % float(chime_info["zero_crossing_hz"]))
	_check(float(clang_info["duration_s"]) > float(wp_info["duration_s"]) * 2.0, "Parry clang should sustain longer than weakpoint hit")
	_check(clang.data != chime.data and weakpoint.data != body.data and weakpoint.data != clang.data, "Streams must be distinct PCM buffers")


func test_parry_succeeded_triggers_clang() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	var played_cues: Array[StringName] = []
	var played_streams: Array[AudioStreamWAV] = []
	audio.sound_played.connect(func(cue: StringName, stream: AudioStreamWAV, _p: AudioStreamPlayer) -> void:
		played_cues.append(cue)
		played_streams.append(stream)
	)

	var attacker := Node3D.new()
	tree.root.add_child(attacker)
	Events.parry_succeeded.emit(attacker)

	_check(audio.parry_clang_count == 1, "Expected parry_clang_count == 1, got %d" % audio.parry_clang_count)
	_check(played_cues.size() == 1 and played_cues[0] == CombatAudioScript.CUE_PARRY_CLANG, "parry_succeeded did not play parry clang")
	_check(played_streams[0] == audio.get_stream(CombatAudioScript.CUE_PARRY_CLANG), "Clang stream mismatch")

	# Chain parry (e.g. Jackal Claw 2-swipe) must play a second clang cleanly.
	Events.parry_succeeded.emit(attacker)
	_check(audio.parry_clang_count == 2, "Expected chain parry to trigger 2nd clang, got %d" % audio.parry_clang_count)

	_cleanup_node(attacker)
	_cleanup_node(audio)


func test_parryable_attack_chimes_once_per_arm_cycle_melee_and_projectile() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)

	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	world.add_child(audio)

	var played_cues: Array[StringName] = []
	audio.sound_played.connect(func(cue: StringName, _s: AudioStreamWAV, _p: AudioStreamPlayer) -> void:
		played_cues.append(cue)
	)

	# 1) Direct ParryableAttack arm -> chimes ONCE even across repeated arm() and multiple frames.
	var attack: AttackScript = AttackScript.new()
	world.add_child(attack)
	await tree.physics_frame
	_check(audio.parry_chime_count == 0, "Unarmed ParryableAttack should not chime")

	attack.arm()
	await tree.physics_frame
	await tree.process_frame
	_check(audio.parry_chime_count == 1, "Armed ParryableAttack should chime once, got %d" % audio.parry_chime_count)
	_check(played_cues.size() == 1 and played_cues[0] == CombatAudioScript.CUE_PARRY_CHIME, "Expected parry_chime cue")

	# Calling arm() again while already live and ticking more frames must NOT double-chime.
	attack.arm()
	for _i: int in 4:
		await tree.physics_frame
		await tree.process_frame
	_check(audio.parry_chime_count == 1, "Staying armed must not re-chime, got %d" % audio.parry_chime_count)

	# Disarming and re-arming must chime once for the new attack.
	attack.disarm()
	await tree.physics_frame
	attack.arm()
	await tree.physics_frame
	_check(audio.parry_chime_count == 2, "Re-arming after disarm should chime again, got %d" % audio.parry_chime_count)
	attack.disarm()
	await tree.physics_frame

	# 2) Real ParryDummy melee start_attack() arms its Attack child -> chimes once.
	var dummy: Node3D = ParryDummyScene.instantiate() as Node3D
	dummy.set(&"auto_attack", false)
	dummy.set_physics_process(false)
	world.add_child(dummy)
	await tree.physics_frame
	var started: bool = bool(dummy.call(&"start_attack"))
	_check(started, "ParryDummy.start_attack() should succeed")
	await tree.physics_frame
	_check(audio.parry_chime_count == 3, "ParryDummy arming should chime once, got %d" % audio.parry_chime_count)
	dummy.get(&"attack").call(&"disarm")
	await tree.physics_frame

	# 3) Real ParryableProjectile.fire() arms its Attack child -> chimes once.
	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, 10.0)
	world.add_child(target)
	var bolt: Node3D = ParryBoltScene.instantiate() as Node3D
	world.add_child(bolt)
	bolt.set_physics_process(false)
	bolt.call(&"fire", dummy, Vector3(0.0, 1.2, 0.0), target, 9.0)
	await tree.physics_frame
	_check(audio.parry_chime_count == 4, "ParryableProjectile.fire() should chime once, got %d" % audio.parry_chime_count)

	_cleanup_node(world)


func test_weakpoint_hit_sound_distinct_from_body_and_ignores_zero_damage() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	var cues: Array[StringName] = []
	var streams: Array[AudioStreamWAV] = []
	audio.sound_played.connect(func(cue: StringName, stream: AudioStreamWAV, _p: AudioStreamPlayer) -> void:
		cues.append(cue)
		streams.append(stream)
	)

	var target := Node3D.new()
	tree.root.add_child(target)

	# Wall/floor zero-damage hits (even with is_weakpoint=true) must play nothing.
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 0.0, true, false)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 0.0, false, false)
	_check(cues.is_empty(), "Zero-damage hits must not trigger hit audio, got %d" % cues.size())

	# Weakpoint hit with damage > 0 plays distinct weakpoint stream.
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_check(audio.weakpoint_hit_count == 1, "Expected weakpoint_hit_count == 1")
	_check(cues.size() == 1 and cues[0] == CombatAudioScript.CUE_WEAKPOINT_HIT, "Expected weakpoint_hit cue")

	# Step past cooldown, then fire a body hit -> must play a DIFFERENT stream.
	audio.step(Tune.data.combat_audio_weakpoint_cooldown_s + 0.02)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 30.0, false, false)
	_check(audio.body_hit_count == 1, "Expected body_hit_count == 1")
	_check(cues.size() == 2 and cues[1] == CombatAudioScript.CUE_BODY_HIT, "Expected body_hit cue")
	_check(streams[0] != streams[1], "Weakpoint and body hit must use distinct audio streams")

	# Rage weakpoint hit uses the punchier Rage weakpoint cue.
	audio.step(Tune.data.combat_audio_weakpoint_cooldown_s + 0.02)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 500.0, true, true)
	_check(audio.rage_weakpoint_hit_count == 1, "Expected rage_weakpoint_hit_count == 1")
	_check(cues[2] == CombatAudioScript.CUE_RAGE_WEAKPOINT_HIT, "Expected rage_weakpoint_hit cue")

	_cleanup_node(target)
	_cleanup_node(audio)


func test_rapid_volley_pellets_coalesce_without_stacking() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)

	var target := Node3D.new()
	tree.root.add_child(target)

	# 1) 8 simultaneous Volley weakpoint pellets on the same frame -> 1 sound, 7 coalesced.
	for _i: int in 8:
		Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	_check(audio.weakpoint_hit_count == 1, "8 rapid weakpoint pellets should play once, got %d" % audio.weakpoint_hit_count)
	_check(audio.suppressed_weakpoint_count == 7, "Expected 7 coalesced weakpoint pellets, got %d" % audio.suppressed_weakpoint_count)

	# Subsequent body pellets in the same burst window are also suppressed.
	for _i: int in 4:
		Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	_check(audio.body_hit_count == 0, "Body pellets inside active weakpoint burst should be suppressed")
	_check(audio.suppressed_body_count == 4, "Expected 4 suppressed body pellets")

	# 2) After cooldown elapses (~100 ms Assault Rifle cadence), next weakpoint hit plays cleanly.
	audio.step(0.10)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 30.0, true, false)
	_check(audio.weakpoint_hit_count == 2, "Hit after cooldown should play cleanly, got %d" % audio.weakpoint_hit_count)

	# 3) Body pellet first, then weakpoint pellet on the same frame -> upgrades cleanly to weakpoint.
	audio.step(0.10)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	_check(audio.body_hit_count == 1, "Initial body pellet should count once before upgrade")
	_check(audio.weakpoint_hit_count == 3, "Weakpoint pellet in same frame should upgrade over body hit")

	_cleanup_node(target)
	_cleanup_node(audio)


func test_exit_tree_disconnects_signals_and_test_scene_runs_cleanly() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudioScript = CombatAudioScene.instantiate() as CombatAudioScript
	tree.root.add_child(audio)
	tree.root.remove_child(audio)
	Events.parry_succeeded.emit(null)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 50.0, true, false)
	_check(audio.parry_clang_count == 0 and audio.weakpoint_hit_count == 0, "Detached CombatAudio should not react to Events")
	audio.free()

	# Test scene instantiates and runs showcase cleanly with all three cue categories triggered.
	var scene: Node3D = CombatAudioTestScene.instantiate() as Node3D
	tree.root.add_child(scene)
	for _i: int in 4:
		await tree.process_frame
		await tree.physics_frame
	var scene_audio: CombatAudioScript = scene.get(&"combat_audio") as CombatAudioScript
	_check(scene_audio != null, "Test scene missing CombatAudio")
	if scene_audio != null:
		_check(scene_audio.parry_chime_count >= 1, "Test scene showcase did not trigger parry chime")
		_check(scene_audio.parry_clang_count >= 1, "Test scene showcase did not trigger parry clang")
		_check(scene_audio.weakpoint_hit_count >= 1, "Test scene showcase did not trigger weakpoint hit")
		_check(scene_audio.suppressed_weakpoint_count >= 7, "Test scene showcase did not demonstrate Volley coalescing")
		_check(scene_audio.body_hit_count >= 1, "Test scene showcase did not trigger body hit contrast")
	_cleanup_node(scene)


func _cleanup_node(node: Node) -> void:
	if is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
