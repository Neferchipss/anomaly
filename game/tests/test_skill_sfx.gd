extends RefCounted
## Headless verification for #525: SkillSfx loads, each play_* method plays a stream on the UI bus,
## and the four sounds are short recorded takes (#916).

const SkillSfxScene := preload("res://audio/skills/skill_sfx.tscn")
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
	for id: StringName in SkillSfx.SOUND_IDS:
		_check(sfx.get_stream(id) != null, "Missing stream for %s" % String(id))
		var player: AudioStreamPlayer = sfx.get_player(id)
		_check(player != null, "Missing player for %s" % String(id))
		if player != null:
			_check(String(player.bus).to_lower() == "ui", "%s should be on the UI bus, got %s" % [String(id), String(player.bus)])
	sfx.queue_free()


func test_each_method_plays_its_stream() -> void:
	var sfx: Node = await _spawn()
	var calls: Dictionary = {
		SkillSfx.SOUND_BUY: Callable(sfx, "play_buy"),
		SkillSfx.SOUND_REFUND: Callable(sfx, "play_refund"),
		SkillSfx.SOUND_POINT_EARNED: Callable(sfx, "play_point_earned"),
		SkillSfx.SOUND_DENIED: Callable(sfx, "play_denied"),
	}
	for id: StringName in calls:
		(calls[id] as Callable).call()
		var player: AudioStreamPlayer = sfx.get_player(id)
		_check(sfx.last_sound == id, "%s: last_sound is %s" % [String(id), String(sfx.last_sound)])
		_check(int(sfx.play_counts[id]) == 1, "%s: play count %d" % [String(id), int(sfx.play_counts[id])])
		_check(player.stream != null and player.stream.get_length() > 0.0, "%s: no stream playing" % String(id))
		_check(player.playing, "%s: player not playing after call" % String(id))
	sfx.queue_free()


func test_sounds_are_short_recorded_takes() -> void:
	var sfx: Node = await _spawn()
	for id: StringName in SkillSfx.SOUND_IDS:
		var stream := sfx.get_stream(id) as AudioStreamOggVorbis
		_check(stream != null, "%s is not a recorded Ogg" % String(id))
		if stream == null:
			continue
		_check(stream.resource_path.begins_with("res://audio/sfx/ui/sfx_ui_weld_" if id == SkillSfx.SOUND_BUY
				else "res://audio/sfx/ui/sfx_ui_skill_"), "%s is not the ui take" % String(id))
		# the weld (#2066) hisses as it cools
		var cap: float = 2.6 if id == SkillSfx.SOUND_BUY else 0.8
		_check(stream.get_length() <= cap, "%s longer than %.1f s (%.3f)" % [String(id), cap, stream.get_length()])
	sfx.queue_free()
