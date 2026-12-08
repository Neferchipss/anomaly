extends RefCounted

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_satchel_counter_hidden_until_signal_then_follows_it() -> void:
	var hud: Node = await _spawn()
	var counter: Control = hud.get_node("%SatchelCounter")
	if counter.visible:
		fail("satchel counter must be hidden before satchels_changed")
	for count: int in [2, 3, 0]:
		Events.satchels_changed.emit(count)
		var label: Label = counter.get_node("%SatchelCountLabel")
		if not counter.visible or label.text != str(count):
			fail("expected visible count %d, got visible=%s '%s'" % [count, counter.visible, label.text])
	_despawn(hud)


func test_grapple_prompt_only_while_there_is_a_target() -> void:
	var hud: Node = await _spawn()
	var prompt: Control = hud.get_node("%GrapplePrompt")
	var point := Node3D.new()
	if prompt.visible:
		fail("grapple prompt must be hidden before any target")
	Events.grapple_target_changed.emit(point)
	if not prompt.visible or String(prompt.call("get_glyph")) != "E":
		fail("expected visible grapple prompt with 'E', got '%s'" % prompt.call("get_glyph"))
	Events.grapple_target_changed.emit(null)
	if prompt.visible:
		fail("grapple prompt must hide when the target is null")
	point.free()
	_despawn(hud)


func test_prompts_follow_the_device_in_use() -> void:
	var hud: Node = await _spawn()
	var prompt: Node = hud.get_node("%GrapplePrompt")
	var rage_bar: Node = hud.get_node("%RageBar")
	var device: Node = hud.get_node("%InputDevice")
	var point := Node3D.new()
	Events.grapple_target_changed.emit(point)
	Events.rage_changed.emit(100.0)

	var drift := InputEventJoypadMotion.new()
	drift.axis_value = 0.05
	device.call("_input", drift)
	if String(prompt.call("get_glyph")) != "E":
		fail("stick drift must not switch to gamepad glyphs")

	var button := InputEventJoypadButton.new()
	button.pressed = true
	device.call("_input", button)
	if String(prompt.call("get_glyph")) != "LB":
		fail("expected gamepad grapple glyph 'LB', got '%s'" % prompt.call("get_glyph"))
	if String(rage_bar.call("get_ready_prompt_text")) != "RAGE READY — L3 + R3":
		fail("expected gamepad Rage glyph, got '%s'" % rage_bar.call("get_ready_prompt_text"))

	device.call("_input", InputEventKey.new())
	if String(prompt.call("get_glyph")) != "E" or String(rage_bar.call("get_ready_prompt_text")) != "RAGE READY — Q":
		fail("expected keyboard glyphs after a key press")
	point.free()
	_despawn(hud)


func test_rage_prompt_only_when_full_and_not_active() -> void:
	var hud: Node = await _spawn()
	var rage_bar: Node = hud.get_node("%RageBar")
	Events.rage_changed.emit(99.0)
	if bool(rage_bar.call("is_ready_prompt_visible")):
		fail("no Rage prompt below 100")
	Events.rage_changed.emit(100.0)
	if not bool(rage_bar.call("is_ready_prompt_visible")):
		fail("Rage prompt expected at 100")
	Events.rage_activated.emit()
	if bool(rage_bar.call("is_ready_prompt_visible")):
		fail("no Rage prompt while Rage is active")
	Events.rage_changed.emit(0.0)
	Events.rage_ended.emit()
	if bool(rage_bar.call("is_ready_prompt_visible")):
		fail("no Rage prompt after Rage ends empty")
	_despawn(hud)


func test_new_elements_clear_the_centre_third_and_other_panels() -> void:
	var hud: Node = await _spawn()
	var root: Control = hud.get_node("%Root")
	var point := Node3D.new()
	Events.satchels_changed.emit(3)
	Events.grapple_target_changed.emit(point)
	Events.rage_changed.emit(100.0)
	root.size = Vector2(1280.0, 720.0)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	await tree.process_frame

	var center_third := Rect2(426.0, 240.0, 428.0, 240.0)
	var names: Array[String] = ["SatchelCounter", "GrapplePrompt", "HealthPanel", "RageBar", "AmmoPanel"]
	for i: int in range(2):
		var rect: Rect2 = (root.get_node(names[i]) as Control).get_rect()
		if rect.intersects(center_third):
			fail("%s %s intersects the centre third" % [names[i], rect])
		for j: int in range(i + 1, names.size()):
			var other: Rect2 = (root.get_node(names[j]) as Control).get_rect()
			if rect.intersects(other):
				fail("%s %s overlaps %s %s" % [names[i], rect, names[j], other])
	point.free()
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
