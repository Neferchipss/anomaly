extends RefCounted
## Headless tests for the main menu's UPGRADES button (#711).

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const SAVE := "user://main_menu_upgrades_test_skills.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _make_skills() -> Node:
	DirAccess.remove_absolute(SAVE)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SAVE)
	_tree().root.add_child(skills)
	return skills


func _spawn(skills: Node) -> Control:
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	menu.set("skills", skills)
	menu.set("allow_quit", false)
	_tree().root.add_child(menu)
	await _tree().process_frame
	return menu


func _cleanup(menu: Node, skills: Node) -> void:
	menu.get_parent().remove_child(menu)
	menu.free()
	skills.get_parent().remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(SAVE)


func test_button_exists_between_level_select_and_demos() -> void:
	var skills: Node = _make_skills()
	var menu: Control = await _spawn(skills)
	var button: Button = menu.get_node_or_null("%UpgradesButton") as Button
	if button == null:
		fail("main menu has no UpgradesButton")
	else:
		if not button.text.begins_with("UPGRADES"):
			fail("button text should start with UPGRADES, got '%s'" % button.text)
		var demos: Control = menu.get_node("%DemosButton")
		var select: Control = menu.get_node("%LevelSelectButton")
		if select.find_valid_focus_neighbor(SIDE_BOTTOM) != button:
			fail("down from Level select should reach Upgrades")
		if button.find_valid_focus_neighbor(SIDE_BOTTOM) != demos:
			fail("down from Upgrades should reach Dev arenas")
		if button.get_index() >= demos.get_index():
			fail("Upgrades should sit above Dev arenas in the column")
	_cleanup(menu, skills)


func test_press_opens_buy_spends_and_close_returns_focus() -> void:
	var skills: Node = _make_skills()
	skills.call(&"award", &"test_point", 1)
	var menu: Control = await _spawn(skills)
	var button: Button = menu.get_node("%UpgradesButton") as Button
	if button.text != "UPGRADES · 1":
		fail("button should show the unspent count, got '%s'" % button.text)
	var screen: CanvasLayer = menu.get_node("%UpgradesScreen") as CanvasLayer
	button.pressed.emit()
	await _tree().process_frame
	if not screen.call(&"is_open"):
		fail("pressing Upgrades should open the screen")
	var card: Button = screen.call(&"card", &"quick_hands") as Button
	if card == null:
		fail("screen has no quick_hands card")
	else:
		card.pressed.emit()
		await _tree().process_frame
		if not skills.call(&"owns", &"quick_hands"):
			fail("buying a row-1 node should own it")
		if int(skills.call(&"points_free")) != 0:
			fail("buying should spend the point, free = %d" % int(skills.call(&"points_free")))
	screen.call(&"close")
	await _tree().process_frame
	if not button.has_focus():
		fail("closing the screen should return focus to the button")
	if button.text != "UPGRADES":
		fail("after spending, the count should go, got '%s'" % button.text)
	_cleanup(menu, skills)


func test_menu_reopens_a_tree_left_closed() -> void:
	var skills: Node = _make_skills()
	skills.call(&"_set_open", false)
	if skills.call(&"is_open"):
		fail("setup: tree should be closed")
	var menu: Control = await _spawn(skills)
	if not skills.call(&"is_open"):
		fail("the main menu should open the tree")
	_cleanup(menu, skills)
