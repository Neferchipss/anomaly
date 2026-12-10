extends RefCounted
## #657: the level-clear card's Ledger strip (Marks as ticks + the skill point earned).

const SCREEN_SCENE := preload("res://ui/level_clear/level_clear_screen.tscn")
const LedgerScript := preload("res://autoload/ledger.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(ledger: Node) -> LevelClearScreen:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	var screen := SCREEN_SCENE.instantiate() as LevelClearScreen
	screen.allow_scene_change = false
	screen.ledger = ledger
	tree.root.add_child(screen)
	await tree.process_frame
	return screen


func _despawn(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _ledger() -> Node:
	var ledger: Node = LedgerScript.new()
	ledger.set(&"autosave", false)
	return ledger


func _find(ledger: Node, n_salvage: int, n_remnant: int, secret: bool) -> void:
	for i in n_salvage:
		ledger.call(&"report_salvage", &"level_1", StringName("s%d" % i))
	for i in n_remnant:
		ledger.call(&"report_remnant", &"level_1", StringName("r%d" % i))
	if secret:
		ledger.call(&"report_secret", &"level_1", &"open1", false)


func test_strip_text_mixes_done_and_undone_marks() -> void:
	var ledger := _ledger()
	_find(ledger, 10, 2, true)
	var text: String = LevelClearScreen.strip_text(ledger.call(&"get_level", &"level_1"))
	if text != "Salvage 10/12 ✓ · Remnants 2/5 · Secrets 1/2 ✓":
		fail("strip text was '%s'" % text)
	ledger.free()


func test_nothing_found_shows_no_strip() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ledger := _ledger()
	_find(ledger, 3, 1, false)
	var screen: LevelClearScreen = await _spawn(ledger)
	Events.level_completed.emit(&"level_1", 60.0)
	await tree.process_frame
	if (screen.get_node("%LedgerStrip") as Control).visible:
		fail("no Mark and no point: the strip must stay hidden")
	_despawn(screen)
	ledger.free()


func test_earned_line_once_then_already_earned_and_skip_shows_all() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ledger := _ledger()
	_find(ledger, 10, 0, false)
	var screen: LevelClearScreen = await _spawn(ledger)
	Events.skill_point_awarded.emit(&"fun:level_1", 1)
	Events.level_completed.emit(&"level_1", 60.0)
	await tree.process_frame
	var point := screen.get_node("%PointLabel") as Label
	var marks := screen.get_node("%MarksLabel") as Label
	if not (screen.get_node("%LedgerStrip") as Control).visible or point.text != "● Point earned":
		fail("first clear should show the earned line, got '%s'" % point.text)
	if marks.visible_ratio >= 1.0:
		fail("the strip should animate in, not start complete")
	# the first usable button has focus (Next Level once level 2 exists, #671), not always Main Menu
	var focused := screen.get_viewport().gui_get_focus_owner() as Button
	if focused == null or focused.disabled or not screen.is_ancestor_of(focused):
		fail("buttons must work from the first frame")
	var confirm := InputEventAction.new()
	confirm.action = &"ui_accept"
	confirm.pressed = true
	Input.parse_input_event(confirm)
	await tree.process_frame
	if marks.visible_ratio < 1.0 or point.visible_ratio < 1.0:
		fail("a confirm must show the whole strip at once")
	screen.go_to_main_menu()
	Events.level_completed.emit(&"level_1", 61.0)
	await tree.process_frame
	if point.text != "Point already earned":
		fail("the earned line must show once, got '%s'" % point.text)
	_despawn(screen)
	ledger.free()
