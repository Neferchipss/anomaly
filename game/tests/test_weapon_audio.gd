extends RefCounted

const AudioBusesScript := preload("res://audio/audio_buses.gd")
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


## Decoded mono samples of a recorded take.
func _decode(stream: AudioStream) -> PackedFloat32Array:
	var playback: AudioStreamPlayback = stream.instantiate_playback()
	playback.start(0.0)
	var frames: PackedVector2Array = playback.mix_audio(1.0, int(stream.get_length() * AudioServer.get_mix_rate()))
	var out := PackedFloat32Array()
	out.resize(frames.size())
	for i: int in frames.size():
		out[i] = (frames[i].x + frames[i].y) * 0.5
	return out


func _peak(samples: PackedFloat32Array) -> float:
	var peak: float = 0.0
	for v: float in samples:
		peak = maxf(peak, absf(v))
	return peak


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


func test_take_files_exist_distinct_and_never_clip() -> void:
	var longest: Dictionary = {}
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		var takes: Array = []
		for n: int in range(1, 8):
			var path: String = "%s/sfx_weapon_%s_fire_%02d.ogg" % [WeaponAudioScript.TAKE_DIR, mode, n]
			if ResourceLoader.exists(path):
				takes.append(load(path))
		if takes.is_empty():
			fail("no take on disk for %s" % mode)
			continue
		for take: AudioStreamOggVorbis in takes:
			var peak: float = _peak(_decode(take))
			if peak >= 0.999 or peak < 0.2:
				fail("%s take peak %.3f outside (0.2, 0.999)" % [mode, peak])
			longest[mode] = maxf(longest.get(mode, 0.0), take.get_length())
	if longest.has(&"volley") and longest.has(&"rifle") and longest[&"volley"] <= longest[&"rifle"] * 1.5:
		fail("volley shot (%.3fs) should be substantially longer than rifle (%.3fs)" % [
			longest[&"volley"], longest[&"rifle"]])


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

	# Full-auto mix of the recorded rifle take at the game's fire rate, trim and pitches never clips.
	var rifle: PackedFloat32Array = _decode(audio.get_stream_for_mode(&"rifle"))
	var gain: float = db_to_linear(Tune.data.weapon_audio_rifle_volume_db + Tune.data.weapon_audio_auto_voice_trim_db)
	var hop: int = int(AudioServer.get_mix_rate() / fire_rate)
	var mix := PackedFloat32Array()
	mix.resize(hop * SHOT_COUNT + int(rifle.size() * 1.1))
	for s: int in SHOT_COUNT:
		var pitch: float = pitches[s]
		for i: int in int(rifle.size() / pitch):
			mix[s * hop + i] += rifle[mini(int(i * pitch), rifle.size() - 1)] * gain
	var mix_peak: float = _peak(mix)
	print("[test_weapon_audio] full-auto rifle (%d shots @ %.1f/s): voices_used=%d steals=%d mix_peak=%.3f" % [
		SHOT_COUNT, fire_rate, players_used.size(), audio.get_steal_count(), mix_peak])
	if mix_peak >= 0.99:
		fail("full-auto rifle overlap mix clipped (peak=%.4f)" % mix_peak)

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
