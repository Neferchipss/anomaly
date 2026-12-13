extends RefCounted

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const MainMenuScript := preload("res://ui/menu/main_menu.gd")
const LevelRowScript := preload("res://ui/menu/level_row_button.gd")
const SAVE := "user://test_level_select.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rows_show_progress_and_only_built_levels_launch() -> void:
	var menu: Control = await _open_with_level_1_done()
	var rows: Array[Node] = menu.get_node("%LevelsList").get_children()
	var titles: Array[String] = [
		"1 Outskirts to the Junkyard", "2 Junkyard to the Street", "3 Outpost into the Factory", "4 The Heart of the Wreck"]
	if rows.size() != titles.size():
		fail("expected 4 level rows, got %d" % rows.size())
		_despawn(menu)
		return
	for i: int in range(titles.size()):
		if rows[i].entry_title != titles[i]:
			fail("row %d title '%s', expected '%s'" % [i + 1, rows[i].entry_title, titles[i]])

	if rows[0].state != LevelRowScript.State.FINISHED or rows[0].disabled:
		fail("row 1 should be finished and pressable")
	if rows[0].entry_tag != "BEST 2:41":
		fail("row 1 should show best time 2:41, got '%s'" % rows[0].entry_tag)
	if rows[1].state != LevelRowScript.State.OPEN or rows[1].disabled:
		fail("row 2 should be unlocked, built (Level 2) and pressable")
	for i: int in [2, 3]:
		if rows[i].state != LevelRowScript.State.LOCKED or not rows[i].disabled:
			fail("row %d should be locked" % (i + 1))

	var launched: Array[String] = []
	menu.connect("scene_launch_requested", func(path: String) -> void: launched.append(path))
	(rows[0] as Button).pressed.emit()
	if launched.size() != 1 or launched[0] != MainMenuScript.LEVEL_1_SCENE:
		fail("row 1 should launch Level 1, launched %s" % [launched])
	(rows[1] as Button).pressed.emit()
	if launched.size() != 2 or launched[1] != "res://levels/level2/level_2.tscn":
		fail("row 2 should launch Level 2, launched %s" % [launched])
	_despawn(menu)


func test_every_row_and_back_reachable_and_cancel_returns() -> void:
	var menu: Control = await _open_with_level_1_done()
	var play: Control = menu.get_node("%PlayButton")
	var select: Control = menu.get_node("%LevelSelectButton")
	var back: Control = menu.get_node("%LevelsBackButton")
	var rows: Array[Node] = menu.get_node("%LevelsList").get_children()

	if play.find_valid_focus_neighbor(SIDE_RIGHT) != select:
		fail("right from Play should reach Level select")
	if select.find_valid_focus_neighbor(SIDE_LEFT) != play:
		fail("left from Level select should reach Play")
	if not (rows[0] as Control).has_focus():
		fail("opening Level select should focus row 1")
	var order: Array[Node] = rows.duplicate()
	order.append(back)
	for i: int in range(order.size()):
		var got: Control = (order[i] as Control).find_valid_focus_neighbor(SIDE_BOTTOM)
		if got != order[(i + 1) % order.size()]:
			fail("down from %s did not reach the next row" % order[i].name)

	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	menu.call("_unhandled_input", cancel)
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE or not select.has_focus():
		fail("cancel should close Level select and focus its button")
	_despawn(menu)


func test_panel_fits_the_design_screen() -> void:
	var menu: Control = await _open_with_level_1_done()
	var root: Control = menu.get_node("%MenuRoot")
	root.size = MainMenuScript.DESIGN_SIZE
	await (Engine.get_main_loop() as SceneTree).process_frame
	var panel: Rect2 = (menu.get_node("%LevelsPanel") as Control).get_rect()
	for other: String in ["LeftColumn", "FooterBar"]:
		if panel.intersects((root.get_node(other) as Control).get_rect()):
			fail("LevelsPanel %s overlaps %s" % [panel, other])
	_despawn(menu)


func _open_with_level_1_done() -> Control:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", Progress.FORMAT)
	cfg.set_value("level_1", "completed", true)
	cfg.set_value("level_1", "best_time", 161.4)
	cfg.save(SAVE)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	menu.set("allow_scene_change", false)
	menu.set("progress", Progress.new(SAVE))
	tree.root.add_child(menu)
	await tree.process_frame
	(menu.get_node("%LevelSelectButton") as Button).pressed.emit()
	await tree.process_frame
	return menu


func _despawn(menu: Node) -> void:
	menu.get_parent().remove_child(menu)
	menu.free()
	DirAccess.remove_absolute(SAVE)
