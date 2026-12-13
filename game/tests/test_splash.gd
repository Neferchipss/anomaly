extends RefCounted
## #1951: the splash shows once per launch over the title, any key skips it, and it ends by itself.

const GATE_PATH := "res://ui/splash/splash_gate.gd"
const MENU := "res://ui/menu/main_menu.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _gate() -> Node:
	await _tree().process_frame
	var gate: Node = (load(GATE_PATH) as GDScript).new()
	_tree().root.add_child(gate)
	return gate


func test_it_is_registered_as_an_autoload() -> void:
	if not ProjectSettings.has_setting("autoload/Splash"):
		fail("the Splash autoload is missing")


func test_splash_shows_once_per_launch_and_only_over_the_title() -> void:
	var gate: Node = await _gate()
	if gate.call(&"maybe_show", "res://levels/level1/level_1.tscn") != null:
		fail("no splash over a level")
	var splash: Node = gate.call(&"maybe_show", MENU)
	if splash == null or not splash.is_inside_tree():
		fail("the first launch of the title should show the splash")
	else:
		splash.free()
	if gate.call(&"maybe_show", MENU) != null:
		fail("returning to the title must not show it again")
	gate.free()


func test_any_key_click_or_pad_button_skips_it_and_mouse_motion_does_not() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	for event: InputEvent in [key, click, pad]:
		var gate: Node = await _gate()
		var splash: Node = gate.call(&"maybe_show", MENU)
		var done: Array[bool] = [false]
		splash.connect(&"finished", func() -> void: done[0] = true)
		_tree().root.push_input(InputEventMouseMotion.new())
		if done[0]:
			fail("mouse motion must not skip the splash")
		_tree().root.push_input(event)
		if not done[0] or not splash.is_queued_for_deletion():
			fail("%s did not skip the splash" % event.get_class())
		await _tree().process_frame
		gate.free()


func test_it_ends_by_itself_after_about_two_seconds() -> void:
	var gate: Node = await _gate()
	var splash: Node = gate.call(&"maybe_show", MENU)
	var start: int = Time.get_ticks_msec()
	await splash.finished
	var sec: float = (Time.get_ticks_msec() - start) / 1000.0
	if sec < 1.7 or sec > 2.6:
		fail("the splash should last about 2 s, lasted %.2f" % sec)
	await _tree().process_frame
	gate.free()
