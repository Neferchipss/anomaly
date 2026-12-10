extends RefCounted

const SCREEN_SCENE := preload("res://ui/level_clear/level_clear_screen.tscn")
const DEATH_SCENE := preload("res://ui/death/death_screen.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_completed_pauses_shows_times_and_main_menu_requests_the_menu() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Progress.shared().reset()
	var screen: LevelClearScreen = await _spawn()
	screen.scene_exists = func(_path: String) -> bool: return false  # next scene "not merged"
	var menu_requests: Array[int] = [0]
	screen.main_menu_requested.connect(func() -> void: menu_requests[0] += 1)

	Events.level_completed.emit(&"level_1", 161.4)
	await tree.process_frame

	if not screen.is_open() or not tree.paused:
		fail("level_completed must open the card and pause the tree")
	_expect_text(screen, "%LevelNameLabel", "ABANDONED OUTSKIRTS")
	_expect_text(screen, "%TimeLabel", "2:41")
	_expect_text(screen, "%BestLabel", "2:41")
	if not (screen.get_node("%NewBestLabel") as Label).visible:
		fail("the first run is a new best")
	var next := screen.get_node("%NextLevelButton") as Button
	if not next.disabled or not next.text.containsn("coming soon"):
		fail("Next level must be disabled with Coming soon")
	var menu := screen.get_node("%MainMenuButton") as Button
	if not menu.has_focus():
		fail("the first usable button must have focus")

	menu.pressed.emit()
	if menu_requests[0] != 1 or tree.paused or screen.is_open():
		fail("Main menu must request the menu once and unpause")
	if not ResourceLoader.exists(LevelClearScreen.MAIN_MENU_SCENE_PATH):
		fail("main menu scene is missing")
	_despawn(screen)


func test_slower_run_keeps_old_best_without_new_best() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Progress.shared().reset()
	var screen: LevelClearScreen = await _spawn()
	Events.level_completed.emit(&"level_1", 90.0)
	await tree.process_frame
	screen.go_to_main_menu()
	Events.level_completed.emit(&"level_1", 125.0)
	await tree.process_frame
	_expect_text(screen, "%TimeLabel", "2:05")
	_expect_text(screen, "%BestLabel", "1:30")
	if (screen.get_node("%NewBestLabel") as Label).visible:
		fail("a slower run is not a new best")
	_despawn(screen)
	if tree.paused:
		fail("freeing an open card must unpause")


func test_never_shows_while_the_death_screen_is_up() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var death: DeathScreen = DEATH_SCENE.instantiate() as DeathScreen
	tree.root.add_child(death)
	var screen: LevelClearScreen = await _spawn()
	death.open()
	Events.level_completed.emit(&"level_1", 50.0)
	await tree.process_frame
	if screen.is_open():
		fail("the card must not open over the death screen")
	death.close()
	_despawn(screen)
	_despawn(death)


func test_gamepad_a_presses_the_focused_button() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var screen: LevelClearScreen = await _spawn()
	screen.scene_exists = func(_path: String) -> bool: return false  # next scene "not merged"
	var menu_requests: Array[int] = [0]
	screen.main_menu_requested.connect(func() -> void: menu_requests[0] += 1)
	Events.level_completed.emit(&"level_1", 50.0)
	await tree.process_frame
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	tree.root.push_input(press)
	var release := press.duplicate() as InputEventJoypadButton
	release.pressed = false
	tree.root.push_input(release)
	await tree.process_frame
	if menu_requests[0] != 1:
		fail("gamepad A must press Main menu once, got %d" % menu_requests[0])
	_despawn(screen)


func test_every_level_offers_the_next_or_coming_soon() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var names := {&"level_1": "ABANDONED OUTSKIRTS", &"level_2": "OUTPOST 1", &"level_3": "THE STREET", &"level_4": "OUTPOST 2"}
	var targets := {
		&"level_1": "res://levels/level2/level_2.tscn", &"level_2": "res://levels/level3/level_3.tscn",
		&"level_3": "res://levels/level4/level_4.tscn", &"level_4": "res://levels/level5/level_5.tscn"}
	for id: StringName in names:
		for exists: bool in [true, false]:
			var screen: LevelClearScreen = await _spawn()
			screen.scene_exists = func(_path: String) -> bool: return exists
			var asked: Array[String] = []
			screen.next_level_requested.connect(func(path: String) -> void: asked.append(path))
			screen.open(id, 30.0)
			_expect_text(screen, "%LevelNameLabel", names[id])
			var next := screen.get_node("%NextLevelButton") as Button
			if exists:
				if next.disabled or next.text != "NEXT LEVEL":
					fail("%s: button must be live when the scene exists" % id)
				next.pressed.emit()
				if asked != [targets[id]]:
					fail("%s: next_level_requested must carry %s, got %s" % [id, targets[id], asked])
			else:
				if not next.disabled or next.text != LevelClearScreen.COMING_SOON_TEXT:
					fail("%s: must say COMING SOON when the scene is missing" % id)
				next.pressed.emit()
				if not asked.is_empty():
					fail("%s: a disabled button must not request a level" % id)
			_despawn(screen)
	if LevelClearScreen.LEVEL_NAMES.get(&"level_5", "") != "Inside the Factory":
		fail("level_5 needs its name")
	var last: LevelClearScreen = await _spawn()
	last.open(LevelClearScreen.ENDING_LEVEL, 30.0)
	if last.is_open() or tree.paused:
		fail("level_5 must open no card")
	_despawn(last)


func _expect_text(screen: Node, path: String, expected: String) -> void:
	var text: String = (screen.get_node(path) as Label).text
	if text != expected:
		fail("%s: expected %s, got %s" % [path, expected, text])


func _spawn() -> LevelClearScreen:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	var screen := SCREEN_SCENE.instantiate() as LevelClearScreen
	screen.allow_scene_change = false
	tree.root.add_child(screen)
	await tree.process_frame
	return screen


func _despawn(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()
