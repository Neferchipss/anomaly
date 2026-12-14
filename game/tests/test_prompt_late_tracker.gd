extends RefCounted
## #2347: in Levels 1-3 the HUD (and its `InputDevice`) enters the tree after the skill terminals and the
## player, so a prompt that starts watching before the tracker exists must still name pad buttons.

const DeviceScript := preload("res://ui/hud/input_device.gd")
const HUD := preload("res://ui/hud/hud.tscn")
const PLAYER_SCENE := preload("res://player/player.tscn")
const CONNECTOR := preload("res://levels/level2/l2_c2b_cable_catwalk.tscn")
const ProgressScript := preload("res://player/progress.gd")
const TEST_PATH := "user://prompt_late_tracker_test.cfg"

## A prompt as the game builds one: `watch` gets a method on the node, so the link ends with the node.
class Watcher extends Label:
	var calls: int = 0

	func refresh() -> void:
		calls += 1
		text = InputGlyphs.get_action_label(&"interact", InputGlyphs.using_gamepad(get_tree()))


var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_watcher_added_before_the_tracker_follows_it() -> void:
	var label := Watcher.new()
	_tree().root.add_child(label)
	InputGlyphs.watch(label, label.refresh)
	var device: Node = DeviceScript.new()
	_tree().root.add_child(device)
	await _frames(2)
	var before: int = label.calls
	_press_pad()
	var expected: String = InputGlyphs.get_action_label(&"interact", true)
	if label.calls <= before:
		fail("refresh was not called when the later tracker reported a gamepad")
	if label.text != expected:
		fail("expected the pad label '%s', got '%s'" % [expected, label.text])
	_free(label)
	_free(device)


func test_watcher_freed_before_the_retry_is_left_alone() -> void:
	var label := Watcher.new()
	_tree().root.add_child(label)
	InputGlyphs.watch(label, label.refresh)
	_free(label)
	var device: Node = DeviceScript.new()
	_tree().root.add_child(device)
	await _frames(2)
	if not (device.get_signal_connection_list(&"changed") as Array).is_empty():
		fail("the retry connected a freed node to the tracker")
	_free(device)


func test_skill_terminal_ready_before_the_tracker_names_the_pad_button() -> void:
	var connector: Node = CONNECTOR.instantiate()
	_tree().root.add_child(connector)
	var hud: Node = HUD.instantiate()
	_tree().root.add_child(hud)
	await _frames(2)
	var prompt := connector.get_node(^"SkillTerminal/Prompt") as Label3D
	var keys: String = "%s  UPGRADES" % InputGlyphs.get_action_label(&"interact", false)
	var pad: String = "%s  UPGRADES" % InputGlyphs.get_action_label(&"interact", true)
	if prompt.text != keys:
		fail("before any pad press expected '%s', got '%s'" % [keys, prompt.text])
	_press_pad()
	if prompt.text != pad:
		fail("after a pad press expected '%s', got '%s'" % [pad, prompt.text])
	_free(hud)
	_free(connector)


func test_release_hint_names_the_pad_jump_button() -> void:
	var owned: Variant = Skills.get(&"_owned")
	Skills.set(&"_owned", {})
	DirAccess.remove_absolute(TEST_PATH)
	var player: Node = PLAYER_SCENE.instantiate()
	_tree().root.add_child(player)
	var hud: Node = HUD.instantiate()
	_tree().root.add_child(hud)
	await _frames(3)
	var hint: Label = player.find_child("ReleaseHint", true, false) as Label
	hint.set(&"progress", ProgressScript.new(TEST_PATH))
	if not bool(hint.call(&"try_show", &"release")):
		fail("the release hint did not start")
	var keys: String = "[%s]" % InputGlyphs.get_action_label(&"jump", false)
	var pad: String = "[%s]" % InputGlyphs.get_action_label(&"jump", true)
	if not hint.text.begins_with(keys):
		fail("on keyboard expected %s, got '%s'" % [keys, hint.text])
	_press_pad()
	if not hint.text.begins_with(pad):
		fail("with the pad in use expected %s, got '%s'" % [pad, hint.text])
	Skills.set(&"_owned", owned)
	_free(hud)
	_free(player)
	DirAccess.remove_absolute(TEST_PATH)


func _press_pad() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_UP
	event.pressed = true
	_tree().root.push_input(event)


func _frames(count: int) -> void:
	for i: int in count:
		await _tree().process_frame


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()
