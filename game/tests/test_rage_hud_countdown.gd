extends RefCounted
## #741: the Rage bar drains over the 8 s of Rage, flashes in the last 2 s, shows whether the
## Rage shot and Burst are still loaded. The weapon audio plays no riff tick of its own: the one 2 s
## warning is `Player/RageAudio` (#1293, DESIGN → Rage audio; `test_rage_warning.gd`).

const PLAYER := preload("res://player/player.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const WEAPON_AUDIO := preload("res://audio/weapons/weapon_audio.tscn")
const STEP := 0.1

var _failed: Array[String] = []
var _world: Node3D
var _rage: Node
var _hud: Node
var _bar: Node
var _warnings: int = 0
var _on_warning: Callable


func fail(msg: String) -> void:
	_failed.append(msg)


func test_bar_drains_linearly_and_warns_once_at_2s() -> void:
	if not await _setup():
		return
	_activate()
	if absf(float(_bar.call("get_rage")) - 100.0) > 0.01:
		fail("bar should start at 100, got %s" % _bar.call("get_rage"))
	_run(4.0)
	var at4: float = float(_bar.call("get_rage"))
	if absf(at4 - 50.0) > 2.0:
		fail("bar at 4 s of 8 s should be about 50, got %.2f" % at4)
	if bool(_bar.call("is_ending")) or _warnings != 0:
		fail("no warning before the last 2 s")
	_run(2.0)
	var at6: float = float(_bar.call("get_rage"))
	if absf(at6 - 25.0) > 2.0:
		fail("bar at 6 s of 8 s should be about 25, got %.2f" % at6)
	if _warnings != 1 or not bool(_bar.call("is_ending")):
		fail("rage_ending_soon should have fired once and the bar be flashing (fired %d)" % _warnings)
	_run(3.0)
	if _warnings != 1:
		fail("rage_ending_soon fired %d times, expected 1" % _warnings)
	if bool(_bar.call("is_ending")) or bool(_bar.call("is_active")):
		fail("bar should leave active/ending state when Rage ends")
	_done()


func test_flash_is_four_hertz_in_the_last_two_seconds() -> void:
	if not await _setup():
		return
	_activate()
	_run(6.0)
	var changes: int = 0
	var last: float = float(_bar.call("get_flash_amount"))
	for i: int in 120:
		_bar.call("_process", 1.0 / 60.0)
		var now: float = float(_bar.call("get_flash_amount"))
		if (now >= 0.5) != (last >= 0.5):
			changes += 1
		last = now
	# 2 s at 4 Hz = 8 cycles = ~16 edges
	if changes < 14 or changes > 18:
		fail("expected about 16 flash edges in 2 s (4 Hz), got %d" % changes)
	_done()


func test_shot_and_burst_icons() -> void:
	if not await _setup():
		return
	_activate()
	if not bool(_bar.call("is_shot_lit")) or not bool(_bar.call("is_burst_lit")):
		fail("both icons should be lit at Rage start")
	Events.rage_shot_spent.emit()
	if bool(_bar.call("is_shot_lit")) or not bool(_bar.call("is_burst_lit")):
		fail("rage_shot_spent should grey only SHOT")
	Events.rage_burst_spent.emit()
	if bool(_bar.call("is_burst_lit")):
		fail("rage_burst_spent should grey BURST")
	_run(9.0)
	_activate()
	if not bool(_bar.call("is_shot_lit")) or not bool(_bar.call("is_burst_lit")):
		fail("both icons should be lit again at the next Rage start")
	_done()


func test_weapon_audio_plays_no_tick_of_its_own_in_last_two_seconds() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = WEAPON_AUDIO.instantiate()
	tree.root.add_child(audio)
	Events.rage_ending_soon.emit()
	for i: int in 20:
		await tree.process_frame
	if audio.find_child("RageTickPlayer", true, false) != null:
		fail("weapon audio still builds a Rage tick player; the only warning is RageAudio (#1293)")
	if audio.call("get_last_cue") == &"rage_tick":
		fail("weapon audio played a rage_tick; the only warning is RageAudio (#1293)")
	tree.root.remove_child(audio)
	audio.free()


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	tree.root.add_child(_world)
	var player: Node = PLAYER.instantiate()
	_world.add_child(player)
	_hud = HUD.instantiate()
	tree.root.add_child(_hud)
	await tree.process_frame
	_rage = player.get_node_or_null(^"Rage")
	_bar = _hud.get_node_or_null(^"%RageBar")
	if _rage == null or _bar == null:
		fail("Player needs Rage and the HUD a RageBar")
		_done()
		return false
	_rage.set_physics_process(false)
	_warnings = 0
	_on_warning = func() -> void: _warnings += 1
	Events.rage_ending_soon.connect(_on_warning)
	return true


func _activate() -> void:
	_rage.set("meter", Tune.data.rage_max)
	Events.rage_changed.emit(Tune.data.rage_max)
	if not _rage.call(&"try_activate"):
		fail("could not activate Rage")


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_rage.call(&"step", STEP)
		_bar.call("_process", STEP)


func _done() -> void:
	if _on_warning.is_valid() and Events.rage_ending_soon.is_connected(_on_warning):
		Events.rage_ending_soon.disconnect(_on_warning)
	_hud.get_parent().remove_child(_hud)
	_hud.free()
	_world.get_parent().remove_child(_world)
	_world.free()
