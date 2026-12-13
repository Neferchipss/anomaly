extends RefCounted
## #1086: title, Options, Upgrades and ending hints show one device's buttons and follow rebinds.

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const OPTIONS_SCENE := preload("res://ui/options/options_menu.tscn")
const UPGRADES_SCENE := preload("res://ui/skills/upgrades_screen.tscn")
const ENDING_SCENE := preload("res://ui/ending/ending_screen.tscn")
const SettingsScript := preload("res://ui/options/settings.gd")
const TEST_PATH := "user://settings_test_menu_hints.cfg"

const PAD_WORDS: Array[String] = ["A", "B", "LB", "RB", "D-PAD", "D-UP", "D-DOWN", "D-LEFT", "D-RIGHT"]
const KEY_WORDS: Array[String] = ["ESC", "ESCAPE", "ENTER", "W", "S", "SPACE", "UP", "DOWN"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_each_screen_shows_only_the_held_device() -> void:
	var settings := SettingsScript.new(TEST_PATH)
	var screens: Dictionary = {}  # name -> [node, Label]
	var main: Node = MAIN_MENU_SCENE.instantiate()
	main.set(&"settings", settings)
	var options: Node = OPTIONS_SCENE.instantiate()
	options.set(&"settings", settings)
	var upgrades: Node = UPGRADES_SCENE.instantiate()
	upgrades.set(&"settings", settings)
	var ending: Node = ENDING_SCENE.instantiate()
	ending.set(&"settings", settings)
	ending.set(&"allow_scene_change", false)
	for node: Node in [main, options, upgrades, ending]:
		_tree().root.add_child(node)
	await _tree().process_frame
	screens["main menu"] = main.get_node("%ControlsHintLabel")
	screens["ending"] = ending.get_node("%HintLabel")
	screens["upgrades"] = _hint_in(upgrades)
	screens["options"] = _hint_in(options)

	_press_key()
	for screen_name: String in screens:
		var text: String = (screens[screen_name] as Label).text
		_expect_none(screen_name, "keyboard", text, PAD_WORDS)
		if text.strip_edges() == "":
			fail("%s keyboard hint is empty" % screen_name)
	_press_pad()
	for screen_name: String in screens:
		var text: String = (screens[screen_name] as Label).text
		_expect_none(screen_name, "pad", text, KEY_WORDS)
		if text.strip_edges() == "":
			fail("%s pad hint is empty" % screen_name)
	if "LB" not in (screens["options"] as Label).text:
		fail("options pad hint must name the shoulder buttons: %s" % (screens["options"] as Label).text)
	_press_key()
	if "LB" in (screens["options"] as Label).text:
		fail("options keyboard hint must not name the shoulder buttons")

	for node: Node in [main, options, upgrades, ending]:
		_tree().root.remove_child(node)
		node.free()
	_tree().paused = false
	DirAccess.remove_absolute(TEST_PATH)


func test_main_menu_hint_follows_a_rebind() -> void:
	InputMap.load_from_project_settings()
	var settings := SettingsScript.new(TEST_PATH)
	var main: Node = MAIN_MENU_SCENE.instantiate()
	main.set(&"settings", settings)
	_tree().root.add_child(main)
	await _tree().process_frame
	_press_key()
	var label: Label = main.get_node("%ControlsHintLabel")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	key.keycode = KEY_J
	settings.rebind(&"ui_cancel", key)
	if not label.text.contains("J: BACK"):
		fail("main menu hint must show the rebound key J, got: %s" % label.text)
	_tree().root.remove_child(main)
	main.free()
	InputMap.load_from_project_settings()
	DirAccess.remove_absolute(TEST_PATH)


func test_line_builder() -> void:
	InputMap.load_from_project_settings()
	var keys: String = MenuHints.line([[&"ui_accept", "BUY"]], false)
	var pad: String = MenuHints.line([[&"ui_accept", "BUY"]], true)
	if not keys.ends_with(": BUY") or not pad.ends_with(": BUY") or keys == pad:
		fail("line must pair a glyph with its verb per device: '%s' / '%s'" % [keys, pad])


func _hint_in(root: Node) -> Label:
	var found: Label = null
	for label: Node in root.find_children("*", "Label", true, false):
		if (label as Label).text.contains("BACK") or (label as Label).text.contains("BUY"):
			if found == null or (label as Label).text.length() > found.text.length():
				found = label as Label
	return found


func _expect_none(screen_name: String, mode: String, text: String, words: Array[String]) -> void:
	# "LS UP" names a stick direction, not the keyboard's UP key
	text = text.replace("LS ", "LS-").replace("RS ", "RS-")
	var tokens: PackedStringArray = text.replace(":", " ").replace("/", " ").split(" ", false)
	for token: String in tokens:
		if words.has(token.to_upper()):
			fail("%s %s hint shows '%s': %s" % [screen_name, mode, token, text])


func _press_key() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F13
	key.pressed = true
	_tree().root.push_input(key)


func _press_pad() -> void:
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	_tree().root.push_input(pad)
