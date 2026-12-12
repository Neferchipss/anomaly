extends RefCounted
## Rage heartbeat and the ending warning (#1172): `Events.rage_ending` and `Player/RageAudio`.

const PLAYER := preload("res://player/player.tscn")
const HeartbeatScript := preload("res://audio/player/low_health_heartbeat.gd")
const LowHealthScript := preload("res://vfx/low_health/low_health_warning.gd")
const TICK := 1.0 / 60.0

var _failed: Array[String] = []
var _world: Node3D
var _rage: Node
var _audio: Node
var _warnings: Array[float] = []
var _on_ending: Callable


func fail(msg: String) -> void:
	_failed.append(msg)


func test_ending_fires_once_with_two_seconds_left() -> void:
	if not await _setup():
		return
	var warning_s: Variant = Tune.data.get(&"rage_end_warning_s")
	if warning_s == null or not is_equal_approx(float(warning_s), 2.0):
		fail("rage_end_warning_s should be 2.0, got %s" % warning_s)
	for activation: int in 2:
		_warnings.clear()
		_activate()
		_run_rage(Tune.data.rage_duration_s + 1.0)
		if _warnings.size() != 1:
			fail("activation %d: expected 1 rage_ending, got %d" % [activation, _warnings.size()])
		elif absf(_warnings[0] - 2.0) > TICK:
			fail("rage_ending with %.3f s left, expected 2.0" % _warnings[0])
		if _rage.get("is_active"):
			fail("Rage still active after its duration")
	_done()


func test_heartbeat_loops_doubles_on_warning_and_stops_on_end() -> void:
	if not await _setup():
		return
	if _audio.call(&"is_beating"):
		fail("heartbeat on before Rage")
	_activate()
	if not _audio.call(&"is_beating") or int(_audio.get("beat_count")) != 1:
		fail("activation should start the heartbeat with a beat")
	var voice: AudioStreamPlayer = _audio.call(&"get_voice")
	if voice.stream != HeartbeatScript.build_stream():
		fail("heartbeat must reuse LowHealthHeartbeat.build_stream()")
	if voice.volume_db <= 0.0:
		fail("must be louder than the low-health beat (0 dB), got %.1f" % voice.volume_db)

	var calm: int = _count_beats(3.0)
	var low_health: float = LowHealthScript.PULSE_HZ * 3.0
	if float(calm) <= low_health:
		fail("%d beats in 3 s, not faster than low health (%.1f)" % [calm, low_health])

	_run_both(Tune.data.rage_duration_s - 3.0 - 2.0 + TICK)
	if not _audio.call(&"is_warning"):
		fail("no warning with 2 s left")
	var urgent: int = _count_beats(1.5)
	if absi(urgent - calm) > 1: # twice the speed over half the time
		fail("warning: %d beats in 1.5 s, %d in 3 s before it; expected double speed" % [urgent, calm])
	if voice.pitch_scale <= 1.0:
		fail("warning should also raise the pitch")

	_run_both(1.0)
	if _audio.call(&"is_beating") or _audio.call(&"is_warning") or voice.playing:
		fail("heartbeat still going after rage_ended")
	if _count_beats(2.0) != 0:
		fail("beats after Rage ended")

	_activate()
	if _audio.call(&"is_warning") or not is_equal_approx(voice.pitch_scale, 1.0):
		fail("a new activation must start calm")
	_done()


func test_death_stops_everything() -> void:
	if not await _setup():
		return
	_activate()
	_run_both(Tune.data.rage_duration_s - 1.0)
	Events.player_died.emit()
	var voice: AudioStreamPlayer = _audio.call(&"get_voice")
	if _audio.call(&"is_beating") or _audio.call(&"is_warning") or voice.playing:
		fail("heartbeat still going after death")
	if _count_beats(2.0) != 0:
		fail("beats after death")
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
	if _rage == null or _audio == null or not Events.has_signal(&"rage_ending"):
		fail("Player needs Rage and RageAudio, and Events needs rage_ending")
		_done()
		return false
	# the test drives both by hand
	_rage.set_physics_process(false)
	_audio.set_physics_process(false)
	_on_ending = func() -> void: _warnings.append(float(_rage.get("active_time_left")))
	Events.connect(&"rage_ending", _on_ending)
	return true


func _done() -> void:
	if _on_ending.is_valid() and Events.is_connected(&"rage_ending", _on_ending):
		Events.disconnect(&"rage_ending", _on_ending)
	_warnings.clear()
	_world.get_parent().remove_child(_world)
	_world.free()


func _activate() -> void:
	_rage.set("meter", Tune.data.rage_max)
	if not _rage.call(&"try_activate"):
		fail("could not activate Rage")


func _run_rage(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_rage.call(&"step", TICK)


func _run_both(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_rage.call(&"step", TICK)
		_audio.call(&"step", TICK)


func _count_beats(seconds: float) -> int:
	var before: int = int(_audio.get("beat_count"))
	_run_both(seconds)
	return int(_audio.get("beat_count")) - before
