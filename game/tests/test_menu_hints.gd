extends RefCounted
## Menu hint lines come from the real bindings; a PlayStation pad shows its own symbols.

const DEATH_SCREEN_SCENE := preload("res://ui/death/death_screen.tscn")
const PAUSE_MENU_SCENE := preload("res://ui/pause/pause_menu.tscn")
const LEVEL_CLEAR_SCENE := preload("res://ui/level_clear/level_clear_screen.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_joy_name_picks_symbol_set() -> void:
	if not InputGlyphs.is_playstation("PS5 Controller"):
		fail("PS5 Controller must be PlayStation")
	if not InputGlyphs.is_playstation("Sony DualSense") or not InputGlyphs.is_playstation("DUALSHOCK 4"):
		fail("DualSense / DualShock must be PlayStation")
	if InputGlyphs.is_playstation("Xbox Series"):
		fail("Xbox Series must not be PlayStation")
	var saved: Array[InputEvent] = InputMap.action_get_events(&"ui_accept")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	InputMap.action_add_event(&"ui_accept", pad)
	var ps: String = InputGlyphs.get_action_label(&"ui_accept", true, "PS5 Controller")
	var xb: String = InputGlyphs.get_action_label(&"ui_accept", true, "Xbox Series")
	InputMap.action_erase_events(&"ui_accept")
	for e: InputEvent in saved:
		InputMap.action_add_event(&"ui_accept", e)
	if ps != "✕":
		fail("PS accept label should be ✕, got %s events=%s" % [ps, InputMap.action_get_events(&"ui_accept")])
	if xb != "A":
		fail("Xbox accept label should be A, got %s" % xb)


func test_death_screen_hint_follows_rebind() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var saved: Array[InputEvent] = InputMap.action_get_events(&"ui_accept")
	var screen: Node = DEATH_SCREEN_SCENE.instantiate()
	tree.root.add_child(screen)
	await tree.process_frame
	var label: Label = screen.get_node("%HintLabel") as Label
	if not label.text.contains("ENTER"):
		fail("default hint should name ENTER, got '%s'" % label.text)
	InputMap.action_erase_events(&"ui_accept")
	var ev := InputEventKey.new()
	ev.keycode = KEY_J
	InputMap.action_add_event(&"ui_accept", ev)
	screen.refresh_hint()
	if not label.text.contains("J: SELECT"):
		fail("hint should show rebound key J, got '%s'" % label.text)
	InputMap.action_erase_events(&"ui_accept")
	for e: InputEvent in saved:
		InputMap.action_add_event(&"ui_accept", e)
	_free(screen)


func test_level_clear_hint_built_from_bindings() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var screen: Node = LEVEL_CLEAR_SCENE.instantiate()
	tree.root.add_child(screen)
	await tree.process_frame
	var label: Label = screen.get_node("%HintLabel") as Label
	if label.text != InputGlyphs.menu_hint(false, InputGlyphs.active_joy_name()):
		fail("level clear hint not from InputGlyphs: '%s'" % label.text)
	_free(screen)


func test_pause_hint_shows_bound_pause_key() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var saved: Array[InputEvent] = InputMap.action_get_events(&"pause")
	var menu: Node = PAUSE_MENU_SCENE.instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	var label: Label = menu.get_node("%HintLabel") as Label
	InputMap.action_erase_events(&"pause")
	var ev := InputEventKey.new()
	ev.keycode = KEY_P
	InputMap.action_add_event(&"pause", ev)
	menu.refresh_hint()
	if label.text != "P":
		fail("pause hint should be P, got '%s'" % label.text)
	InputMap.action_erase_events(&"pause")
	for e: InputEvent in saved:
		InputMap.action_add_event(&"pause", e)
	_free(menu)


## #1703: a stick direction bound to an action names the stick, not the keyboard key.
func test_stick_direction_binding_names_the_stick() -> void:
	const ACTION := &"test_1703_stick"
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	InputMap.action_add_event(ACTION, key)
	var up := InputEventJoypadMotion.new()
	up.axis = JOY_AXIS_LEFT_Y
	up.axis_value = -1.0
	InputMap.action_add_event(ACTION, up)
	var ls_up: String = InputGlyphs.get_action_label(ACTION, true)
	InputMap.action_erase_events(ACTION)
	InputMap.action_add_event(ACTION, key)
	var left := InputEventJoypadMotion.new()
	left.axis = JOY_AXIS_RIGHT_X
	left.axis_value = -1.0
	InputMap.action_add_event(ACTION, left)
	var rs_left: String = InputGlyphs.get_action_label(ACTION, true)
	InputMap.erase_action(ACTION)
	if ls_up != "LS UP":
		fail("left stick up should read LS UP, got %s" % ls_up)
	if rs_left != "RS LEFT":
		fail("right stick left should read RS LEFT, got %s" % rs_left)
	if InputMap.has_action(ACTION):
		fail("the test action must be removed")


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()
