extends RefCounted
## The Rage ending signal (#1172): `Events.rage_ending` goes out once, 2 s before Rage ends.
## The cue it plays (no heartbeat, no stinger) is checked in `test_rage_warning.gd` (#1293).

const PLAYER := preload("res://player/player.tscn")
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
