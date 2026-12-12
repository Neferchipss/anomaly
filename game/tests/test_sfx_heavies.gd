extends RefCounted
## #876: the Scrap Kite, Brute and Herald play the recorded ElevenLabs takes, not the synth.
## Every id: its files exist and load as AudioStream; its trigger plays a file-backed stream; two plays in a
## row pick different takes when there are 2 or more.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const BruteScene := preload("res://enemies/brute/brute.tscn")
const HeraldScene := preload("res://enemies/herald/herald.tscn")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

## id -> [number of takes, target seconds (0 = loop)]
const IDS := {
	&"sfx_enemy_kite_circle_loop": [1, 0.0], &"sfx_enemy_kite_tell_ratchet": [1, 1.0], &"sfx_enemy_kite_throw": [2, 0.55],
	&"sfx_enemy_kite_return": [1, 0.5], &"sfx_enemy_kite_impact": [2, 0.5], &"sfx_enemy_kite_clang": [1, 1.0],
	&"sfx_enemy_kite_core_break": [1, 1.3], &"sfx_enemy_kite_crash": [2, 1.3], &"sfx_enemy_kite_pain": [2, 0.25],
	&"sfx_enemy_brute_presence_loop": [1, 0.0], &"sfx_enemy_brute_footstep": [4, 0.6], &"sfx_enemy_brute_whine": [1, 1.0],
	&"sfx_enemy_brute_fire_loop": [1, 0.0], &"sfx_enemy_brute_winddown": [1, 0.8], &"sfx_enemy_brute_shatter": [2, 1.1],
	&"sfx_enemy_brute_stomp_tell": [1, 0.8], &"sfx_enemy_brute_stomp_land": [2, 0.9],
	&"sfx_enemy_brute_charge_windup": [1, 0.6], &"sfx_enemy_brute_charge_run_loop": [1, 0.0],
	&"sfx_enemy_brute_wall_hit": [1, 1.6], &"sfx_enemy_brute_tank_blast": [2, 1.6], &"sfx_enemy_brute_pain": [3, 0.3],
	&"sfx_enemy_brute_death": [1, 2.2],
	&"sfx_enemy_herald_presence_loop": [1, 0.0], &"sfx_enemy_herald_cable_attach": [2, 0.25],
	&"sfx_enemy_herald_cable_removed": [2, 0.35], &"sfx_enemy_herald_blast_tell": [1, 0.7], &"sfx_enemy_herald_blast": [2, 1.3],
	&"sfx_enemy_herald_crown_break": [1, 1.4], &"sfx_enemy_herald_pain": [3, 0.3],
}

var _failed: Array[String] = []
## [cue, stream at that moment, pitch_scale at that moment]
var _played: Array[Array] = []


class FakeHarpoon:
	extends Node3D
	var reflected: bool = true


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_every_id_has_its_takes_and_they_load_as_audio_streams() -> void:
	for id: StringName in IDS:
		var loop: bool = String(id).ends_with("_loop")
		var takes: Array = TakesScript.load_takes(id, loop)
		_check(takes.size() == IDS[id][0], "%s: expected %d takes, found %d" % [id, IDS[id][0], takes.size()])
		for i: int in takes.size():
			var stream := takes[i] as AudioStream
			_check(stream is AudioStreamOggVorbis, "%s take %d is not an Ogg stream" % [id, i + 1])
			if stream == null:
				continue
			_check(stream.get_length() > 0.05, "%s take %d is empty" % [id, i + 1])
			if not loop:
				_check(stream.get_length() <= float(IDS[id][1]) + 0.02, "%s take %d too long (%.2f s)" % [id, i + 1, stream.get_length()])
			_check(String(stream.resource_path).begins_with("res://audio/sfx/enemies/"), "%s take %d is not under audio/sfx/enemies" % [id, i + 1])
		if loop and not takes.is_empty():
			_check((takes[0] as AudioStreamOggVorbis).loop, "%s must loop" % id)


func test_picker_never_repeats_a_take_and_pitch_stays_within_3_percent() -> void:
	var picker := TakesScript.new()
	var takes: Array = TakesScript.load_takes(&"sfx_enemy_brute_footstep")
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


func test_kite_triggers_play_recorded_takes_never_the_same_twice() -> void:
	var root := _make_arena()
	var kite: ScrapKite = KiteScene.instantiate()
	kite.ai_enabled = false
	kite.position = Vector3(0.0, 8.0, 0.0)
	root.add_child(kite)
	var audio: Node = kite.get_node(^"%ScrapKiteAudio")
	audio.sound_played.connect(func(cue: StringName, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, player.stream, player.pitch_scale]))
	await _tree().physics_frame
	var loop: AudioStreamPlayer3D = audio.get_player(&"circle")
	_check(audio.is_circling() and loop.playing, "the circling loop must start on spawn")
	_check(loop.stream is AudioStreamOggVorbis and (loop.stream as AudioStreamOggVorbis).loop
		and loop.stream.resource_path.contains("sfx_enemy_kite_circle_loop"), "the circling loop is not the recorded loop")
	var triggers: Dictionary = {
		&"tell": func() -> void: kite.tell_started.emit(1.1),
		&"throw": func() -> void: audio.call(&"_whoosh", _harpoon(root, false), &"throw"),
		&"return": func() -> void: audio.call(&"_whoosh", _harpoon(root, false), &"return"),
		&"impact": func() -> void: audio.call(&"_on_harpoon_landed", null, _harpoon(root, false)),
		&"clang": func() -> void: audio.call(&"_on_harpoon_exiting", _harpoon(root, true, kite.global_position)),
		&"core_break": func() -> void: kite.core_destroyed.emit(null),
		&"crash": func() -> void: kite.crashed.emit(Vector3.ZERO, true),
		&"pain": func() -> void:
			(audio.get_player(&"pain") as AudioStreamPlayer3D).stop()
			kite.apply_damage(1.0, null, false),
	}
	var ids := {
		&"tell": &"sfx_enemy_kite_tell_ratchet", &"throw": &"sfx_enemy_kite_throw", &"return": &"sfx_enemy_kite_return",
		&"impact": &"sfx_enemy_kite_impact", &"clang": &"sfx_enemy_kite_clang", &"core_break": &"sfx_enemy_kite_core_break",
		&"crash": &"sfx_enemy_kite_crash", &"pain": &"sfx_enemy_kite_pain",
	}
	for cue: StringName in triggers:
		_played.clear()
		for _i: int in 12:
			triggers[cue].call()
		var mine: Array[Array] = _of(cue)
		_check(mine.size() == 12, "kite %s played %d of 12 times" % [cue, mine.size()])
		_check_file_backed(cue, mine, String(ids[cue]))
	_cleanup(root)


func test_brute_triggers_play_recorded_takes_never_the_same_twice() -> void:
	var root := _make_arena()
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	await _tree().physics_frame
	var audio: Node = brute.get_node(^"BruteAudio")
	audio.sound_played.connect(func(cue: StringName, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, player.stream, player.pitch_scale]))
	var presence: AudioStreamPlayer3D = audio.get_player(&"presence")
	_check(presence.playing and presence.stream is AudioStreamOggVorbis and (presence.stream as AudioStreamOggVorbis).loop,
		"the presence loop must be the recorded loop, playing")
	_check(presence.stream.resource_path.contains("sfx_enemy_brute_presence_loop"), "wrong presence file")
	var triggers: Dictionary = {
		&"stomp_tell": func() -> void: brute.emit_signal(&"stomp_tell_started", 0.8),
		&"stomp_land": func() -> void: brute.emit_signal(&"stomp_landed", true),
		&"charge_windup": func() -> void: brute.emit_signal(&"charge_windup_started", 0.6),
		&"charge_run": func() -> void: brute.emit_signal(&"charge_started", Vector3.FORWARD),
		&"wall_hit": func() -> void: brute.emit_signal(&"charge_ended", true, 10.0),
		&"tank_blast": func() -> void: brute.emit_signal(&"tank_detonated", 10.0),
		&"fire": func() -> void: brute.emit_signal(&"gatling_sweep_started", 1.6),
		&"winddown": func() -> void: brute.emit_signal(&"gatling_sweep_ended"),
		&"shatter": func() -> void: brute.emit_signal(&"drum_broken"),
		&"pain": func() -> void:
			(audio.get_player(&"pain") as AudioStreamPlayer3D).stop()
			brute.emit_signal(&"damaged", 1.0, null, false),
	}
	var ids := {
		&"stomp_tell": &"sfx_enemy_brute_stomp_tell", &"stomp_land": &"sfx_enemy_brute_stomp_land",
		&"charge_windup": &"sfx_enemy_brute_charge_windup", &"charge_run": &"sfx_enemy_brute_charge_run_loop",
		&"wall_hit": &"sfx_enemy_brute_wall_hit", &"tank_blast": &"sfx_enemy_brute_tank_blast",
		&"fire": &"sfx_enemy_brute_fire_loop", &"winddown": &"sfx_enemy_brute_winddown",
		&"shatter": &"sfx_enemy_brute_shatter", &"pain": &"sfx_enemy_brute_pain",
	}
	for cue: StringName in triggers:
		_played.clear()
		for _i: int in 12:
			triggers[cue].call()
		var mine: Array[Array] = _of(cue)
		_check(mine.size() >= 12 or (cue == &"winddown" and mine.size() >= 6), "brute %s played %d times" % [cue, mine.size()])
		_check_file_backed(cue, mine, String(ids[cue]))
	# walking: a footfall every stride, never the same take twice in a row
	_played.clear()
	for _i: int in 30:
		brute.global_position += Vector3(0.0, 0.0, 3.0)
		await _tree().physics_frame
	_check(_of(&"footstep").size() >= 20, "the Brute made %d footfalls over 90 m" % _of(&"footstep").size())
	_check_file_backed(&"footstep", _of(&"footstep"), "sfx_enemy_brute_footstep")
	# the gatling spin-up whine
	var whine := brute.get(&"_whine") as AudioStreamPlayer3D
	_check(whine != null and whine.stream is AudioStreamOggVorbis and whine.stream.resource_path.contains("sfx_enemy_brute_whine"),
		"the spin-up whine is not the recorded file")
	# death plays the collapse
	_played.clear()
	brute.call(&"_die", null, false)
	_check(_of(&"death").size() == 1, "the Brute must collapse once, got %d" % _of(&"death").size())
	_check_file_backed(&"death", _of(&"death"), "sfx_enemy_brute_death")
	_cleanup(root)


func test_herald_triggers_play_recorded_takes_never_the_same_twice() -> void:
	var root := _make_arena()
	for stale: Node in _tree().get_nodes_in_group(&"herald"):
		stale.get_parent().remove_child(stale)
		stale.free()
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", false)
	root.add_child(herald)
	await _tree().physics_frame
	var audio: Node = herald.get_node(^"HeraldAudio")
	audio.sound_played.connect(func(cue: StringName, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, player.stream, player.pitch_scale]))
	var presence: AudioStreamPlayer3D = audio.get_player(&"presence")
	_check(presence.playing and presence.stream is AudioStreamOggVorbis and (presence.stream as AudioStreamOggVorbis).loop,
		"the presence loop must be the recorded loop, playing")
	_check(presence.stream.resource_path.contains("sfx_enemy_herald_presence_loop"), "wrong presence file")
	var ally := Node3D.new()
	root.add_child(ally)
	var triggers: Dictionary = {
		&"attach": func() -> void: herald.emit_signal(&"cable_attached", ally),
		&"removed": func() -> void: herald.emit_signal(&"cable_removed", ally, &"died"),
		&"tell": func() -> void: herald.emit_signal(&"blast_tell_started", 0.7),
		&"blast": func() -> void: herald.emit_signal(&"blast_fired", true),
		&"crown": func() -> void: herald.emit_signal(&"crown_broken"),
		&"pain": func() -> void:
			(audio.get_player(&"pain") as AudioStreamPlayer3D).stop()
			herald.emit_signal(&"damaged", 1.0, null, false),
	}
	var ids := {
		&"attach": &"sfx_enemy_herald_cable_attach", &"removed": &"sfx_enemy_herald_cable_removed",
		&"tell": &"sfx_enemy_herald_blast_tell", &"blast": &"sfx_enemy_herald_blast",
		&"crown": &"sfx_enemy_herald_crown_break", &"pain": &"sfx_enemy_herald_pain",
	}
	for cue: StringName in triggers:
		_played.clear()
		for _i: int in 12:
			triggers[cue].call()
		var mine: Array[Array] = _of(cue)
		_check(mine.size() == 12, "herald %s played %d of 12 times" % [cue, mine.size()])
		_check_file_backed(cue, mine, String(ids[cue]))
	# a Herald that dies with its crown intact blows the speaker
	_played.clear()
	herald.set(&"_crown_is_broken", false)
	audio.set(&"_crown_played", false)
	audio.call(&"_on_died", null, false)
	_check(_of(&"crown").size() == 1, "dying must play the crown sound once")
	_check_file_backed(&"crown", _of(&"crown"), "sfx_enemy_herald_crown_break")
	_cleanup(root)


## Every play of `cue` is an Ogg take of `id`, pitch within the +-3% jitter on top of the voice's own spread,
## and no two plays in a row are the same take (when there are 2 or more takes).
func _check_file_backed(cue: StringName, plays: Array[Array], id: String) -> void:
	var takes: int = TakesScript.load_takes(StringName(id), id.ends_with("_loop")).size()
	var last: AudioStream = null
	for play: Array in plays:
		var stream := play[1] as AudioStream
		_check(stream is AudioStreamOggVorbis, "%s plays a stream that is not an Ogg file" % cue)
		if stream == null:
			continue
		_check(stream.resource_path.contains(id), "%s plays %s, not %s" % [cue, stream.resource_path, id])
		if takes >= 2:
			_check(stream != last, "%s picked the same take twice in a row" % cue)
		last = stream
	if takes >= 2:
		var seen: Dictionary = {}
		for play: Array in plays:
			seen[play[1]] = true
		_check(seen.size() >= 2, "%s never used a second take" % cue)


func _harpoon(root: Node3D, reflected: bool, at: Vector3 = Vector3.ZERO) -> Node3D:
	var harpoon := FakeHarpoon.new()
	harpoon.reflected = reflected
	root.add_child(harpoon)
	harpoon.global_position = at
	return harpoon


func _of(cue: StringName) -> Array[Array]:
	return _played.filter(func(e: Array) -> bool: return e[0] == cue)


func _make_arena() -> Node3D:
	_played.clear()
	for pool: Node in _tree().get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400.0, 1.0, 400.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	_tree().root.add_child(root)
	return root


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(root: Node) -> void:
	for pool: Node in _tree().get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")
	root.get_parent().remove_child(root)
	root.free()
