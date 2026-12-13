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


## #1548: with no pad name passed in, every prompt follows the connected pad. On a PlayStation pad
## no label uses an Xbox button name; on an Xbox pad the labels read as before.
func test_prompts_follow_the_connected_pad() -> void:
	var actions: Array[StringName] = [&"reload", &"jump", &"ui_accept", &"ui_cancel", &"fire",
			&"satchel", &"grapple", &"parry"]
	var xbox_names: Array[String] = ["A", "B", "X", "Y", "LT", "RT", "LB", "RB"]
	var saved: String = InputGlyphs.joy_name_override
	InputGlyphs.joy_name_override = "PS5 Controller"
	var ps_labels: Dictionary = {}
	for action: StringName in actions:
		ps_labels[action] = MenuHints.glyphs(action, true)
	var ps_tabs: String = "%s / %s" % [InputGlyphs.pad_button_label(JOY_BUTTON_LEFT_SHOULDER),
			InputGlyphs.pad_button_label(JOY_BUTTON_RIGHT_SHOULDER)]
	var ps_hint: String = InputGlyphs.menu_hint(true)
	InputGlyphs.joy_name_override = "Xbox Series Controller"
	var xb_labels: Dictionary = {}
	for action: StringName in actions:
		xb_labels[action] = MenuHints.glyphs(action, true)
	var xb_tabs: String = "%s / %s" % [InputGlyphs.pad_button_label(JOY_BUTTON_LEFT_SHOULDER),
			InputGlyphs.pad_button_label(JOY_BUTTON_RIGHT_SHOULDER)]
	InputGlyphs.joy_name_override = saved
	for action: StringName in actions:
		for token: String in _tokens(ps_labels[action]):
			if token in xbox_names:
				fail("on a PS5 pad %s reads '%s', an Xbox button name" % [action, ps_labels[action]])
	if ps_labels[&"fire"] != "R2":
		fail("fire on a PS5 pad should read R2, got '%s'" % ps_labels[&"fire"])
	if ps_labels[&"ui_accept"] != "✕" or ps_labels[&"ui_cancel"] != "○":
		fail("accept / back on a PS5 pad should read ✕ / ○, got '%s' / '%s'" % [
				ps_labels[&"ui_accept"], ps_labels[&"ui_cancel"]])
	if ps_tabs != "L1 / R1":
		fail("the options tab hint on a PS5 pad should read L1 / R1, got '%s'" % ps_tabs)
	if not ps_hint.begins_with("✕"):
		fail("the menu hint on a PS5 pad should start with ✕, got '%s'" % ps_hint)
	var expect_xbox: Dictionary = {&"jump": "A", &"ui_accept": "A", &"ui_cancel": "B", &"fire": "RT",
			&"reload": "X"}
	for action: StringName in expect_xbox:
		if xb_labels[action] != expect_xbox[action]:
			fail("on an Xbox pad %s should read %s, got '%s'" % [action, expect_xbox[action], xb_labels[action]])
	if xb_tabs != "LB / RB":
		fail("the options tab hint on an Xbox pad should read LB / RB, got '%s'" % xb_tabs)


func _tokens(label: String) -> PackedStringArray:
	return label.replace(" + ", " / ").split(" / ", false)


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
