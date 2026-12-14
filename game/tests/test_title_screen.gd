extends RefCounted
## #2029: the title and splash in the Deadpump look. The DEADPUMP sign stands clear of the menu at 1280x720,
## 1920x1080 and 2560x1080 and is the only thing that glows there; the splash switches its eight letters on one
## by one within its 2 s; save slots glow on the focused plate and show empty ones shut.

const SaveSlotsScript := preload("res://autoload/save_slots.gd")
const MenuScene := preload("res://ui/menu/main_menu.tscn")
const SplashScene := preload("res://ui/splash/splash.tscn")
const PanelScene := preload("res://ui/save/save_slots_panel.tscn")
const DIR := "user://test_title_screen"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080)]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_sign_stands_clear_of_the_menu_and_no_plate_glows() -> void:
	for size: Vector2i in SIZES:
		var sub := SubViewport.new()
		sub.size = size
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_tree().root.add_child(sub)
		var menu: Control = MenuScene.instantiate() as Control
		sub.add_child(menu)
		for i: int in 3:
			await _tree().process_frame
		var backdrop: Node = menu.get_node_or_null(^"BackdropContainer/BackdropViewport/WastelandBackdrop")
		if backdrop == null or backdrop.find_child("TitleSign", true, false) == null:
			fail("the title has no DEADPUMP sign")
		else:
			var letters: Rect2 = backdrop.call(&"letters_rect")
			var play := menu.get_node(^"%PlayButton") as Button
			if not Rect2(Vector2.ZERO, Vector2(size)).encloses(letters):
				fail("%s: the sign's letters %s are cut off" % [size, letters])
			if letters.intersects(play.get_global_rect()):
				fail("%s: the menu %s covers the sign %s" % [size, play.get_global_rect(), letters])
			if letters.size.x < 0.3 * size.x * 1280.0 * size.y / (720.0 * size.x):
				fail("%s: the sign is only %.0f px wide" % [size, letters.size.x])
			if not play.has_focus() or not play is MetalPlate:
				fail("%s: PLAY should be a focused metal plate" % size)
			elif (play as MetalPlate).is_glowing() or (play as MetalPlate).shown_kind() != &"powered":
				fail("%s: the focused title plate is powered but the sign alone glows" % size)
		menu.free()
		sub.free()


func test_splash_letters_switch_on_one_by_one() -> void:
	var splash: CanvasLayer = SplashScene.instantiate() as CanvasLayer
	_tree().root.add_child(splash)
	if not splash.has_method(&"lit_letters"):
		fail("the splash has no sign to light")
		splash.free()
		return
	if int(splash.call(&"lit_letters")) != 0:
		fail("the splash should start dark")
	var seen: Array[int] = []
	var done: Array[bool] = [false]
	splash.connect(&"finished", func() -> void: done[0] = true)
	while not done[0]:
		var lit: int = splash.call(&"lit_letters")
		if seen.is_empty() or seen[-1] != lit:
			seen.append(lit)
		await _tree().process_frame
	if seen.size() < 7 or seen[-1] != 8:
		fail("letters should come on one by one up to 8 before the splash ends, saw %s" % [seen])
	await _tree().process_frame


func test_save_slots_glow_on_focus_and_empty_ones_are_shut() -> void:
	var slots: Node = SaveSlotsScript.new()
	slots.set(&"dir", DIR)
	slots.set(&"file_paths", {"skills": "", "progress": "", "ledger": "", "feats": "", "bad_ideas": ""})
	slots.set(&"level_path", "res://levels/level1/level_1.tscn")
	slots.call(&"write_slot", 1, slots.call(&"capture"))
	var panel: SaveSlotsPanel = PanelScene.instantiate() as SaveSlotsPanel
	panel.save_slots = slots
	_tree().root.add_child(panel)
	panel.open(SaveSlotsPanel.Mode.LOAD)
	await _tree().process_frame
	var filled := panel.slot_button(1) as Button
	var empty := panel.slot_button(2) as Button
	if not filled is MetalPlate or not empty is MetalPlate:
		fail("slot rows should be metal plates")
	else:
		if not filled.has_focus() or not (filled as MetalPlate).is_glowing():
			fail("the focused slot should glow")
		if (empty as MetalPlate).shown_kind() != &"shut":
			fail("an empty slot in LOAD GAME should be a shut plate")
	panel.free()
	slots.free()
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)
