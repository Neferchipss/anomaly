extends RefCounted
## Headless tests for the Scrap Kite's sounds (#398): recorded takes, the circling loop (starts on
## spawn, stops on death), the ratchet on the tell tick, the throw whoosh and impact, the clang of a
## parried harpoon, and the core break and crash.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const KiteScript := preload("res://enemies/scrap_kite/scrap_kite.gd")
const AudioScript := preload("res://audio/scrap_kite_audio.gd")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []
## [cue, player, physics frame]
var _played: Array[Array] = []


class DummyTarget:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


class DummyParry:
	extends Node

	func receive_attack(attack: Node, _target: Node, _from: Vector3) -> void:
		attack.parried.emit(self)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_levels_keep_their_order() -> void:
	_check(Tune.data.scrap_kite_audio_clang_db > Tune.data.scrap_kite_audio_impact_db + 2.0, "the clang must be louder than the impact")
	_check(Tune.data.scrap_kite_audio_tell_db >= Tune.data.scrap_kite_audio_throw_db, "the tell is the loudest Kite warning")


## A creak that carries: from 12 m below the Kite's sound must still be near its own level and the
## player must not cut it off before that distance.
func test_circling_loop_reaches_twelve_metres() -> void:
	var unit: float = Tune.data.scrap_kite_audio_unit_size_m
	# inverse-distance falloff: -20 log10(d / unit) past `unit`
	var at_12_m: float = Tune.data.scrap_kite_audio_circle_db - 20.0 * log(maxf(12.0 / unit, 1.0)) / log(10.0)
	_check(at_12_m > -20.0, "the loop would be %.1f dB at 12 m" % at_12_m)
	_check(Tune.data.scrap_kite_audio_max_distance_m >= 30.0, "the loop must carry past 30 m")


func test_loop_starts_on_spawn_and_stops_on_death() -> void:
	var root := _make_arena()
	var kite := _spawn(root, Vector3(0.0, 8.0, 0.0))
	var audio: AudioScript = kite.get_node(^"%ScrapKiteAudio")
	await _frames(2)
	var loop: AudioStreamPlayer3D = audio.get_player(&"circle")
	_check(audio.is_circling() and loop.playing, "the loop must play from spawn")
	var stream := loop.stream as AudioStreamOggVorbis
	_check(stream != null and stream.loop, "the loop must loop")
	_check(String(loop.bus).to_lower() == "sfx", "loop not on the SFX bus")
	_check(loop.max_distance >= 30.0 and loop.unit_size >= 6.0, "loop must be audible from far")
	kite.apply_damage(500.0, null, false) # body kill: the Kite starts to fall
	await _frames(3)
	_check(not audio.is_circling() and not loop.playing, "the loop must stop when the Kite is shot down")
	_cleanup(root)

	# two Kites don't creak in step
	root = _make_arena()
	var a := _spawn(root, Vector3(0.0, 8.0, 0.0))
	var b := _spawn(root, Vector3(4.0, 8.0, 0.0))
	await _frames(2)
	var pa: AudioStreamPlayer3D = a.get_node(^"%ScrapKiteAudio").get_player(&"circle")
	var pb: AudioStreamPlayer3D = b.get_node(^"%ScrapKiteAudio").get_player(&"circle")
	_check(not is_equal_approx(pa.pitch_scale, pb.pitch_scale), "Kites should differ in pitch")
	_cleanup(root)


func test_ratchet_starts_on_the_tell_tick_and_stops_at_the_throw() -> void:
	var root := _make_arena()
	var target := DummyTarget.new()
	root.add_child(target)
	var kite := _spawn(root, Vector3(0.0, 8.0, -12.0), true)
	var audio: AudioScript = _watch(kite)
	kite.set_target(target)
	await _frames(2)
	var tell_frame := [-1]
	var throw_frame := [-1]
	kite.tell_started.connect(func(_d: float) -> void: tell_frame[0] = Engine.get_physics_frames())
	kite.harpoon_thrown.connect(func(_h: Node3D) -> void: throw_frame[0] = Engine.get_physics_frames())
	_check(kite.start_harpoon(), "harpoon did not start")
	_check(audio.is_ticking(), "the ratchet must be running")
	var tells: Array[Array] = _of(&"tell")
	_check(tells.size() == 1 and tells[0][2] == tell_frame[0], "ratchet must start on the tell's frame")
	var tell_player: AudioStreamPlayer3D = audio.get_player(&"tell")
	_check(tell_player.stream == audio.get_stream(&"tell"), "wrong stream for the tell")
	var tell_s: float = Tune.data.kite_stop_s + Tune.data.kite_windup_s
	var fitted: float = tell_player.stream.get_length() / (tell_player.pitch_scale / audio_pitch(audio, tell_player))
	_check(absf(fitted - tell_s) < 0.15, "the ratchet lasts %.2f s, the tell %.2f s" % [fitted, tell_s])
	for _i: int in 90:
		await _frames(1)
		if throw_frame[0] >= 0:
			break
	_check(not audio.is_ticking(), "the ratchet must end when the harpoon leaves")
	_check(_of(&"throw").size() == 1, "the throw must whoosh once")
	var whoosh: AudioStreamPlayer3D = _of(&"throw")[0][1]
	_check(whoosh.get_parent() == kite.harpoon, "the whoosh must ride on the harpoon")
	_check(_of(&"tell")[0][1] != _of(&"throw")[0][1] and audio.get_stream(&"tell") != audio.get_stream(&"throw"),
		"tell and throw must be different sounds")
	_cleanup(root)


func test_harpoon_impact_plays_a_thud() -> void:
	var root := _make_arena()
	var target := DummyTarget.new()
	root.add_child(target)
	var kite := _spawn(root, Vector3(0.0, 8.0, -12.0), true)
	_watch(kite)
	kite.set_target(target)
	await _frames(2)
	kite.start_harpoon()
	for _i: int in 240:
		await _frames(1)
		if not _of(&"impact").is_empty():
			break
	_check(_of(&"impact").size() == 1, "an unparried harpoon must thud once, got %d" % _of(&"impact").size())
	_check(_of(&"clang").is_empty(), "no clang without a parry")
	_cleanup(root)


func test_parried_harpoon_clangs_into_the_core_then_the_core_breaks_and_crashes() -> void:
	var root := _make_arena()
	var target := DummyTarget.new()
	var abilities := Node.new()
	abilities.name = "Abilities"
	var parry := DummyParry.new()
	parry.name = "Parry"
	abilities.add_child(parry)
	target.add_child(abilities)
	root.add_child(target)
	var kite := _spawn(root, Vector3(0.0, 8.0, -12.0), true)
	var audio: AudioScript = _watch(kite)
	kite.set_target(target)
	await _frames(2)
	kite.start_harpoon()
	for _i: int in 600:
		await _frames(1)
		if not _of(&"crash").is_empty():
			break
	_check(_of(&"return").size() == 1, "the parried harpoon must whoosh back once")
	_check(_of(&"clang").size() == 1, "the reflected harpoon must clang once, got %d" % _of(&"clang").size())
	_check(_of(&"impact").is_empty(), "a parried harpoon does not thud into the player")
	_check(_of(&"core_break").size() == 1, "the core must break once")
	_check(_of(&"crash").size() == 1, "the crash must play once")
	_check(not audio.is_circling(), "no creak while falling")
	var names: Array = _played.map(func(e: Array) -> StringName: return e[0])
	var order: Array = names.filter(func(c: StringName) -> bool: return c != &"circle")
	_check(order == [&"tell", &"throw", &"return", &"clang", &"core_break", &"crash"] \
		or order == [&"tell", &"throw", &"return", &"core_break", &"clang", &"crash"], "got %s" % [order])
	var crash_player: AudioStreamPlayer3D = audio.get_player(&"crash")
	_check(crash_player.volume_db > Tune.data.scrap_kite_audio_crash_soft_db + 3.0, "a core crash is the louder crash")
	_cleanup(root)


func test_body_kill_crash_is_quieter() -> void:
	var root := _make_arena()
	var kite := _spawn(root, Vector3(0.0, 8.0, 0.0))
	var audio: AudioScript = _watch(kite)
	await _frames(2)
	kite.apply_damage(500.0, null, false)
	for _i: int in 400:
		await _frames(1)
		if not _of(&"crash").is_empty():
			break
	_check(_of(&"crash").size() == 1, "a body-kill must still crash")
	_check(_of(&"core_break").is_empty(), "no core break when the core is intact")
	_check(audio.get_player(&"crash").volume_db < Tune.data.scrap_kite_audio_crash_db - 4.0, "body-kill crash should be softer")
	_cleanup(root)


## The Kite's pitch spread isn't exposed; infer the base pitch from the circling loop (no stretch).
func audio_pitch(audio: AudioScript, _player: AudioStreamPlayer3D) -> float:
	return audio.get_player(&"circle").pitch_scale


func _watch(kite: KiteScript) -> AudioScript:
	var audio: AudioScript = kite.get_node(^"%ScrapKiteAudio")
	audio.sound_played.connect(func(cue: StringName, player: AudioStreamPlayer3D) -> void:
		_played.append([cue, player, Engine.get_physics_frames()]))
	return audio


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
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	_tree().root.add_child(root)
	return root


## `ai` runs the state machine (needed for the tell to count down and throw); the cooldown is
## parked so only `start_harpoon()` ever throws.
func _spawn(root: Node3D, at: Vector3, ai: bool = false) -> KiteScript:
	var kite: KiteScript = KiteScene.instantiate()
	kite.ai_enabled = ai
	kite.position = at
	root.add_child(kite)
	if ai:
		kite.set("_cooldown_left", 1000.0)
	return kite


func _frames(count: int) -> void:
	for _i: int in count:
		await _tree().physics_frame


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cleanup(root: Node) -> void:
	for pool: Node in _tree().get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")
	root.get_parent().remove_child(root)
	root.free()
