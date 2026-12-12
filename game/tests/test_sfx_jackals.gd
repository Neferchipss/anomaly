extends RefCounted
## #874: the Jackal Claw and Pouncer play the recorded ElevenLabs takes, not the synth.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const ClawAudioScene := preload("res://audio/jackal_claw_audio.tscn")
const PouncerAudioScene := preload("res://audio/jackal_pouncer_audio.tscn")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")

const DIR := "res://audio/sfx/enemies"
## id -> number of takes
const TAKES := {
	&"sfx_enemy_claw_death": 2, &"sfx_enemy_claw_hit": 2, &"sfx_enemy_claw_pain": 3, &"sfx_enemy_claw_pain_weak": 2,
	&"sfx_enemy_claw_parried": 2, &"sfx_enemy_claw_presence_loop": 1, &"sfx_enemy_claw_snarl": 3,
	&"sfx_enemy_claw_swipe": 2, &"sfx_enemy_claw_windup": 2,
	&"sfx_enemy_pouncer_bottle_burst": 2, &"sfx_enemy_pouncer_death": 2, &"sfx_enemy_pouncer_hiss_loop": 1,
	&"sfx_enemy_pouncer_landing": 2, &"sfx_enemy_pouncer_pain": 3, &"sfx_enemy_pouncer_whistle": 2,
	&"sfx_enemy_pouncer_whoosh": 2, &"sfx_enemy_pouncer_yelp": 2,
}

var _failed: Array[String] = []
## [cue, enemy, player, stream at that moment, pitch_scale at that moment] (voices are reused later)
var _played: Array[Array] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_every_id_has_its_takes_and_they_load_as_audio_streams() -> void:
	for id: StringName in TAKES:
		var loop: bool = String(id).ends_with("_loop")
		var takes: Array = TakesScript.load_takes(id, loop)
		_check(takes.size() == TAKES[id], "%s: expected %d takes, found %d" % [id, TAKES[id], takes.size()])
		for i: int in takes.size():
			var stream := takes[i] as AudioStream
			_check(stream is AudioStreamOggVorbis, "%s take %d is not an Ogg stream" % [id, i + 1])
			_check(stream != null and stream.get_length() > 0.05, "%s take %d is empty" % [id, i + 1])
			if not loop and stream != null:
				_check(stream.get_length() < 1.1, "%s take %d too long (%.2f s)" % [id, i + 1, stream.get_length()])
		if loop and not takes.is_empty():
			_check((takes[0] as AudioStreamOggVorbis).loop, "%s must loop" % id)


func test_picker_never_repeats_a_take_and_pitch_stays_within_3_percent() -> void:
	var picker := TakesScript.new()
	var takes: Array = TakesScript.load_takes(&"sfx_enemy_claw_snarl")
	var last: AudioStream = null
	var seen: Dictionary = {}
	for _i: int in 200:
		var stream: AudioStream = picker.pick(&"t", takes)
		_check(stream != last, "same take twice in a row")
		last = stream
		seen[stream] = true
		var p: float = picker.pitch()
		_check(p >= 0.97 and p <= 1.03, "pitch %.3f outside +-3%%" % p)
	_check(seen.size() == takes.size(), "not every take was picked")


func test_claw_triggers_play_recorded_takes_never_the_same_twice() -> void:
	var world := _make_world()
	var audio := _make_claw_audio(world)
	var claw: JackalClaw = _spawn_claw(world)
	var triggers: Dictionary = {
		&"windup": func() -> void: claw.swipe_tell_started.emit(1, 0.5),
		&"swipe": func() -> void: claw.swipe_struck.emit(1, false),
		&"hit": func() -> void: claw.swipe_struck.emit(1, true),
		&"parried": func() -> void: claw.parried.emit(null, 1.5),
		&"pain": func() -> void: claw.apply_damage(1.0, null, false),
		&"pain_weak": func() -> void: claw.apply_damage(1.0, null, true),
	}
	for cue: StringName in triggers:
		_played.clear()
		for _i: int in 12:
			triggers[cue].call()
			audio.step(2.0)
		var mine: Array[Array] = _of(cue)
		_check(mine.size() >= 8, "claw %s played %d times" % [cue, mine.size()])
		_check_file_backed(cue, mine, "sfx_enemy_claw_")
	# snarls run on their own timer
	_played.clear()
	for _i: int in 1200:
		audio.step(1.0 / 60.0)
	_check_file_backed(&"snarl", _of(&"snarl"), "sfx_enemy_claw_snarl")
	_check(_of(&"snarl").size() >= 3, "claw snarled %d times" % _of(&"snarl").size())
	# death: one claw per cry
	_played.clear()
	for _i: int in 8:
		var victim: JackalClaw = _spawn_claw(world)
		victim.apply_damage(9999.0, null, false)
		audio.step(2.0)
	_check_file_backed(&"death", _of(&"death"), "sfx_enemy_claw_death")
	_check(_of(&"death").size() == 8, "expected 8 death cries, got %d" % _of(&"death").size())
	_cleanup(world)


func test_claw_presence_loop_is_the_recorded_loop() -> void:
	var world := _make_world()
	var claw: JackalClaw = _spawn_claw(world)
	var presence := claw.call(&"get_presence_audio") as AudioStreamPlayer3D
	_check(presence != null and presence.stream is AudioStreamOggVorbis, "claw presence loop is not file-backed")
	if presence != null and presence.stream is AudioStreamOggVorbis:
		_check(presence.stream.resource_path.contains("sfx_enemy_claw_presence_loop"), "wrong claw presence file")
		_check((presence.stream as AudioStreamOggVorbis).loop, "claw presence loop does not loop")
	_cleanup(world)


func test_pouncer_triggers_play_recorded_takes_never_the_same_twice() -> void:
	var world := _make_world()
	var audio := _make_pouncer_audio(world)
	var pouncer: JackalPouncer = _spawn_pouncer(world)
	var triggers: Dictionary = {
		&"whistle": func() -> void: pouncer.tell_started.emit(Tune.data.pouncer_tell_s),
		&"whoosh": func() -> void: pouncer.leap_started.emit(Vector3.ZERO),
		&"landing": func() -> void: pouncer.landed.emit(),
		&"parried": func() -> void: pouncer.parried.emit(null, 1.5),
		&"burst": func() -> void: pouncer.bottle_burst.emit(&"bottle_l"),
		&"pain": func() -> void: pouncer.apply_damage(1.0, null, false),
	}
	for cue: StringName in triggers:
		_played.clear()
		for _i: int in 12:
			triggers[cue].call()
			audio.step(2.0)
		var mine: Array[Array] = _of(cue)
		_check(mine.size() >= 8, "pouncer %s played %d times" % [cue, mine.size()])
		_check_file_backed(cue, mine, "sfx_enemy_pouncer_")
	# the whistle lasts exactly as long as the tell
	_played.clear()
	pouncer.tell_started.emit(Tune.data.pouncer_tell_s)
	var whistle: Array[Array] = _of(&"whistle")
	if whistle.size() == 1:
		var length: float = (whistle[0][3] as AudioStream).get_length() / float(whistle[0][4])
		_check(absf(length - Tune.data.pouncer_tell_s) <= 0.01, "whistle %.3f s vs tell %.3f s" % [length, Tune.data.pouncer_tell_s])
	_played.clear()
	for _i: int in 8:
		var victim: JackalPouncer = _spawn_pouncer(world)
		victim.apply_damage(9999.0, null, false)
		audio.step(2.0)
	_check_file_backed(&"death", _of(&"death"), "sfx_enemy_pouncer_death")
	_check(_of(&"death").size() == 8, "expected 8 death cries, got %d" % _of(&"death").size())
	# the circling hiss is the recorded loop
	var hiss: AudioStream = audio.get_hiss_stream()
	_check(hiss is AudioStreamOggVorbis and (hiss as AudioStreamOggVorbis).loop, "hiss is not the recorded loop")
	_check(hiss != null and hiss.resource_path.contains("sfx_enemy_pouncer_hiss_loop"), "wrong hiss file")
	_cleanup(world)


func test_pouncer_presence_loop_is_the_recorded_loop() -> void:
	var world := _make_world()
	var pouncer: JackalPouncer = _spawn_pouncer(world)
	var presence := pouncer.call(&"get_presence_audio") as AudioStreamPlayer3D
	_check(presence != null and presence.stream is AudioStreamOggVorbis, "pouncer presence loop is not file-backed")
	if presence != null and presence.stream is AudioStreamOggVorbis:
		_check(presence.stream.resource_path.contains("sfx_enemy_pouncer_hiss_loop"), "wrong pouncer presence file")
	_cleanup(world)


## In the real level (not a proof scene): the audio nodes placed in level 1 play the recorded takes.
func test_level_1_plays_recorded_takes_for_both_jackals() -> void:
	var level := (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate() as Node3D
	_tree().root.add_child(level)
	for _i: int in 10:
		await _tree().process_frame
	var claw_audio: Node = level.get_node_or_null(^"JackalClawAudio")
	var pouncer_audio: Node = level.get_node_or_null(^"JackalPouncerAudio")
	_check(claw_audio != null and pouncer_audio != null, "level 1 lost its Jackal audio nodes")
	if claw_audio != null and pouncer_audio != null:
		claw_audio.sound_played.connect(func(cue: StringName, enemy: Node, player: AudioStreamPlayer3D) -> void:
			_played.append([cue, enemy, player, player.stream, player.pitch_scale]))
		pouncer_audio.sound_played.connect(func(cue: StringName, enemy: Node, player: AudioStreamPlayer3D) -> void:
			_played.append([cue, enemy, player, player.stream, player.pitch_scale]))
		var claw: JackalClaw = _spawn_claw(level)
		var pouncer: JackalPouncer = _spawn_pouncer(level)
		for _i: int in 3:
			claw.swipe_struck.emit(1, true)
			claw.parried.emit(null, 1.5)
			pouncer.landed.emit()
			pouncer.bottle_burst.emit(&"bottle_l")
			claw_audio.step(2.0)
			pouncer_audio.step(2.0)
		_check_file_backed(&"hit", _of(&"hit"), "sfx_enemy_claw_hit")
		_check_file_backed(&"parried", _of(&"parried"), "sfx_enemy_")
		_check_file_backed(&"landing", _of(&"landing"), "sfx_enemy_pouncer_landing")
		_check_file_backed(&"burst", _of(&"burst"), "sfx_enemy_pouncer_bottle_burst")
		_check(_played.size() >= 12, "level 1 played %d sounds, expected 12" % _played.size())
	level.get_parent().remove_child(level)
	level.free()


## Every play of `cue` used an Ogg file of the enemy sound set, and consecutive plays differ.
func _check_file_backed(cue: StringName, plays: Array[Array], prefix: String) -> void:
	var last: AudioStream = null
	for entry: Array in plays:
		var stream: AudioStream = entry[3]
		_check(stream is AudioStreamOggVorbis, "%s played a non-file stream" % cue)
		if stream == null:
			continue
		_check(stream.resource_path.begins_with(DIR) and stream.resource_path.contains(prefix), "%s played %s" % [cue, stream.resource_path])
		_check(float(entry[4]) > 0.8 and float(entry[4]) < 1.25, "%s pitch %.3f" % [cue, entry[4]])
		if last != null:
			_check(stream != last, "%s picked the same take twice in a row" % cue)
		last = stream


func _make_world() -> Node3D:
	_played.clear()
	var world := Node3D.new()
	_tree().root.add_child(world)
	return world


func _make_claw_audio(world: Node3D) -> Node:
	var audio: Node = ClawAudioScene.instantiate()
	audio.sound_played.connect(func(cue: StringName, enemy: Node, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, enemy, player, player.stream, player.pitch_scale]))
	world.add_child(audio)
	return audio


func _make_pouncer_audio(world: Node3D) -> Node:
	var audio: Node = PouncerAudioScene.instantiate()
	audio.sound_played.connect(func(cue: StringName, enemy: Node, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, enemy, player, player.stream, player.pitch_scale]))
	world.add_child(audio)
	return audio


func _spawn_claw(world: Node3D) -> JackalClaw:
	var claw: JackalClaw = ClawScene.instantiate()
	claw.ai_enabled = false
	claw.apply_gravity = false
	claw.auto_cleanup_on_death = false
	claw.position = Vector3(0.0, 0.0, 3.0)
	world.add_child(claw)
	return claw


func _spawn_pouncer(world: Node3D) -> JackalPouncer:
	var pouncer: JackalPouncer = PouncerScene.instantiate()
	pouncer.position = Vector3(0.0, 0.0, 10.0)
	world.add_child(pouncer)
	return pouncer


func _of(cue: StringName) -> Array[Array]:
	return _played.filter(func(e: Array) -> bool: return e[0] == cue)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(world: Node) -> void:
	for p: Node in _tree().get_nodes_in_group(&"attack_token_pool"):
		p.call(&"clear_all")
	world.get_parent().remove_child(world)
	world.free()
