extends RefCounted
## Headless verification for #660: each Ledger event picks its sound, the salvage rate limit holds,
## nothing plays for an empty level id, and the death screen / boss stinger mute it.

const LedgerAudioScene := preload("res://audio/ledger_audio.tscn")
const SynthScript := preload("res://audio/ledger_audio_synth.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)


func _spawn() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var node: Node = LedgerAudioScene.instantiate()
	tree.root.add_child(node)
	await tree.process_frame
	return node


func _events() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Events")


func test_each_event_picks_the_right_sound() -> void:
	var a: Node = await _spawn()
	var ev: Node = _events()
	for kind: StringName in [&"remnant", &"secret", &"contraband", &"salvage"]:
		a.step(1.0)
		ev.ledger_item_found.emit(&"level_1", kind, &"x")
		_check(a.last_sound == kind, "%s played %s" % [String(kind), String(a.last_sound)])
		_check(a.get_player(kind).playing, "%s player not playing" % String(kind))
	ev.ledger_mark_completed.emit(&"level_1", &"salvage")
	_check(a.last_sound == &"mark", "mark completed played %s" % String(a.last_sound))
	var before: int = a.play_counts.values().reduce(func(x: int, y: int) -> int: return x + y, 0)
	ev.ledger_first_mark.emit(&"level_1", &"salvage")
	var after: int = a.play_counts.values().reduce(func(x: int, y: int) -> int: return x + y, 0)
	_check(before == after, "ledger_first_mark must have no sound of its own")
	ev.ledger_item_found.emit(&"level_1", &"unknown", &"x")
	_check(a.play_counts.values().reduce(func(x: int, y: int) -> int: return x + y, 0) == after, "unknown kind played a sound")
	a.queue_free()


func test_salvage_rate_limit_holds() -> void:
	var a: Node = await _spawn()
	var ev: Node = _events()
	a.step(1.0)
	for i: int in 5:
		ev.ledger_item_found.emit(&"level_1", &"salvage", StringName("s%d" % i))
		a.step(0.03)
	_check(int(a.play_counts[&"salvage"]) == 1, "5 breaks in 0.15 s should play once, got %d" % int(a.play_counts[&"salvage"]))
	a.step(0.2)
	ev.ledger_item_found.emit(&"level_1", &"salvage", &"later")
	_check(int(a.play_counts[&"salvage"]) == 2, "salvage after the gap should play")
	a.queue_free()


func test_empty_level_id_is_silent() -> void:
	var a: Node = await _spawn()
	var ev: Node = _events()
	ev.ledger_item_found.emit(&"", &"remnant", &"x")
	ev.ledger_mark_completed.emit(&"", &"remnants")
	_check(a.last_sound == &"", "empty level id played %s" % String(a.last_sound))
	a.queue_free()


func test_death_screen_and_boss_stinger_mute() -> void:
	var a: Node = await _spawn()
	var ev: Node = _events()
	ev.player_died.emit()
	ev.ledger_item_found.emit(&"level_1", &"secret", &"x")
	_check(a.last_sound == &"", "played during the death screen")
	ev.player_respawned.emit()
	ev.ledger_item_found.emit(&"level_1", &"secret", &"x")
	_check(a.last_sound == &"secret", "did not resume after respawn")
	a.last_sound = &""
	ev.boss_phase_changed.emit(2)
	ev.ledger_mark_completed.emit(&"level_1", &"secret")
	_check(a.last_sound == &"", "played over a boss phase stinger")
	a.step(a.boss_stinger_hold_s + 0.1)
	ev.ledger_mark_completed.emit(&"level_1", &"secret")
	_check(a.last_sound == &"mark", "did not resume after the stinger hold")
	a.queue_free()


func _find_ledger_audio(root: Node, out: Array[Node]) -> void:
	if root is LedgerAudio:
		out.append(root)
	for c: Node in root.get_children():
		_find_ledger_audio(c, out)


func test_every_level_has_exactly_one_ledger_audio_that_reacts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ev: Node = _events()
	for n: int in range(1, 6):
		var path := "res://levels/level%d/level_%d.tscn" % [n, n]
		var level: Node = (load(path) as PackedScene).instantiate()
		tree.root.add_child(level)
		await tree.process_frame
		var found: Array[Node] = []
		_find_ledger_audio(level, found)
		_check(found.size() == 1, "%s has %d LedgerAudio nodes, want 1" % [path, found.size()])
		if found.size() == 1:
			var a: LedgerAudio = found[0] as LedgerAudio
			var lid := StringName("level_%d" % n)
			a.step(1.0)
			ev.ledger_item_found.emit(lid, &"salvage", &"t")
			_check(a.last_sound == &"salvage", "%s: salvage break not heard (%s)" % [path, String(a.last_sound)])
			ev.ledger_item_found.emit(lid, &"remnant", &"t")
			_check(a.last_sound == &"remnant", "%s: remnant pickup not heard (%s)" % [path, String(a.last_sound)])
			ev.ledger_mark_completed.emit(lid, &"salvage")
			_check(a.last_sound == &"mark", "%s: point award not heard (%s)" % [path, String(a.last_sound)])
		level.queue_free()
		await tree.process_frame


func test_sounds_are_on_sfx_bus_within_length_and_peak() -> void:
	var a: Node = await _spawn()
	for id: StringName in SynthScript.SOUND_IDS:
		var p: AudioStreamPlayer = a.get_player(id)
		_check(p != null and String(p.bus).to_lower() == "sfx", "%s not on SFX bus" % String(id))
		var st: AudioStreamWAV = a.get_stream(id)
		var dur: float = st.get_length()
		_check(absf(dur - float(SynthScript.DURATIONS[id])) < 0.01, "%s length %.3f" % [String(id), dur])
		var peak: float = 0.0
		for v: float in SynthScript.decode(st):
			peak = maxf(peak, absf(v))
		_check(peak > 0.1 and peak <= 0.72, "%s peak %.3f" % [String(id), peak])
	_check(a.salvage_db < a.remnant_db, "salvage must be the quietest")
	a.queue_free()
