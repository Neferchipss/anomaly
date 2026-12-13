extends RefCounted

const HUD := preload("res://ui/hud/hud.tscn")
const CARD := preload("res://ui/hud/tool_get_card.tscn")
const ProgressScript := preload("res://player/progress.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const TEST_PATH := "user://tool_card_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_satchel_shows_bound_key_then_hides_after_2_5_s() -> void:
	_cleanup()
	var card: ToolGetCard = await _spawn(ProgressScript.new(TEST_PATH))
	if card.is_showing():
		fail("card must start hidden")
	Events.tool_unlocked.emit(&"satchel")
	if not card.is_showing():
		fail("card must show on tool_unlocked(satchel)")
	var key: String = InputGlyphsScript.get_action_label(&"satchel")
	if not card.controls_text().contains(key) or key == "?":
		fail("controls line '%s' must contain the satchel key '%s'" % [card.controls_text(), key])
	card.step(2.4)
	if not card.is_showing():
		fail("card must still show at 2.4 s")
	card.step(0.2)
	if card.is_showing():
		fail("card must hide after 2.5 s")
	_despawn(card)
	_cleanup()


func test_second_unlock_after_progress_reload_shows_nothing() -> void:
	_cleanup()
	var card: ToolGetCard = await _spawn(ProgressScript.new(TEST_PATH))
	Events.tool_unlocked.emit(&"satchel")
	card.step(3.0)
	Events.tool_unlocked.emit(&"satchel")
	if card.is_showing():
		fail("same session: second unlock must not show again")
	_despawn(card)
	var reloaded := ProgressScript.new(TEST_PATH)
	if not reloaded.has_shown_tool(&"satchel"):
		fail("tools_shown must be saved with Progress")
	var card2: ToolGetCard = await _spawn(reloaded)
	Events.tool_unlocked.emit(&"satchel")
	if card2.is_showing():
		fail("after a Progress reload the satchel card must not show again")
	Events.tool_unlocked.emit(&"grapple")
	if not card2.is_showing():
		fail("another tool must still show")
	_despawn(card2)
	_cleanup()


func test_three_tools_have_different_lines() -> void:
	_cleanup()
	var card: ToolGetCard = await _spawn(ProgressScript.new(TEST_PATH))
	var titles: Array[String] = []
	var lines: Array[String] = []
	for tool: StringName in [&"grapple", &"volley", &"satchel"]:
		Events.tool_unlocked.emit(tool)
		titles.append(card.title_text())
		lines.append(card.controls_text())
	for list: Array[String] in [titles, lines]:
		for text: String in list:
			if text.is_empty() or list.count(text) != 1:
				fail("titles and control lines must be non-empty and distinct: %s" % str(list))
				break
	if not lines[0].contains("LET GO AND VAULT") or not lines[2].contains("AGAIN TO BLOW") or not lines[1].contains("VOLLEY MODE"):
		fail("control lines have wrong text: %s" % str(lines))
	_despawn(card)
	_cleanup()


func test_grapple_card_names_both_keys_and_never_says_hold() -> void:
	_cleanup()
	InputMap.load_from_project_settings()
	var card: ToolGetCard = await _spawn(ProgressScript.new(TEST_PATH))
	Events.tool_unlocked.emit(&"grapple")
	for gamepad: bool in [false, true]:
		card.set_gamepad(gamepad)
		var want: String = "[%s] HOOK · [%s] LET GO AND VAULT" % [
			InputGlyphsScript.get_action_label(&"grapple", gamepad),
			InputGlyphsScript.get_action_label(&"jump", gamepad),
		]
		if card.controls_text() != want:
			fail("grapple line (gamepad=%s) is '%s', want '%s'" % [gamepad, card.controls_text(), want])
		if card.controls_text().contains("HOLD"):
			fail("grapple line must not say HOLD: '%s'" % card.controls_text())
	_despawn(card)
	_cleanup()


func test_hud_has_exactly_one_card() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	var found: Array[Node] = hud.find_children("*", "CanvasLayer", true, false).filter(func(n: Node) -> bool: return n is ToolGetCard)
	if found.size() != 1:
		fail("hud must have exactly one ToolGetCard, has %d" % found.size())
	hud.get_parent().remove_child(hud)
	hud.free()


func _spawn(save: ProgressScript) -> ToolGetCard:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var card: ToolGetCard = CARD.instantiate()
	card.progress = save
	tree.root.add_child(card)
	await tree.process_frame
	return card


func _despawn(card: Node) -> void:
	card.get_parent().remove_child(card)
	card.free()


func _cleanup() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
