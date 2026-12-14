extends RefCounted
## #2343: after CONTINUE the speedrun timer shows the level's own clock (set back from the save), not a
## fresh 00:00, and the arenas a resume restores are counted but shown as no split.

const TIMER_SCENE := preload("res://ui/hud/speedrun_timer.tscn")
const LevelExitScript := preload("res://levels/level1/level_exit.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_timer_shows_the_level_clock_after_a_resume() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_scene: Node = tree.current_scene
	var level := Node3D.new()
	tree.root.add_child(level)
	var exit := Area3D.new()
	exit.set_script(LevelExitScript)
	level.add_child(exit)
	# As `SaveSlots.apply_resume` leaves it; held still so the check is exact.
	exit.set(&"elapsed_s", 125.0)
	exit.set_process(false)
	tree.current_scene = level
	var timer: SpeedrunTimer = await _spawn(tree)
	await tree.process_frame
	if not is_equal_approx(timer.elapsed_s, 125.0):
		fail("after a resume the timer should read the level's 125 s, reads %.2f s" % timer.elapsed_s)
	var text: String = (timer.get_node("%ClockLabel") as Label).text
	if text != "02:05.00":
		fail("the clock should show 02:05.00, shows %s" % text)
	tree.current_scene = saved_scene
	_despawn(timer)
	level.queue_free()
	await tree.process_frame


func test_arenas_restored_by_a_resume_show_no_split_but_keep_the_count() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var timer: SpeedrunTimer = await _spawn(tree)
	var label := timer.get_node("%SplitLabel") as Label
	SaveSlots.set(&"_resuming", true)
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	SaveSlots.set(&"_resuming", false)
	if label.visible:
		fail("an arena restored by the resume must show no split, shows '%s'" % label.text)
	timer.elapsed_s = 200.0
	Events.arena_cleared.emit(&"l1_a2_windmill_basin")
	if not label.visible or not label.text.begins_with("A2 "):
		fail("the next real clear should read A2, got '%s' (visible=%s)" % [label.text, label.visible])
	_despawn(timer)


func _spawn(tree: SceneTree) -> SpeedrunTimer:
	var timer := TIMER_SCENE.instantiate() as SpeedrunTimer
	tree.root.add_child(timer)
	await tree.process_frame
	return timer


func _despawn(timer: SpeedrunTimer) -> void:
	SaveSlots.set(&"_resuming", false)
	timer.queue_free()
