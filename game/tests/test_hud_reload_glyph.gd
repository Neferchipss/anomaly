extends RefCounted
## #1089: the empty-magazine RELOAD hint follows the device the moment it changes, without a new ammo event.

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_reload_hint_switches_glyph_when_device_changes() -> void:
	var hud: Node = await _spawn()
	var status: Label = hud.find_child("AmmoStatus", true, false)
	Events.weapon_mode_changed.emit(&"rifle")
	Events.ammo_changed.emit(&"rifle", 0, 40)

	var keyboard_text: String = InputGlyphs.get_action_label(&"reload", false) + " RELOAD"
	var gamepad_text: String = InputGlyphs.get_action_label(&"reload", true) + " RELOAD"
	if status.text != keyboard_text:
		fail("expected keyboard hint '%s', got '%s'" % [keyboard_text, status.text])

	var device: Node = hud.get_node("InputDevice")
	device.using_gamepad = true
	device.changed.emit(true)
	if status.text != gamepad_text:
		fail("expected gamepad hint '%s' right after the device changed, got '%s'" % [gamepad_text, status.text])

	device.using_gamepad = false
	device.changed.emit(false)
	if status.text != keyboard_text:
		fail("expected keyboard hint '%s' after switching back, got '%s'" % [keyboard_text, status.text])
	_despawn(hud)


func _spawn() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	return hud


func _despawn(hud: Node) -> void:
	hud.get_parent().remove_child(hud)
	hud.free()
