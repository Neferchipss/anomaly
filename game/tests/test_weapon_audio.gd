extends RefCounted

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/weapons/weapon_sfx_synth.gd")
const WeaponAudioScript := preload("res://audio/weapons/weapon_audio.gd")
const WEAPON_AUDIO_SCENE := preload("res://audio/weapons/weapon_audio.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _mount_audio() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var audio: WeaponAudioScript = WEAPON_AUDIO_SCENE.instantiate() as WeaponAudioScript
	tree.root.add_child(audio)
	return {"tree": tree, "audio": audio}


func _unmount(ctx: Dictionary) -> void:
	var tree: SceneTree = ctx["tree"]
	var audio: Node = ctx["audio"]
	if is_instance_valid(audio):
		if audio.is_inside_tree():
			tree.root.remove_child(audio)
		audio.free()


func test_audio_bus_layout_has_master_music_sfx_and_limiter() -> void:
	var ok: bool = AudioBusesScript.ensure_loaded()
	if not ok:
		fail("AudioBuses.ensure_loaded() returned false")

	var master_idx: int = AudioServer.get_bus_index(AudioBusesScript.BUS_MASTER)
	var music_idx: int = AudioServer.get_bus_index(AudioBusesScript.BUS_MUSIC)
	var sfx_idx: int = AudioServer.get_bus_index(AudioBusesScript.BUS_SFX)
	if master_idx != 0:
		fail("expected Master bus at index 0, got %d" % master_idx)
	if music_idx == -1:
		fail("Music bus missing from AudioServer")
	if sfx_idx == -1:
		fail("SFX bus missing from AudioServer")
	if sfx_idx != -1 and AudioServer.get_bus_send(sfx_idx) != AudioBusesScript.BUS_MASTER:
		fail("SFX bus should route to Master, got %s" % AudioServer.get_bus_send(sfx_idx))
	if not AudioBusesScript.bus_has_limiter(AudioBusesScript.BUS_SFX):
		fail("SFX bus should have an enabled AudioEffectLimiter to prevent clipping")


func test_wav_assets_exist_distinct_and_never_clip() -> void:
	var durations: Dictionary = {}
	var peaks: Dictionary = {}
	for sound_id: StringName in SynthScript.WAV_PATHS:
		var wav_path: String = str(SynthScript.WAV_PATHS[sound_id])
		var abs_path: String = ProjectSettings.globalize_path(wav_path)
		if not FileAccess.file_exists(abs_path):
			fail("baked WAV missing on disk: %s" % wav_path)
			continue
		var samples: PackedFloat32Array = SynthScript.read_wav_samples(wav_path)
		if samples.size() < 4000:
			fail("WAV %s decoded too few samples (%d)" % [wav_path, samples.size()])
			continue
		var stats: Dictionary = SynthScript.measure_stats(samples, SynthScript.SAMPLE_RATE)
		var peak_db: float = float(stats["peak_dbfs"])
		var clipped: int = int(stats["clipped_samples"])
		if clipped > 0:
			fail("WAV %s has %d clipped samples (>= 0.999)" % [wav_path, clipped])
		if peak_db < -8.0 or peak_db > -0.5:
			fail("WAV %s peak %.2f dBFS outside chunky headroom range [-8.0, -0.5]" % [wav_path, peak_db])
		durations[sound_id] = float(stats["duration_s"])
		peaks[sound_id] = peak_db

	if durations.has(&"volley") and durations.has(&"rifle"):
		if float(durations[&"volley"]) <= float(durations[&"rifle"]) * 1.8:
			fail("volley shot (%.3fs) should be substantially longer than rifle (%.3fs)" % [
				float(durations[&"volley"]), float(durations[&"rifle"])
			])
	if peaks.has(&"volley") and peaks.has(&"rifle"):
		if float(peaks[&"volley"]) <= float(peaks[&"rifle"]):
			fail("volley peak (%.2f dBFS) should hit harder than single rifle shot (%.2f dBFS)" % [
				float(peaks[&"volley"]), float(peaks[&"rifle"])
			])


func test_each_mode_weapon_fired_plays_its_own_distinct_stream_on_sfx_bus() -> void:
	var ctx: Dictionary = _mount_audio()
	var audio: WeaponAudioScript = ctx["audio"]

	var played_by_mode: Dictionary = {}
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		Events.weapon_fired.emit(mode, Vector3(0.0, 1.7, 0.0), Vector3.FORWARD)
		var expected_stream: AudioStream = audio.get_stream_for_mode(mode)
		var actual_stream: AudioStream = audio.get_last_played_stream()
		var player: AudioStreamPlayer = audio.get_last_played_player()

		if expected_stream == null:
			fail("missing AudioStream for mode %s" % mode)
			continue
		if actual_stream != expected_stream:
			fail("weapon_fired(%s) played unexpected stream (%s vs %s)" % [mode, actual_stream, expected_stream])
		if audio.get_last_played_bus() != AudioBusesScript.BUS_SFX:
			fail("weapon_fired(%s) did not route to SFX bus (got %s)" % [mode, audio.get_last_played_bus()])
		if player == null or player.stream != expected_stream or player.bus != AudioBusesScript.BUS_SFX:
			fail("AudioStreamPlayer for %s missing stream or SFX bus assignment" % mode)
		played_by_mode[mode] = actual_stream

	if played_by_mode.size() == 3:
		var p_s: AudioStream = played_by_mode[&"pistol"]
		var r_s: AudioStream = played_by_mode[&"rifle"]
		var v_s: AudioStream = played_by_mode[&"volley"]
		if p_s == r_s or p_s == v_s or r_s == v_s:
			fail("pistol, rifle, and volley must each play their own distinct AudioStream")

	_unmount(ctx)


func test_weapon_mode_changed_plays_distinct_mode_switch_stream_on_sfx_bus() -> void:
	var ctx: Dictionary = _mount_audio()
	var audio: WeaponAudioScript = ctx["audio"]

	Events.weapon_mode_changed.emit(&"rifle")
	var switch_stream: AudioStream = audio.get_last_played_stream()
	if switch_stream == null or switch_stream != audio.get_mode_switch_stream():
		fail("weapon_mode_changed did not play mode_switch stream")
	if audio.get_last_played_bus() != AudioBusesScript.BUS_SFX:
		fail("mode_switch did not route to SFX bus (got %s)" % audio.get_last_played_bus())
	if audio.get_switch_play_count() != 1:
		fail("expected switch_play_count == 1, got %d" % audio.get_switch_play_count())

	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		if switch_stream == audio.get_stream_for_mode(mode):
			fail("mode_switch stream must be distinct from %s shot stream" % mode)

	# Switching to another mode triggers again; duplicate announcement of same mode is ignored.
	Events.weapon_mode_changed.emit(&"rifle")
	if audio.get_switch_play_count() != 1:
		fail("duplicate same-mode weapon_mode_changed should not retrigger switch sound")
	Events.weapon_mode_changed.emit(&"volley")
	if audio.get_switch_play_count() != 2:
		fail("switching to volley should increment switch_play_count to 2, got %d" % audio.get_switch_play_count())

	_unmount(ctx)


func test_small_pitch_variation_across_shots() -> void:
	var ctx: Dictionary = _mount_audio()
	var audio: WeaponAudioScript = ctx["audio"]

	var jitters: Dictionary = {
		&"pistol": Tune.data.weapon_audio_pistol_pitch_jitter,
		&"rifle": Tune.data.weapon_audio_rifle_pitch_jitter,
		&"volley": Tune.data.weapon_audio_volley_pitch_jitter,
	}

	for mode: StringName in jitters:
		var jitter: float = float(jitters[mode])
		var unique_pitches: Dictionary = {}
		for _i: int in range(12):
			Events.weapon_fired.emit(mode, Vector3.ZERO, Vector3.FORWARD)
			var p: float = audio.get_last_played_pitch()
			if absf(p - 1.0) > jitter + 0.001:
				fail("mode %s pitch %.4f exceeded +/-%.4f range" % [mode, p, jitter])
			unique_pitches[int(roundf(p * 10000.0))] = true
		if unique_pitches.size() < 4:
			fail("mode %s pitch variation too static (only %d distinct values in 12 shots)" % [mode, unique_pitches.size()])

	_unmount(ctx)


func test_full_auto_rifle_neither_clips_nor_cuts_itself_off() -> void:
	var ctx: Dictionary = _mount_audio()
	var tree: SceneTree = ctx["tree"]
	var audio: WeaponAudioScript = ctx["audio"]

	var fire_rate: float = Tune.data.rifle_fire_rate
	var frames_per_shot: int = maxi(1, int(roundf(60.0 / maxf(fire_rate, 1.0))))
	var players_used: Dictionary = {}
	var pitches := PackedFloat32Array()

	const SHOT_COUNT := 12
	for s: int in range(SHOT_COUNT):
		Events.weapon_fired.emit(&"rifle", Vector3(0.0, 1.7, 0.0), Vector3.FORWARD)
		var p: AudioStreamPlayer = audio.get_last_played_player()
		if p != null:
			players_used[p.get_instance_id()] = true
		pitches.append(audio.get_last_played_pitch())
		for _f: int in range(frames_per_shot):
			await tree.physics_frame

	if audio.get_play_count() != SHOT_COUNT:
		fail("expected %d rifle plays, got %d" % [SHOT_COUNT, audio.get_play_count()])
	if audio.get_steal_count() != 0:
		fail("full-auto rifle cut off an active voice (%d steals)" % audio.get_steal_count())
	if players_used.size() < 3:
		fail("full-auto rifle should spread overlapping voices across the pool (used only %d)" % players_used.size())

	# Verify full-auto PCM mix at 10 shots/s never clips (peak < 0.0 dBFS, 0 clipped samples).
	var rifle_samples: PackedFloat32Array = SynthScript.read_wav_samples(str(SynthScript.WAV_PATHS[&"rifle"]))
	var mix: PackedFloat32Array = SynthScript.simulate_full_auto_mix(
		rifle_samples,
		SHOT_COUNT,
		fire_rate,
		pitches,
		Tune.data.weapon_audio_rifle_volume_db,
		Tune.data.weapon_audio_auto_voice_trim_db,
		-1.0,
		SynthScript.SAMPLE_RATE,
	)
	var mix_stats: Dictionary = SynthScript.measure_stats(mix, SynthScript.SAMPLE_RATE)
	print("[test_weapon_audio] full-auto rifle (%d shots @ %.1f/s): voices_used=%d steals=%d mix_peak=%.2f dBFS clipped=%d" % [
		SHOT_COUNT,
		fire_rate,
		players_used.size(),
		audio.get_steal_count(),
		float(mix_stats["peak_dbfs"]),
		int(mix_stats["clipped_samples"]),
	])
	if int(mix_stats["clipped_samples"]) > 0 or float(mix_stats["peak_linear"]) >= 0.99:
		fail("full-auto rifle overlap mix clipped (peak=%.4f, clipped=%d)" % [
			float(mix_stats["peak_linear"]), int(mix_stats["clipped_samples"])
		])

	_unmount(ctx)


func test_weapon_audio_zero_allocations_and_clean_event_disconnect() -> void:
	var ctx: Dictionary = _mount_audio()
	var audio: WeaponAudioScript = ctx["audio"]

	var initial_children: int = audio.get_child_count()
	for i: int in range(24):
		var mode: StringName = [&"pistol", &"rifle", &"volley"][i % 3]
		Events.weapon_fired.emit(mode, Vector3.ZERO, Vector3.FORWARD)
	if audio.get_child_count() != initial_children:
		fail("WeaponAudio allocated nodes during firing (%d -> %d)" % [initial_children, audio.get_child_count()])

	_unmount(ctx)

	# Emitting after unmount must not throw or stay connected.
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.weapon_mode_changed.emit(&"pistol")
