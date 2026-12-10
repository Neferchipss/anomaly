extends RefCounted
## Headless tests for the low-health warning (#692): 25/35% hysteresis, `player_died` stops it,
## and `impact_feel_intensity` = 0 zeroes the vignette pulse but not the heartbeat.

const WarningScript := preload("res://vfx/low_health/low_health_warning.gd")
const SettingsScript := preload("res://ui/options/settings.gd")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _spawn() -> Node:
	var w: Node = WarningScript.new()
	w.set("auto_step", false)
	_tree().root.add_child(w)
	return w


func _drop(w: Node) -> void:
	_tree().root.remove_child(w)
	w.free()


func _run(w: Node, seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		w.call(&"step", 1.0 / 60.0)


func test_hysteresis_turns_on_at_20_stays_at_30_off_at_40() -> void:
	var w: Node = _spawn()
	Events.player_health_changed.emit(100.0, 100.0)
	_check(not w.call(&"is_on"), "on at full health")
	Events.player_health_changed.emit(20.0, 100.0)
	_check(w.call(&"is_on"), "not on at 20%")
	Events.player_health_changed.emit(30.0, 100.0)
	_check(w.call(&"is_on"), "flickered off at 30% (hysteresis)")
	Events.player_health_changed.emit(40.0, 100.0)
	_check(not w.call(&"is_on"), "still on at 40%")
	_run(w, 0.6)
	_check(float(w.call(&"get_amount")) == 0.0, "did not fade out within 0.5 s")
	_drop(w)


func test_player_died_turns_it_off() -> void:
	var w: Node = _spawn()
	Events.player_health_changed.emit(10.0, 100.0)
	_run(w, 0.3)
	_check(float(w.call(&"get_amount")) > 0.0, "vignette did not fade in")
	Events.player_died.emit()
	_check(not w.call(&"is_on"), "still on after player_died")
	_check(float(w.call(&"get_amount")) == 0.0, "vignette stayed after player_died")
	_drop(w)


func test_pulse_is_about_1_2_hz_and_heartbeat_plays() -> void:
	var w: Node = _spawn()
	Events.player_health_changed.emit(10.0, 100.0)
	_run(w, 5.0)
	var beats: int = int(w.call(&"get_heartbeat").get("play_count"))
	_check(beats >= 6 and beats <= 8, "expected ~7 beats in 5 s, got %d" % beats)
	_drop(w)


func test_impact_feel_zero_kills_pulse_but_not_heartbeat() -> void:
	var prev: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 0.0
	var w: Node = _spawn()
	Events.player_health_changed.emit(10.0, 100.0)
	var peak: float = 0.0
	for i: int in 120:
		w.call(&"step", 1.0 / 60.0)
		peak = maxf(peak, float(w.call(&"get_pulse_amplitude")))
	_check(peak == 0.0, "pulse amplitude %s with impact_feel 0" % peak)
	var hb: Node = w.call(&"get_heartbeat")
	_check(int(hb.get("play_count")) >= 1, "heartbeat silent with impact_feel 0")
	_check(is_equal_approx(float(hb.get("last_volume_db")), 0.0), "heartbeat not at SFX bus level")
	_check(String(hb.get("resolved_bus")) != "", "no bus")
	Tune.data.impact_feel_intensity = 1.0
	var w2: Node = _spawn()
	Events.player_health_changed.emit(10.0, 100.0)
	var peak2: float = 0.0
	for i: int in 120:
		w2.call(&"step", 1.0 / 60.0)
		peak2 = maxf(peak2, float(w2.call(&"get_pulse_amplitude")))
	_check(peak2 > 0.5, "pulse too weak at full impact_feel: %s" % peak2)
	Tune.data.impact_feel_intensity = prev
	_drop(w)
	_drop(w2)


func test_reduce_flashing_slows_and_softens_the_pulse() -> void:
	var settings: Variant = SettingsScript.shared()
	var prev: Variant = settings.get_value(&"reduce_flashing")
	var prev_intensity: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	settings.set_value(&"reduce_flashing", true)
	var w: Node = _spawn()
	Events.player_health_changed.emit(10.0, 100.0)
	var peak: float = 0.0
	for i: int in 300:
		w.call(&"step", 1.0 / 60.0)
		peak = maxf(peak, float(w.call(&"get_pulse_amplitude")))
	var beats: int = int(w.call(&"get_heartbeat").get("play_count"))
	_check(peak <= 0.5, "reduced pulse too strong: %s" % peak)
	_check(beats >= 5 and beats <= 6, "expected 1 Hz with reduce_flashing, got %d beats in 5 s" % beats)
	settings.set_value(&"reduce_flashing", prev)
	Tune.data.impact_feel_intensity = prev_intensity
	_drop(w)


func test_hud_mounts_exactly_one_warning_that_reacts() -> void:
	var hud: Node = (load("res://ui/hud/hud.tscn") as PackedScene).instantiate()
	_tree().root.add_child(hud)
	var found: Array[Node] = []
	for n: Node in hud.find_children("*", "CanvasLayer", true, false):
		if n.get_script() == WarningScript:
			found.append(n)
	_check(found.size() == 1, "expected exactly one LowHealthWarning in the HUD, got %d" % found.size())
	if found.size() == 1:
		found[0].set("auto_step", false)
		Events.player_health_changed.emit(10.0, 100.0)
		_check(bool(found[0].call(&"is_on")), "HUD warning did not react to player_health_changed")
		Events.player_health_changed.emit(100.0, 100.0)
	_tree().root.remove_child(hud)
	hud.free()
