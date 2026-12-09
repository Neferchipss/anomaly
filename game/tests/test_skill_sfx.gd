extends RefCounted
## Headless verification for #525: SkillSfx loads, each play_* method plays a stream on the UI bus,
## and the four sounds meet the length / peak / loudness limits.

const SkillSfxScene := preload("res://audio/skills/skill_sfx.tscn")
const SynthScript := preload("res://audio/skills/skill_ui_sfx_synth.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)


func _spawn() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var node: Node = SkillSfxScene.instantiate()
	tree.root.add_child(node)
	await tree.process_frame
	return node


func test_node_loads_with_streams_on_ui_bus() -> void:
	var sfx: Node = await _spawn()
	_check(sfx.get_script() != null and sfx is SkillSfx, "SkillSfx scene should load its script")
	for id: StringName in SynthScript.SOUND_IDS:
		_check(sfx.get_stream(id) != null, "Missing stream for %s" % String(id))
		var player: AudioStreamPlayer = sfx.get_player(id)
		_check(player != null, "Missing player for %s" % String(id))
		if player != null:
			_check(String(player.bus).to_lower() == "ui", "%s should be on the UI bus, got %s" % [String(id), String(player.bus)])
	sfx.queue_free()


func test_each_method_plays_its_stream() -> void:
	var sfx: Node = await _spawn()
	var calls: Dictionary = {
		SynthScript.SOUND_BUY: Callable(sfx, "play_buy"),
		SynthScript.SOUND_REFUND: Callable(sfx, "play_refund"),
		SynthScript.SOUND_POINT_EARNED: Callable(sfx, "play_point_earned"),
		SynthScript.SOUND_DENIED: Callable(sfx, "play_denied"),
	}
	for id: StringName in calls:
		(calls[id] as Callable).call()
		var player: AudioStreamPlayer = sfx.get_player(id)
		_check(sfx.last_sound == id, "%s: last_sound is %s" % [String(id), String(sfx.last_sound)])
		_check(int(sfx.play_counts[id]) == 1, "%s: play count %d" % [String(id), int(sfx.play_counts[id])])
		_check(player.stream != null and player.stream.get_length() > 0.0, "%s: no stream playing" % String(id))
		_check(player.playing, "%s: player not playing after call" % String(id))
	sfx.queue_free()


func test_sounds_meet_length_peak_and_loudness_limits() -> void:
	var rms: Array[float] = []
	for id: StringName in SynthScript.SOUND_IDS:
		var m: Dictionary = SynthScript.measure(id)
		_check(float(m["duration_s"]) <= 0.6, "%s longer than 0.6 s (%.3f)" % [String(id), float(m["duration_s"])])
		_check(float(m["peak_dbfs"]) <= -1.0, "%s peak %.2f dBFS above -1" % [String(id), float(m["peak_dbfs"])])
		rms.append(float(m["rms_dbfs"]))
	_check(rms.max() - rms.min() <= 4.0, "loudness spread %.2f dB > 4 dB" % (rms.max() - rms.min()))


func test_baked_wavs_match_the_synth_length() -> void:
	var sfx: Node = await _spawn()
	for id: StringName in SynthScript.SOUND_IDS:
		var stream: AudioStream = sfx.get_stream(id)
		var expected: float = float(SynthScript.measure(id)["duration_s"])
		_check(absf(stream.get_length() - expected) < 0.01, "%s stream length %.3f vs synth %.3f" % [String(id), stream.get_length(), expected])
	sfx.queue_free()
