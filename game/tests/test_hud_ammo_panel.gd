extends RefCounted
## The ammo panel's gun silhouette, three-way mode marker and switch glyph (#1094).

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_icon_follows_the_mode() -> void:
	var hud: Node = await _spawn()
	var panel: AmmoPanel = hud.get_node("%AmmoPanel")
	for mode: StringName in [&"pistol", &"rifle", &"volley", &"pistol"]:
		Events.weapon_mode_changed.emit(mode)
		if panel.icon_mode() != mode:
			fail("after weapon_mode_changed(%s) the icon shows '%s'" % [mode, panel.icon_mode()])
	_despawn(hud)


func test_marker_fills_the_current_slot_only() -> void:
	var hud: Node = await _spawn()
	var panel: AmmoPanel = hud.get_node("%AmmoPanel")
	for mode: StringName in [&"rifle", &"volley", &"pistol"]:
		Events.weapon_mode_changed.emit(mode)
		for id: StringName in AmmoPanel.SLOT_ORDER:
			if panel.slot_filled(id) != (id == mode):
				fail("mode %s: slot %s filled = %s" % [mode, id, panel.slot_filled(id)])
	_despawn(hud)


func test_locked_volley_slot_is_dimmed_until_unlocked() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Node.new()
	var unlocks := ToolUnlocks.new()
	unlocks.name = "ToolUnlocks"
	unlocks.start_with([])
	holder.add_child(unlocks)
	tree.root.add_child(holder)
	var hud: Node = HUD.instantiate()
	holder.add_child(hud)
	await tree.process_frame
	var panel: AmmoPanel = hud.get_node("%AmmoPanel")
	if not panel.slot_dimmed(&"volley"):
		fail("volley slot is not dimmed while the volley gun is locked")
	if panel.slot_dimmed(&"pistol") or panel.slot_dimmed(&"rifle"):
		fail("pistol or rifle slot dimmed")
	unlocks.unlock(ToolUnlocks.VOLLEY)
	if panel.slot_dimmed(&"volley"):
		fail("volley slot still dimmed after tool_unlocked(volley)")
	holder.remove_child(hud)
	hud.free()
	tree.root.remove_child(holder)
	holder.free()


func test_volley_slot_is_lit_with_everything_unlocked() -> void:
	var hud: Node = await _spawn()
	if (hud.get_node("%AmmoPanel") as AmmoPanel).slot_dimmed(&"volley"):
		fail("volley slot dimmed with no ToolUnlocks node")
	_despawn(hud)


func test_switch_glyph_matches_the_device() -> void:
	var hud: Node = await _spawn()
	var panel: AmmoPanel = hud.get_node("%AmmoPanel")
	for pad: bool in [false, true]:
		(hud.get_node("%InputDevice") as Node).changed.emit(pad)
		var want: String = InputGlyphs.get_action_label(&"mode_next", pad)
		if panel.glyph_text() != want:
			fail("gamepad=%s: glyph '%s', want '%s'" % [pad, panel.glyph_text(), want])
	if InputGlyphs.get_action_label(&"mode_next", true) == InputGlyphs.get_action_label(&"mode_next", false):
		fail("keyboard and pad glyphs are the same, so this test proves nothing")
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
