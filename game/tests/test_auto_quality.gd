extends RefCounted
## #2140: quality picks itself on the first launch and render scale steps down when frames stay slow.
## Every time here is a fake clock: milliseconds handed in by the test.

const SettingsScript := preload("res://ui/options/settings.gd")
const PickScript := preload("res://ui/options/quality_pick.gd")
const WatchScript := preload("res://ui/options/render_scale_watch.gd")
const ProbeScript := preload("res://ui/options/quality_probe.gd")
const TEST_PATH := "user://settings_auto_quality_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _fresh() -> SettingsScript:
	DirAccess.remove_absolute(TEST_PATH)
	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	return s


func _reload() -> SettingsScript:
	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	return s


func _done(s: SettingsScript) -> void:
	s.reset_section("video")
	DirAccess.remove_absolute(TEST_PATH)


## Runs a whole probe at a constant frame time per preset, on a fake clock.
func _probe(high_ms: float, low_ms: float) -> PickScript:
	var pick := PickScript.new()
	var now: float = 0.0
	while not pick.done:
		var ms: float = high_ms if pick.preset == "high" else low_ms
		now += maxf(ms, 1.0)
		pick.feed(ms, now)
	return pick


func test_picks_the_highest_preset_with_a_quarter_margin() -> void:
	# 60 fps with 25 % to spare is 12.5 ms.
	for case: Array in [[8.0, 6.0, "high"], [12.5, 8.0, "high"], [13.0, 9.0, "low"], [40.0, 30.0, "low"]]:
		var got: String = _probe(case[0], case[1]).choice
		if got != case[2]:
			fail("high %s ms / low %s ms: want %s, got '%s'" % [case[0], case[1], case[2], got])


func test_probe_ends_within_its_budget() -> void:
	for ms: float in [2.0, 16.0, 90.0, 400.0]:
		var pick := PickScript.new()
		var now: float = 0.0
		while not pick.done and now < 5000.0:
			now += ms
			pick.feed(ms, now)
		if now >= 1500.0 + ms:
			fail("%s ms frames: probe ran %s ms" % [ms, now])


func test_probe_without_timings_chooses_nothing() -> void:
	var pick: PickScript = _probe(0.0, 0.0)
	if pick.choice != "":
		fail("no GPU timings must leave the default, got '%s'" % pick.choice)


func test_first_launch_applies_and_remembers_the_choice() -> void:
	var s: SettingsScript = _fresh()
	if not s.first_run:
		fail("no file must read as the first launch")
	if not s.set_auto(&"quality", _probe(20.0, 9.0).choice):
		fail("auto choice refused on a fresh install")
	var b: SettingsScript = _reload()
	if b.first_run or b.get_value(&"quality") != "low":
		fail("second launch: first_run %s, quality %s" % [b.first_run, b.get_value(&"quality")])
	if b.is_manual(&"quality"):
		fail("an auto choice must not count as chosen by hand")
	_done(b)


func test_manual_choice_wins_over_the_probe() -> void:
	var s: SettingsScript = _fresh()
	s.set_value(&"quality", "high")
	if s.set_auto(&"quality", "low") or s.get_value(&"quality") != "high":
		fail("the probe overruled a hand-picked preset")
	var b: SettingsScript = _reload()
	if not b.is_manual(&"quality") or b.set_auto(&"quality", "low"):
		fail("the hand-picked preset was forgotten after a restart")
	_done(b)


## Feeds `seconds` of frames `ms` long and returns the render scale after them.
func _run(watch: WatchScript, s: SettingsScript, seconds: float, ms: float, blocked: bool = false) -> int:
	for i: int in range(roundi(seconds * 1000.0 / ms)):
		watch.tick(ms / 1000.0, blocked, s)
	return int(s.get_value(&"render_scale"))


func test_steps_down_after_four_slow_seconds_in_a_row() -> void:
	var s: SettingsScript = _fresh()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var watch := WatchScript.new()
	var changed: Array[StringName] = []
	s.settings_changed.connect(func(key: StringName) -> void: changed.append(key))
	if _run(watch, s, 3.9, 25.0) != 100:
		fail("stepped down before 4 s")
	if _run(watch, s, 0.2, 25.0) != 90:
		fail("no step after 4 s over 20 ms: %s" % s.get_value(&"render_scale"))
	if not changed.has(&"render_scale"):
		fail("Options is not told about the new scale")
	if not is_equal_approx(root.scaling_3d_scale, 0.9) or root.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR:
		fail("viewport: scale %s mode %s" % [root.scaling_3d_scale, root.scaling_3d_mode])
	_done(s)
	if root.scaling_3d_mode != Viewport.SCALING_3D_MODE_BILINEAR:
		fail("full scale must go back to bilinear")


func test_a_fast_frame_or_loading_starts_the_four_seconds_again() -> void:
	var s: SettingsScript = _fresh()
	var watch := WatchScript.new()
	_run(watch, s, 3.0, 25.0)
	_run(watch, s, 0.02, 20.0)  # exactly 20 ms is not "over 20 ms"
	_run(watch, s, 3.0, 25.0)
	_run(watch, s, 10.0, 25.0, true)  # loading
	if _run(watch, s, 3.0, 25.0) != 100:
		fail("broken streaks added up to a step")
	if _run(watch, s, 60.0, 20.0) != 100:
		fail("20 ms frames must never step down")
	_done(s)


func test_never_below_seventy_and_kept_for_the_session_only() -> void:
	var s: SettingsScript = _fresh()
	s.set_auto(&"quality", "low")
	var watch := WatchScript.new()
	if _run(watch, s, 60.0, 50.0) != 70:
		fail("floor is 70, got %s" % s.get_value(&"render_scale"))
	if _run(watch, s, 3.0, 10.0) != 70:
		fail("the lower scale must stay for the session")
	s.save()
	var b: SettingsScript = _reload()
	if b.get_value(&"render_scale") != 100:
		fail("a session step must not be saved, got %s" % b.get_value(&"render_scale"))
	_done(b)


func test_hand_picked_scale_or_preset_is_never_stepped() -> void:
	for pair: Array in [[&"render_scale", 100], [&"quality", "high"]]:
		var s: SettingsScript = _fresh()
		s.set_value(pair[0], pair[1])
		if _run(WatchScript.new(), s, 30.0, 50.0) != 100:
			fail("%s chosen by hand, scale still lowered to %s" % [pair[0], s.get_value(&"render_scale")])
		_done(s)
	# A scale picked by hand after a step replaces it.
	var s2: SettingsScript = _fresh()
	_run(WatchScript.new(), s2, 5.0, 50.0)
	s2.set_value(&"render_scale", 85)
	if s2.get_value(&"render_scale") != 85:
		fail("hand-picked scale lost to the session step: %s" % s2.get_value(&"render_scale"))
	_done(s2)


## A tiny arena built in code with the real arena script and wave resources: a whole level loaded alone
## crashes a headless run on exit. Three waves of 2, 5 and 3 enemies.
func _tiny_arena() -> PackedScene:
	var enemy := Node3D.new()
	var enemy_scene := PackedScene.new()
	enemy_scene.pack(enemy)
	enemy.free()

	var arena := Node3D.new()
	arena.name = "Arena"
	arena.set_script(load("res://levels/arena/arena.gd"))
	var waves: Array = arena.get(&"waves")
	for count: int in [2, 5, 3]:
		var spawn: Resource = load("res://levels/arena/arena_wave_spawn.gd").new()
		spawn.set(&"enemy_scene", enemy_scene)
		spawn.set(&"count", count)
		var wave: Resource = load("res://levels/arena/arena_wave.gd").new()
		(wave.get(&"spawns") as Array).append(spawn)
		waves.append(wave)
	var packed := PackedScene.new()
	packed.pack(arena)
	arena.free()
	return packed


## The stand-in load: the arena stripped of its scripts, plus one enemy per spawn of its biggest wave.
func test_the_probe_stands_the_biggest_wave_in_the_arena() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	if not ResourceLoader.exists(ProbeScript.ARENA_PATH):
		fail("the probe arena is gone")
	var probe: Node = ProbeScript.new()
	tree.root.add_child(probe)
	probe.call(&"build", _tiny_arena())
	var view: SubViewport = probe.get(&"_view")
	var enemies: int = 0
	for node: Node in view.get_children():
		if node.has_meta(&"prewarm"):
			enemies += 1
			if node.process_mode != Node.PROCESS_MODE_DISABLED:
				fail("%s must not run" % node.name)
		elif node.get_script() != null:
			fail("%s of the stand-in still has its script" % node.name)
	if enemies != 5:
		fail("the biggest wave has 5 enemies, the stand-in %d" % enemies)
	probe.call(&"apply_preset", "low")
	tree.root.remove_child(probe)
	probe.free()
