extends RefCounted
## Headless tests for `CombatMusic` layered metal soundtrack (#244).

const CombatMusicScene := preload("res://audio/combat_music.tscn")
const CombatMusicScript := preload("res://audio/combat_music.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn_music() -> CombatMusicScript:
	var tree := Engine.get_main_loop() as SceneTree
	var inst: CombatMusicScript = CombatMusicScene.instantiate() as CombatMusicScript
	tree.root.add_child(inst)
	return inst


func _despawn_music(inst: CombatMusicScript) -> void:
	if inst == null or not is_instance_valid(inst):
		return
	var parent: Node = inst.get_parent()
	if parent != null:
		parent.remove_child(inst)
	inst.free()


func _assert_layers(actual: Array[StringName], expected: Array[StringName], context: String) -> void:
	if actual != expected:
		fail("%s: expected layers %s, got %s" % [context, str(expected), str(actual)])


func test_starts_in_ambience_with_named_bus_and_recipe() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: CombatMusicScript = _spawn_music()
	await tree.process_frame

	if music.get_music_bus() != AudioBusesScript.BUS_MUSIC:
		fail("expected Music bus, got %s" % String(music.get_music_bus()))
	for required_bus: StringName in AudioBusesScript.REQUIRED_BUSES:
		if AudioBusesScript.find_bus_index(required_bus) == -1:
			fail("required bus '%s' missing on AudioServer" % String(required_bus))

	var sync_stream: AudioStreamSynchronized = music.get_sync_stream()
	var expected_len: float = -1.0
	if sync_stream == null:
		fail("expected AudioStreamSynchronized on CombatMusic")
	else:
		if sync_stream.stream_count != 5:
			fail("expected 5 synchronized stems, got %d" % sync_stream.stream_count)
		for i: int in range(sync_stream.stream_count):
			var sub: AudioStream = sync_stream.get_sync_stream(i)
			if sub == null:
				fail("stem %d is null" % i)
				continue
			var ogg := sub as AudioStreamOggVorbis
			if ogg == null or not ogg.loop:
				fail("stem %d is not a looping OGG file" % i)
			var sub_len: float = sub.get_length()
			if sub_len <= 0.5:
				fail("stem %d length too short (%.3f s)" % [i, sub_len])
			if expected_len < 0.0:
				expected_len = sub_len
			elif not is_equal_approx(sub_len, expected_len):
				fail("stem %d length %.4f s != stem 0 length %.4f s (would drift)" % [i, sub_len, expected_len])

	var track_set: Resource = music.get_track_set()
	if track_set == null:
		fail("expected resolved MusicTrackSet")
	else:
		var loop_s: float = float(track_set.call("get_loop_duration_s"))
		if absf(expected_len - loop_s) > 0.01:
			fail("stem length %.4f s != documented loop length %.4f s" % [expected_len, loop_s])
		var recipe_path: String = String(track_set.get("recipe_path"))
		if recipe_path.is_empty() or not FileAccess.file_exists(recipe_path):
			fail("recipe file missing at %s" % recipe_path)
		var licence_text: String = String(track_set.get("licence"))
		if licence_text.strip_edges().is_empty():
			fail("MusicTrackSet licence metadata is empty")

	_assert_layers(music.get_active_layers(), [&"ambience"], "initial active")
	_assert_layers(music.get_audible_layers(), [&"ambience"], "initial audible")
	if not is_equal_approx(music.get_layer_gain(&"ambience"), 1.0):
		fail("expected initial ambience gain 1.0, got %.3f" % music.get_layer_gain(&"ambience"))
	if not is_equal_approx(music.get_layer_volume_db(&"ambience"), Tune.data.music_ambience_db):
		fail("expected initial ambience dB %.2f, got %.2f" % [
			Tune.data.music_ambience_db,
			music.get_layer_volume_db(&"ambience"),
		])
	if music.get_layer_volume_db(&"wave_1") > CombatMusicScript.SILENT_DB + 0.1:
		fail("expected wave_1 muted initially, got %.2f dB" % music.get_layer_volume_db(&"wave_1"))
	if music.is_processing():
		fail("expected CombatMusic _process disabled while idle")

	_despawn_music(music)


func test_signal_sequence_activates_expected_layers_per_wave_rage_and_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: CombatMusicScript = _spawn_music()
	await tree.process_frame

	var recorded_events: Array[Array] = []
	music.layers_changed.connect(func(layers: Array[StringName]) -> void:
		recorded_events.append(layers.duplicate())
	)

	# 1. Arena starts -> ambience fades out, wave_1 enters.
	Events.arena_started.emit(&"arena_test_1")
	_assert_layers(music.get_active_layers(), [&"wave_1"], "after arena_started")
	music.advance_fades(1.0)
	_assert_layers(music.get_audible_layers(), [&"wave_1"], "audible after arena_started")
	if music.get_layer_volume_db(&"ambience") > CombatMusicScript.SILENT_DB + 0.1:
		fail("expected ambience muted during combat, got %.2f dB" % music.get_layer_volume_db(&"ambience"))
	if not is_equal_approx(music.get_layer_volume_db(&"wave_1"), Tune.data.music_wave_layer_db):
		fail("expected wave_1 at %.2f dB, got %.2f dB" % [
			Tune.data.music_wave_layer_db,
			music.get_layer_volume_db(&"wave_1"),
		])

	# 2. Wave 1 signal right after arena_started stays idempotent at wave_1.
	Events.wave_started.emit(&"arena_test_1", 1)
	_assert_layers(music.get_active_layers(), [&"wave_1"], "after wave 1")

	# 3. Wave 2 adds wave_2 on top of wave_1.
	Events.wave_started.emit(&"arena_test_1", 2)
	_assert_layers(music.get_active_layers(), [&"wave_1", &"wave_2"], "after wave 2")
	music.advance_fades(1.0)
	_assert_layers(music.get_audible_layers(), [&"wave_1", &"wave_2"], "audible after wave 2")

	# 4. Wave 3 adds wave_3 on top of wave_1 + wave_2.
	Events.wave_started.emit(&"arena_test_1", 3)
	_assert_layers(music.get_active_layers(), [&"wave_1", &"wave_2", &"wave_3"], "after wave 3")
	music.advance_fades(1.0)
	_assert_layers(music.get_audible_layers(), [&"wave_1", &"wave_2", &"wave_3"], "audible after wave 3")

	# 5. Wave 4 clamps cleanly to all available wave layers without dropping anything.
	Events.wave_started.emit(&"arena_test_1", 4)
	_assert_layers(music.get_active_layers(), [&"wave_1", &"wave_2", &"wave_3"], "after wave 4 clamp")

	# 6. Rage: the full-mix peak layer replaces the wave stack.
	Events.rage_activated.emit()
	_assert_layers(music.get_active_layers(), [&"rage_peak"], "during Rage")
	music.advance_fades(1.0)
	_assert_layers(music.get_audible_layers(), [&"rage_peak"], "audible during Rage")
	if not is_equal_approx(music.get_layer_volume_db(&"rage_peak"), Tune.data.music_rage_peak_db):
		fail("expected rage_peak at %.2f dB, got %.2f dB" % [
			Tune.data.music_rage_peak_db,
			music.get_layer_volume_db(&"rage_peak"),
		])

	# 7. Rage ends -> all 3 wave layers come back.
	Events.rage_ended.emit()
	_assert_layers(music.get_active_layers(), [&"wave_1", &"wave_2", &"wave_3"], "after rage_ended")
	music.advance_fades(1.0)
	_assert_layers(music.get_audible_layers(), [&"wave_1", &"wave_2", &"wave_3"], "audible after rage_ended")

	# 8. Arena cleared -> combat layers fade out, ambience returns.
	Events.arena_cleared.emit(&"arena_test_1")
	_assert_layers(music.get_active_layers(), [&"ambience"], "after arena_cleared")
	music.advance_fades(1.0)
	_assert_layers(music.get_audible_layers(), [&"ambience"], "audible after arena_cleared")
	if music.is_fading():
		fail("expected fades complete after 1.0 s")

	if recorded_events.size() != 6:
		fail("expected 6 distinct layers_changed emissions, got %d (%s)" % [recorded_events.size(), str(recorded_events)])

	_despawn_music(music)


func test_rage_during_early_wave_and_outside_combat() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: CombatMusicScript = _spawn_music()
	await tree.process_frame

	# Rage outside combat plays the peak and restores ambience on end.
	Events.rage_activated.emit()
	_assert_layers(music.get_active_layers(), [&"rage_peak"], "rage outside combat")
	Events.rage_ended.emit()
	_assert_layers(music.get_active_layers(), [&"ambience"], "rage ended outside combat")

	# Rage during wave 2 restores wave 2 on end (not wave 3).
	Events.arena_started.emit(&"arena_early")
	Events.wave_started.emit(&"arena_early", 2)
	Events.rage_activated.emit()
	_assert_layers(music.get_active_layers(), [&"rage_peak"], "rage on wave 2")
	Events.rage_ended.emit()
	_assert_layers(music.get_active_layers(), [&"wave_1", &"wave_2"], "after rage on wave 2")

	# Arena clear cleans up back to ambience.
	Events.arena_cleared.emit(&"arena_early")
	_assert_layers(music.get_active_layers(), [&"ambience"], "after early arena clear")

	_despawn_music(music)


func test_all_crossfades_are_smooth_and_at_most_one_second() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: CombatMusicScript = _spawn_music()
	await tree.process_frame

	# Verify all default Tuning crossfade durations are <= 1.0 s.
	var default_fades: Array[float] = [
		Tune.data.music_max_crossfade_s,
		Tune.data.music_combat_enter_fade_s,
		Tune.data.music_wave_add_fade_s,
		Tune.data.music_arena_clear_fade_s,
		Tune.data.music_rage_enter_fade_s,
		Tune.data.music_rage_exit_fade_s,
	]
	for d: float in default_fades:
		if d <= 0.0 or d > 1.0:
			fail("expected default crossfade duration in (0, 1.0], got %.3f" % d)

	# Smooth mid-fade check on wave_add (0.60 s default).
	Events.arena_started.emit(&"arena_fade")
	music.advance_fades(1.0)
	Events.wave_started.emit(&"arena_fade", 2)
	if not music.is_fading():
		fail("expected wave_2 transition to crossfade smoothly rather than snap")
	if not music.is_processing():
		fail("expected _process enabled during active crossfade")

	music.advance_fades(0.30)
	var mid_gain: float = music.get_layer_gain(&"wave_2")
	if mid_gain <= 0.2 or mid_gain >= 0.8:
		fail("expected wave_2 gain near 0.5 halfway through 0.60 s fade, got %.3f" % mid_gain)

	music.advance_fades(0.35)
	if not is_equal_approx(music.get_layer_gain(&"wave_2"), 1.0):
		fail("expected wave_2 gain 1.0 after 0.65 s, got %.3f" % music.get_layer_gain(&"wave_2"))
	if music.is_fading() or music.is_processing():
		fail("expected crossfade settled and _process disabled after completion")

	# Hard-clamp check: even if tuning is misconfigured > 1.0 s, crossfades stay <= 1.0 s.
	var saved_clear: float = Tune.data.music_arena_clear_fade_s
	var saved_max: float = Tune.data.music_max_crossfade_s
	Tune.data.music_arena_clear_fade_s = 4.0
	Tune.data.music_max_crossfade_s = 4.0

	Events.arena_cleared.emit(&"arena_fade")
	if music.last_fade_duration_s > 1.0:
		fail("crossfade exceeded hard 1.0 s limit: %.3f s" % music.last_fade_duration_s)
	music.advance_fades(1.0)
	if music.is_fading():
		fail("crossfade did not finish within 1.0 s even after clamping")
	_assert_layers(music.get_audible_layers(), [&"ambience"], "audible after clamped 1.0 s clear fade")

	Tune.data.music_arena_clear_fade_s = saved_clear
	Tune.data.music_max_crossfade_s = saved_max
	_despawn_music(music)


func test_mismatched_arena_clear_ignored_and_exit_tree_disconnects() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: CombatMusicScript = _spawn_music()
	await tree.process_frame

	Events.arena_started.emit(&"arena_alpha")
	Events.wave_started.emit(&"arena_alpha", 2)

	# Clearing a different arena ID must not kill the active arena's music.
	Events.arena_cleared.emit(&"arena_beta")
	if not music.is_in_combat():
		fail("mismatched arena_cleared(&'arena_beta') wrongly cleared &'arena_alpha'")
	_assert_layers(music.get_active_layers(), [&"wave_1", &"wave_2"], "after mismatched clear")

	# Matching arena ID clears properly.
	Events.arena_cleared.emit(&"arena_alpha")
	if music.is_in_combat():
		fail("matching arena_cleared(&'arena_alpha') failed to exit combat")

	# Removing from tree disconnects all Events signals cleanly.
	var parent: Node = music.get_parent()
	if parent != null:
		parent.remove_child(music)

	Events.arena_started.emit(&"arena_after_exit")
	Events.wave_started.emit(&"arena_after_exit", 3)
	Events.rage_activated.emit()
	if music.is_in_combat() or music.is_rage_active():
		fail("CombatMusic still reacted to Events after _exit_tree()")

	music.free()


func test_restarted_arena_begins_at_wave_one_again() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: CombatMusicScript = _spawn_music()
	await tree.process_frame

	Events.arena_started.emit(&"arena_retry")
	Events.wave_started.emit(&"arena_retry", 3)
	# Death and restart: the arena resets and starts again without ever being cleared.
	Events.arena_started.emit(&"arena_retry")
	_assert_layers(music.get_active_layers(), [&"wave_1"], "after arena restart")

	_despawn_music(music)


func test_proof_scene_loads_cleanly() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load("res://audio/music/combat_music_proof.tscn") as PackedScene
	if packed == null:
		fail("failed to load combat_music_proof.tscn")
		return
	var inst: Node = packed.instantiate()
	tree.root.add_child(inst)
	await tree.process_frame
	var music: CombatMusicScript = inst.get_node_or_null("%CombatMusic") as CombatMusicScript
	if music == null:
		fail("proof scene missing %CombatMusic child")
	else:
		_assert_layers(music.get_active_layers(), [&"ambience"], "proof scene initial")
	tree.root.remove_child(inst)
	inst.free()
