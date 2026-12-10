extends RefCounted

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const MainMenuScript := preload("res://ui/menu/main_menu.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root_credits_text() -> String:
	# The repo-root file is the source of truth; absent in an export, so tests may skip it.
	var path: String = ProjectSettings.globalize_path("res://").path_join("../CREDITS.md").simplify_path()
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func test_parser_reads_rows_and_tools() -> void:
	var text := "# Credits\n\n| Asset | Used in | Author | Licence | Source |\n|---|---|---|---|---|\n| A | x | Bob | CC0 | s |\n| B | y | Eve | MIT | t |\n\n## Tools\nGodot and friends.\n"
	var parsed: Dictionary = CreditsScreen.parse_credits(text)
	var entries: Array = parsed["entries"]
	if entries.size() != 2:
		fail("parser should find 2 rows, got %d" % entries.size())
		return
	if entries[1]["author"] != "Eve" or entries[1]["licence"] != "MIT":
		fail("parser mixed up columns: %s" % [entries[1]])
	if parsed["tools"] != "Godot and friends.":
		fail("parser tools line wrong: '%s'" % parsed["tools"])


func test_bundled_copy_matches_repo_root() -> void:
	var root_text: String = _root_credits_text()
	if root_text.is_empty():
		return
	var copy: String = FileAccess.get_file_as_string("res://CREDITS.md")
	if copy.replace("\r\n", "\n") != root_text.replace("\r\n", "\n"):
		fail("game/CREDITS.md (the export copy) differs from the repo-root CREDITS.md: copy the root file over it")


func test_screen_opens_from_menu_with_one_entry_per_row() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	tree.root.add_child(menu)
	await tree.process_frame

	var button: Button = menu.get_node("%CreditsButton") as Button
	if button == null:
		fail("main menu has no CreditsButton")
		_despawn(menu)
		return
	button.pressed.emit()
	await tree.process_frame

	var screen: CreditsScreen = menu.call("get_credits_screen") as CreditsScreen
	if not screen.visible:
		fail("credits screen should be visible after pressing Credits")
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.CREDITS:
		fail("active subpanel should be CREDITS")

	var expected: Dictionary = CreditsScreen.parse_credits(FileAccess.get_file_as_string("res://CREDITS.md"))
	var rows: int = (expected["entries"] as Array).size()
	if rows == 0:
		fail("CREDITS.md has no table rows")
	if screen.get_entry_nodes().size() != rows:
		fail("expected %d entries, screen shows %d" % [rows, screen.get_entry_nodes().size()])
	var root_text: String = _root_credits_text()
	if not root_text.is_empty():
		var root_rows: int = (CreditsScreen.parse_credits(root_text)["entries"] as Array).size()
		if screen.get_entry_nodes().size() != root_rows:
			fail("screen shows %d entries but the root CREDITS.md has %d rows" % [screen.get_entry_nodes().size(), root_rows])
	if screen.get_tools_text().is_empty():
		fail("tools line missing")
	var first: Node = screen.get_entry_nodes()[0]
	for label_name: String in ["AssetLabel", "AuthorLabel", "LicenceLabel"]:
		if first.find_child(label_name, true, false) == null:
			fail("entry lacks %s" % label_name)

	_despawn(menu)


func test_scroll_and_back_with_keyboard_and_controller() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	tree.root.add_child(menu)
	await tree.process_frame
	menu.call("open_credits")
	await tree.process_frame
	await tree.process_frame
	var screen: CreditsScreen = menu.call("get_credits_screen") as CreditsScreen
	var scroll: ScrollContainer = screen.get_scroll()

	if scroll.get_v_scroll_bar().max_value <= scroll.get_v_scroll_bar().page:
		fail("content should be taller than the viewport (nothing to scroll)")

	# Controller stick / D-pad down maps to ui_down and is polled each frame.
	Input.action_press(&"ui_down", 1.0)
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	Input.action_release(&"ui_down")
	if scroll.scroll_vertical <= 0:
		fail("holding ui_down (stick/D-pad/arrow) did not scroll")

	var before: int = scroll.scroll_vertical
	var page_down := InputEventAction.new()
	page_down.action = &"ui_page_down"
	page_down.pressed = true
	screen._unhandled_input(page_down)
	if scroll.scroll_vertical <= before:
		fail("ui_page_down did not scroll")

	# Mouse wheel is native ScrollContainer behaviour; make sure it is not blocked.
	if scroll.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		fail("scroll container must accept the mouse wheel")

	# B / Escape (ui_cancel) goes back to the main menu.
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	screen._unhandled_input(cancel)
	await tree.process_frame
	if screen.visible:
		fail("ui_cancel should close the credits screen")
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE:
		fail("back should return to the main menu")
	if not (menu.get_node("%CreditsButton") as Button).has_focus():
		fail("focus should return to the Credits button")

	_despawn(menu)


func _despawn(menu: Node) -> void:
	if menu.get_parent() != null:
		menu.get_parent().remove_child(menu)
	menu.free()
