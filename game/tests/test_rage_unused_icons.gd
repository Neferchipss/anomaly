extends RefCounted
## #1307: while Rage is on, two icons show whether the Rage shot and the Burst are still unused.

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _expect(icons: Node, shot: bool, burst: bool, where: String) -> void:
	if bool(icons.call("is_shot_lit")) != shot:
		fail("%s: shot icon lit should be %s" % [where, shot])
	if bool(icons.call("is_burst_lit")) != burst:
		fail("%s: burst icon lit should be %s" % [where, burst])


func test_icons_follow_shot_burst_and_end() -> void:
	var hud: Node = await _spawn()
	var icons: Node = hud.get_node("%RageUnusedIcons")
	_expect(icons, false, false, "before Rage")
	if (icons as Control).visible:
		fail("icons must be hidden when Rage is not active")

	Events.rage_activated.emit()
	_expect(icons, true, true, "Rage on")
	Events.rage_shot_spent.emit()
	_expect(icons, false, true, "shot fired")
	Events.rage_burst.emit(Vector3.ZERO, 5.0)
	_expect(icons, false, false, "burst used")
	if (icons as Control).visible:
		fail("icons hidden once both are spent")

	Events.rage_ended.emit()
	Events.rage_activated.emit()
	_expect(icons, true, true, "second Rage")
	Events.rage_ended.emit()
	_expect(icons, false, false, "Rage ended unused")
	if (icons as Control).visible:
		fail("icons hidden after Rage ends")
	_despawn(hud)


func test_burst_hint_uses_input_glyphs() -> void:
	var hud: Node = await _spawn()
	var icons: Node = hud.get_node("%RageUnusedIcons")
	var key: String = String(icons.call("get_key_text"))
	if key == "" or key == "?":
		fail("burst key hint missing: '%s'" % key)
	icons.call("set_gamepad", true)
	if String(icons.call("get_key_text")) != "L3 + R3":
		fail("expected the pad glyph, got '%s'" % icons.call("get_key_text"))
	_despawn(hud)


func test_icons_clear_crosshair_and_panels() -> void:
	var hud: Node = await _spawn()
	var root: Control = hud.get_node("%Root")
	var icons: Control = hud.get_node("%RageUnusedIcons")
	Events.rage_activated.emit()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	# the HUD scales its 1280x720 layout to 720p and 1440p alike, so one layout rect covers both
	root.size = Vector2(1280.0, 720.0)
	await tree.process_frame
	var rect: Rect2 = icons.get_rect()
	if rect.intersects(Rect2(426.0, 240.0, 428.0, 240.0)):
		fail("icons %s hit the centre third" % rect)
	for n: String in ["HealthPanel", "RageBar", "AmmoPanel", "SatchelCounter", "GrapplePrompt"]:
		var other: Rect2 = (root.get_node(n) as Control).get_rect()
		if rect.intersects(other):
			fail("icons %s overlap %s %s" % [rect, n, other])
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
