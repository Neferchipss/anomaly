extends RefCounted
## #1293, DESIGN → Decided 2026-12-11, "Rage audio": no stinger and no heartbeat. The "2 s left"
## warning replays the existing Rage cue (`sfx_combat_hit_weakpoint_rage_01.ogg`) once, pitched down (about 0.7x).
## An 8 s Rage: nothing plays from RageAudio at the start, the warning plays once at t = 6 s, and a
## death or the end of Rage cuts it off.

const PLAYER := preload("res://player/player.tscn")
const CUE := preload("res://audio/sfx/combat/sfx_combat_hit_weakpoint_rage_01.ogg")
const TICK := 1.0 / 60.0

var _failed: Array[String] = []
var _world: Node3D
var _rage: Node
var _audio: Node
var _voice: AudioStreamPlayer
var _plays: Array[float] = [] # Rage time (s since activation) of every warning play
var _clock_s: float = 0.0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_one_pitched_down_cue_two_seconds_before_the_end() -> void:
	if not await _setup():
		return
	if not is_equal_approx(Tune.data.rage_duration_s, 8.0):
		fail("rage_duration_s should be 8, got %s" % Tune.data.rage_duration_s)
	_activate()
	if int(_audio.get("play_count")) != 0 or _voice.playing:
		fail("RageAudio played at the start of Rage: no stinger allowed")
	_run(Tune.data.rage_duration_s + 1.0)
	if _plays.size() != 1:
		fail("expected exactly 1 warning in an 8 s Rage, got %d at %s" % [_plays.size(), _plays])
	elif absf(_plays[0] - (Tune.data.rage_duration_s - 2.0)) > TICK * 1.5:
		fail("warning at t = %.3f s, expected %.1f" % [_plays[0], Tune.data.rage_duration_s - 2.0])
	if _voice.stream != CUE:
		fail("the warning must reuse sfx_combat_hit_weakpoint_rage_01.ogg, got %s" % _voice.stream)
	if absf(_voice.pitch_scale - 0.7) > 0.051:
		fail("warning pitch %.2f, expected about 0.7" % _voice.pitch_scale)
	if _voice.playing:
		fail("warning still playing after Rage ended")
	_done()


func test_no_heartbeat_or_stinger_nodes() -> void:
	if not await _setup():
		return
	for node: Node in _audio.get_children():
		if node is AudioStreamPlayer and node != _voice:
			fail("RageAudio has a second player %s: only the warning voice is allowed" % node.name)
	for property: String in ["rage_audio_beat_interval_s"]:
		if Tune.data.get(property) != null:
			fail("tuning still has the heartbeat value %s" % property)
	if _audio.has_method(&"is_beating"):
		fail("RageAudio still has a heartbeat (is_beating)")
	_done()


func test_death_cuts_the_warning() -> void:
	if not await _setup():
		return
	_activate()
	_run(Tune.data.rage_duration_s - 1.5)
	if _plays.size() != 1:
		fail("expected the warning before the death, got %d" % _plays.size())
	Events.player_died.emit()
	if _voice.playing:
		fail("warning still playing after death")
	_done()


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	tree.root.add_child(_world)
	var player: Node = PLAYER.instantiate()
	_world.add_child(player)
	await tree.process_frame
	_rage = player.get_node_or_null(^"Rage")
	_audio = player.get_node_or_null(^"RageAudio")
	if _rage == null or _audio == null or not _audio.has_method(&"get_voice") or not (&"play_count" in _audio):
		fail("Player needs Rage and RageAudio with get_voice() and play_count")
		_done()
		return false
	_voice = _audio.call(&"get_voice")
	_rage.set_physics_process(false) # the test drives Rage by hand
	_plays.clear()
	_clock_s = 0.0
	return true


func _done() -> void:
	if _world != null and _world.get_parent() != null:
		_world.get_parent().remove_child(_world)
	if _world != null:
		_world.free()
	_world = null


func _activate() -> void:
	_rage.set("meter", Tune.data.rage_max)
	if not _rage.call(&"try_activate"):
		fail("could not activate Rage")
	_clock_s = 0.0


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		var before: int = int(_audio.get("play_count"))
		_rage.call(&"step", TICK)
		_clock_s += TICK
		if int(_audio.get("play_count")) > before:
			_plays.append(_clock_s)
