extends RefCounted
## #1853: a freshly opened Upgrades screen shows the hints of the device already in use (the HUD's
## `input_device` tracker), not keyboard hints until the next button press.

const ScreenScene := preload("res://ui/skills/upgrades_screen.tscn")
const InputDeviceScript := preload("res://ui/hud/input_device.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Opens a new screen beside a tracker reading `hud_gamepad` and returns the footer hint.
## `own_gamepad` is what the screen's own tracker last saw.
func _hint_after_open(hud_gamepad: bool, own_gamepad: bool) -> String:
	var hud_device: Node = InputDeviceScript.new()
	hud_device.set(&"using_gamepad", hud_gamepad)
	_tree().root.add_child(hud_device)
	var screen: Node = ScreenScene.instantiate()
	_tree().root.add_child(screen)
	(screen.get(&"_hint_device") as Node).set(&"using_gamepad", own_gamepad)
	screen.call(&"_refresh_hint", own_gamepad)
	screen.call(&"open")
	var text: String = (screen.get(&"_hint") as Label).text
	for node: Node in [screen, hud_device]:
		_tree().root.remove_child(node)
		node.free()
	return text


func test_open_on_a_pad_shows_pad_hints() -> void:
	var text: String = _hint_after_open(true, false)
	if "ENTER" in text.to_upper() or "ESC" in text.to_upper():
		fail("pad player sees keyboard hints: %s" % text)


func test_open_on_a_keyboard_shows_key_hints() -> void:
	var text: String = _hint_after_open(false, true)
	if not "ENTER" in text.to_upper() or not "ESC" in text.to_upper():
		fail("keyboard player does not see key hints: %s" % text)
