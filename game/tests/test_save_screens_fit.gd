extends RefCounted
## #1952 / #1969: the save screens fit at 1280x720 and 1920x1080. With every title row showing (CONTINUE,
## NEW GAME + LOAD GAME, LEVEL SELECT, UPGRADES, DEV ARENAS, OPTIONS, QUIT + CREDITS) no title control overlaps
## the bottom hint bar; the HUD's SAVED mark sits clear of the ammo and satchel panels; every save slot row shows
## its whole text (no "..."), inside the window.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const MainMenuScene := preload("res://ui/menu/main_menu.tscn")
const HudScene := preload("res://ui/hud/hud.tscn")
const PanelScene := preload("res://ui/save/save_slots_panel.tscn")

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
const DIR := "user://test_save_screens_fit"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _ticks(count: int) -> void:
	for i: int in range(count):
		await _tree().process_frame


func _clean() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for file: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)


## A SaveSlots on a temp folder with the autosave and every manual slot filled with long names.
func _full_slots() -> Node:
	var s: Node = SaveSlotsScript.new()
	s.set(&"dir", DIR)
	s.set(&"file_paths", {})
	s.set(&"reload_systems", func() -> void: pass)
	s.set(&"change_scene", func(_path: String) -> Error: return OK)
	s.set(&"play_time_s", 3600.0 * 12.0 + 59.0 * 60.0 + 59.0)
	# The level with the longest name, so the rows are as wide as they get.
	var longest: String = ""
	for id: StringName in Progress.LEVELS:
		var path: String = s.call(&"level_scene", id)
		if path != "" and (longest == "" or str(s.call(&"level_name", path)).length() > str(s.call(&"level_name", longest)).length()):
			longest = path
	for slot: int in range(int(s.get(&"SLOT_COUNT")) + 1):
		var data: Dictionary = s.call(&"capture")
		data["level"] = longest
		data["arena"] = "l2_junkyard_crusher_gauntlet_b"
		s.call(&"write_slot", slot, data)
	return s


func _viewport(size: Vector2i) -> SubViewport:
	var sub := SubViewport.new()
	sub.size = size
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tree().root.add_child(sub)
	return sub


func _drop(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _overlaps(a: Rect2, b: Rect2) -> bool:
	return a.grow(-0.5).intersects(b.grow(-0.5))


func test_title_rows_stay_clear_of_the_hint_bar() -> void:
	_clean()
	var slots: Node = _full_slots()
	for size: Vector2i in SIZES:
		var sub: SubViewport = _viewport(size)
		var menu: Control = MainMenuScene.instantiate() as Control
		menu.set(&"save_slots", slots)
		menu.set(&"allow_scene_change", false)
		sub.add_child(menu)
		await _ticks(3)
		if not (menu.get_node("%SaveRow") as Control).visible:
			fail("%s: NEW GAME + LOAD GAME row should show with saves" % size)
		var footer: Rect2 = (menu.get_node("%ControlsHintLabel") as Control).get_parent().get_global_rect()
		var version: Rect2 = (menu.get_node("%VersionLabel") as Control).get_global_rect()
		var view := Rect2(Vector2.ZERO, Vector2(size))
		var checked: Array[Control] = []
		for node: Node in menu.get_node("%MenuRoot").find_children("*", "Button", true, false):
			var button := node as Button
			if button.is_visible_in_tree() and button.get_parent().get_parent().name != "DemosList":
				checked.append(button)
		var caption: Control = (menu.get_node("%ActionCaptionLabel") as Control).get_parent() as Control
		checked.append(caption)
		for control: Control in checked:
			var rect: Rect2 = control.get_global_rect()
			if _overlaps(rect, footer):
				fail("%s: %s %s overlaps the hint bar %s" % [size, control.name, rect, footer])
			if _overlaps(rect, version):
				fail("%s: %s %s overlaps the version tag %s" % [size, control.name, rect, version])
			if not view.encloses(rect):
				fail("%s: %s %s is off screen" % [size, control.name, rect])
		var buttons: Array[Control] = checked.filter(func(c: Control) -> bool: return c is Button)
		for i: int in range(buttons.size()):
			for j: int in range(i + 1, buttons.size()):
				if _overlaps(buttons[i].get_global_rect(), buttons[j].get_global_rect()):
					fail("%s: %s overlaps %s" % [size, buttons[i].name, buttons[j].name])
		_drop(menu)
		_drop(sub)
	_drop(slots)
	_clean()


func test_saved_mark_clear_of_ammo_and_satchels() -> void:
	for size: Vector2i in SIZES:
		var sub: SubViewport = _viewport(size)
		var hud: Node = HudScene.instantiate()
		sub.add_child(hud)
		await _ticks(3)
		var mark: Control = hud.get_node("%SavedMark") as Control
		var mark_rect: Rect2 = mark.get_global_rect()
		var view := Rect2(Vector2.ZERO, Vector2(size))
		if not view.encloses(mark_rect):
			fail("%s: SAVED mark %s is off screen" % [size, mark_rect])
		for panel_name: String in ["AmmoPanel", "SatchelCounter"]:
			var panel: Control = hud.get_node("%" + panel_name) as Control
			var rect: Rect2 = panel.get_global_rect()
			if _overlaps(mark_rect, rect):
				fail("%s: SAVED mark %s overlaps %s %s" % [size, mark_rect, panel_name, rect])
		_drop(hud)
		_drop(sub)


func test_slot_rows_show_all_their_text() -> void:
	_clean()
	var slots: Node = _full_slots()
	for size: Vector2i in SIZES:
		var sub: SubViewport = _viewport(size)
		var panel: SaveSlotsPanel = PanelScene.instantiate() as SaveSlotsPanel
		panel.save_slots = slots
		sub.add_child(panel)
		await _ticks(1)
		panel.open(SaveSlotsPanel.Mode.LOAD)
		await _ticks(3)
		var view := Rect2(Vector2.ZERO, Vector2(size))
		for slot: int in range(int(slots.get(&"SLOT_COUNT")) + 1):
			var button: Button = panel.slot_button(slot)
			var info: Dictionary = slots.call(&"slot_info", slot)
			for part: String in [info["level_name"], info["arena_name"], info["play_time"], info["date"]]:
				if not button.text.contains(part):
					fail("%s: slot %d row lacks '%s': '%s'" % [size, slot, part, button.text])
			if button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
				fail("%s: slot %d row can cut its text short ('...')" % [size, slot])
			var font: Font = button.get_theme_font(&"font")
			var font_size: int = button.get_theme_font_size(&"font_size")
			var text_size: Vector2 = font.get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					font_size)
			if button.size.x + 0.5 < text_size.x or button.size.y + 0.5 < text_size.y:
				fail("%s: slot %d row %s is smaller than its text %s" % [size, slot, button.size, text_size])
			if not view.encloses(button.get_global_rect()):
				fail("%s: slot %d row %s is off screen" % [size, slot, button.get_global_rect()])
		_drop(panel)
		_drop(sub)
	_drop(slots)
	_clean()
