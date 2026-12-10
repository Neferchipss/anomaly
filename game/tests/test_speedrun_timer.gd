extends RefCounted

const TIMER_SCENE := preload("res://ui/hud/speedrun_timer.tscn")
const HUD_SCENE := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_off_by_default_and_toggle_shows_and_hides_the_node() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := Settings.shared()
	settings.set_value(SpeedrunTimer.SETTING_KEY, false)
	var timer: SpeedrunTimer = await _spawn(tree)
	if timer.visible:
		fail("timer must be hidden while the option is off")
	settings.set_value(SpeedrunTimer.SETTING_KEY, true)
	if not timer.visible:
		fail("switching the option on must show the timer at once")
	settings.set_value(SpeedrunTimer.SETTING_KEY, false)
	if timer.visible:
		fail("switching the option off must hide the timer at once")
	if Settings.DEFAULTS[SpeedrunTimer.SETTING_KEY][1] != false:
		fail("the option must default to off")
	_despawn(timer)


func test_pause_stops_the_clock() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var timer: SpeedrunTimer = await _spawn(tree)
	await tree.process_frame
	await tree.process_frame
	if timer.elapsed_s <= 0.0:
		fail("clock must run while playing")
	tree.paused = true
	await tree.process_frame
	var frozen: float = timer.elapsed_s
	await tree.process_frame
	await tree.process_frame
	tree.paused = false
	if timer.elapsed_s != frozen:
		fail("clock advanced while paused: %f -> %f" % [frozen, timer.elapsed_s])
	_despawn(timer)


func test_arena_cleared_records_a_split() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var timer: SpeedrunTimer = await _spawn(tree)
	timer.elapsed_s = 72.4
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	if timer.splits.size() != 1 or timer.splits[0]["label"] != "A1" or timer.splits[0]["arena_id"] != &"l1_a1_dry_cistern":
		fail("arena_cleared must record split A1, got %s" % str(timer.splits))
	var label := timer.get_node("%SplitLabel") as Label
	if not label.visible or label.text != "A1 01:12.40":
		fail("split label should read 'A1 01:12.40', got '%s' (visible=%s)" % [label.text, label.visible])
	Events.arena_cleared.emit(&"l1_a2_windmill_basin")
	if timer.splits.size() != 2 or timer.splits[1]["label"] != "A2":
		fail("second clear must be A2")
	_despawn(timer)


func test_level_completed_stops_the_clock_on_the_card_time() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var timer: SpeedrunTimer = await _spawn(tree)
	Events.level_completed.emit(&"level_1", 161.4)
	await tree.process_frame
	await tree.process_frame
	if timer.is_running() or not is_equal_approx(timer.elapsed_s, 161.4):
		fail("clock must stop on the LEVEL CLEAR time, got %f" % timer.elapsed_s)
	if (timer.get_node("%ClockLabel") as Label).text != "02:41.40":
		fail("clock text should be 02:41.40")
	_despawn(timer)


func test_format_and_hud_instances_the_timer() -> void:
	if SpeedrunTimer.format_time(72.4) != "01:12.40" or SpeedrunTimer.format_time(0.0) != "00:00.00":
		fail("mm:ss.cc format wrong")
	var tree := Engine.get_main_loop() as SceneTree
	var hud: Node = HUD_SCENE.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	if not (hud.get_node_or_null("%SpeedrunTimer") is SpeedrunTimer):
		fail("hud.tscn must contain %SpeedrunTimer")
	hud.queue_free()


func _spawn(tree: SceneTree) -> SpeedrunTimer:
	var timer := TIMER_SCENE.instantiate() as SpeedrunTimer
	tree.root.add_child(timer)
	await tree.process_frame
	return timer


func _despawn(timer: SpeedrunTimer) -> void:
	Settings.shared().set_value(SpeedrunTimer.SETTING_KEY, false)
	timer.queue_free()
