extends RefCounted
## #1951: loading tips come from one data file, only mention tools the player has, name the current
## bindings, and the loading screen keeps animating, rotates tips every 5 s and stays up 2.5 s.

const TIPS_DATA := "res://ui/loading/loading_tips.tres"
const TARGET := "res://tests/fixtures/scene_loader_target.tscn"
const DEVICE_TARGET := "res://tests/fixtures/scene_loader_device_target.tscn"
const SAVE := "user://progress_test_1951.cfg"
const TOOLS: Array[StringName] = [&"grapple", &"volley", &"satchel", &"rage"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _tips() -> Resource:
	return load(TIPS_DATA)


func _progress() -> Progress:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	return Progress.new(SAVE)


func test_about_twenty_tips_with_valid_tools_keys_and_no_leftover_braces() -> void:
	await _tree().process_frame
	var tips: Array = _tips().get(&"tips")
	if tips.size() < 18:
		fail("about 20 tips expected, got %d" % tips.size())
	var placeholder := RegEx.create_from_string("\\{(\\w+)\\}")
	for tip: Dictionary in tips:
		var text: String = tip.get("text", "")
		var needs: StringName = tip.get("needs", &"")
		if text == "" or (needs != &"" and not TOOLS.has(needs)):
			fail("bad tip: %s" % [tip])
		for found: RegExMatch in placeholder.search_all(text):
			if not InputMap.has_action(found.get_string(1)):
				fail("unknown action in tip: %s" % text)
		# A tip that names a tool must be tagged with it, or a new player would see it.
		for tool: StringName in TOOLS:
			if needs != tool and text.to_lower().contains(String(tool)):
				fail("tip mentions %s without needing it: %s" % [tool, text])
		for gamepad: bool in [false, true]:
			var out: String = _tips().call(&"format", text, gamepad)
			if out.contains("{") or out.contains("[?]"):
				fail("unfilled key in: %s" % out)


func test_tips_respect_the_tools_the_player_has() -> void:
	await _tree().process_frame
	var tips: Resource = _tips()
	var save: Progress = _progress()
	var owned: Array = tips.call(&"owned_tools", save)
	if not owned.is_empty():
		fail("a new save owns no tools, got %s" % [owned])
	for tip: Dictionary in tips.call(&"available", owned):
		if tip.get("needs", &"") != &"":
			fail("new save sees a locked tip: %s" % tip["text"])
	save.call(&"_on_level_completed", &"level_1", 60.0)
	owned = tips.call(&"owned_tools", save)
	if not (owned.has(&"grapple") and owned.has(&"rage")) or owned.has(&"volley") or owned.has(&"satchel"):
		fail("after Level 1: grapple and rage only, got %s" % [owned])
	save.call(&"_on_level_completed", &"level_2", 60.0)
	owned = tips.call(&"owned_tools", save)
	if tips.call(&"available", owned).size() != tips.get(&"tips").size():
		fail("after Level 2 every tip is available, got %s" % [owned])
	var found_first: Progress = _progress()
	found_first.mark_tool_shown(&"satchel")
	if not tips.call(&"owned_tools", found_first).has(&"satchel"):
		fail("a tool picked up (card shown) counts as owned")


func test_key_names_follow_the_current_binding_and_device() -> void:
	await _tree().process_frame
	var tips: Resource = _tips()
	var before: Array[InputEvent] = InputMap.action_get_events(&"jump")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	InputMap.action_erase_events(&"jump")
	InputMap.action_add_event(&"jump", key)
	InputMap.action_add_event(&"jump", pad)
	var kbm: String = tips.call(&"format", "[{jump}]", false)
	var joy: String = tips.call(&"format", "[{jump}]", true)
	InputMap.action_erase_events(&"jump")
	for event: InputEvent in before:
		InputMap.action_add_event(&"jump", event)
	if kbm != "[J]" or joy != "[Y]":
		fail("expected [J] and [Y], got %s and %s" % [kbm, joy])


func test_loading_screen_animates_shows_a_tip_rotates_it_and_stays_two_and_a_half_seconds() -> void:
	await _tree().process_frame
	var loader: Node = _tree().root.get_node(^"SceneLoader")
	loader.set(&"force_panel", true)
	var start: int = Time.get_ticks_msec()
	loader.go(TARGET)
	var panel: Node = loader.panel
	var tip: Label = panel.get_node("%Tagline")
	var timer: Timer = panel.get_node("%TipTimer")
	if not is_equal_approx(timer.wait_time, 5.0):
		fail("tips should change every 5 s, not %s" % timer.wait_time)
	var first: String = tip.text
	if first == "" or first.contains("{"):
		fail("no tip on the loading screen: '%s'" % first)
	timer.timeout.emit()
	if tip.text == first:
		fail("the tip did not change on the timer")
	# The progress is a weld drawn along the bottom with a spark at its tip (#2034).
	var weld: WeldBar = panel.get_node("%Weld")
	panel.call(&"set_progress", 0.5)
	await _tree().process_frame
	if not is_equal_approx(weld.value, 0.5):
		fail("the weld should follow the progress to 0.5, is %s" % weld.value)
	if weld.heat <= 0.0:
		fail("there is no spark at the tip of the weld")
	await loader.finished
	var sec: float = (Time.get_ticks_msec() - start) / 1000.0
	loader.set(&"force_panel", false)
	if sec < 2.5:
		fail("the loading screen must stay up 2.5 s, was %.2f" % sec)
	if _tree().paused:
		fail("the tree should not stay paused")
	if _tree().current_scene != null:
		_tree().current_scene.free()
		_tree().current_scene = null


func test_the_loading_screen_does_not_take_over_the_levels_device_tracker() -> void:
	await _tree().process_frame
	var loader: Node = _tree().root.get_node(^"SceneLoader")
	loader.set(&"force_panel", true)
	loader.go(DEVICE_TARGET)
	await loader.finished
	loader.set(&"force_panel", false)
	var level: Node = _tree().current_scene
	var own: Node = level.get_node(^"InputDevice")
	if level.get(&"device_at_ready") != own:
		fail("the level found another tracker than its own on ready: %s" % [level.get(&"device_at_ready")])
	var before: int = level.get(&"refreshes")
	var button := InputEventJoypadButton.new()
	button.pressed = true
	own.call(&"_input", button)
	if level.get(&"refreshes") != before + 1:
		fail("hints no longer follow a switch to the pad after a load")
	level.free()
	_tree().current_scene = null
