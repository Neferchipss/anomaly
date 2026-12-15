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
	if screen.get_entry_count() != rows:
		fail("expected %d rows read, screen read %d" % [rows, screen.get_entry_count()])
	var root_text: String = _root_credits_text()
	if not root_text.is_empty():
		var root_rows: int = (CreditsScreen.parse_credits(root_text)["entries"] as Array).size()
		if screen.get_entry_count() != root_rows:
			fail("screen read %d rows but the root CREDITS.md has %d" % [screen.get_entry_count(), root_rows])
	if screen.get_tools_text().is_empty():
		fail("tools line missing")
	_check_reads_like_credits(screen)

	_despawn(menu)


## The player sees what a thing is and who made it, never our working notes (#2220).
func _check_reads_like_credits(screen: CreditsScreen) -> void:
	var texts: Array[String] = []
	for label: Node in screen.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	var shown: String = "\n".join(texts)
	var lower: String = shown.to_lower()
	for note: String in [
		"sfx_", "*", "/", "`", "_", "#", ".ogg", ".res", "to be confirmed", "cleared", "paid plan",
		"free plan", "free-plan", "licence", "license", "regenerate", "non-commercial",
		"ai agents", "swarm", "higgsfield", "claude", "gemini",
	]:
		if lower.contains(note):
			fail("screen shows working note '%s': %s" % [note, texts.filter(func(t: String) -> bool: return t.to_lower().contains(note))])
	for wanted: String in [
		"THE TEAM", "Taha", "Spandan Dash", "Aarya Chavan", "Vedant", "Vansh", "Hrishi",
		"Game design, level design, lead dev", "Sound, UI and UX",
		"Sound effects", "ElevenLabs", "Suno", "Omnibus-Type", "Oliver Lalan", "Godot Engine", "Blender",
	]:
		if not shown.contains(wanted):
			fail("screen should credit '%s'" % wanted)
	var lines: Array[Node] = screen.get_entry_nodes()
	if lines.is_empty():
		fail("no credit lines")
		return
	for line: Node in lines:
		for label_name: String in ["WhatLabel", "WhoLabel"]:
			var label: Label = line.find_child(label_name, true, false) as Label
			if label == null or label.text.is_empty():
				fail("%s lacks %s" % [line.name, label_name])
	# Every row has its own plain wording: nothing falls through to the raw-row group.
	if screen.find_child("Group_ALSO", true, false) != null:
		fail("a CREDITS.md row has no player-facing line")


func test_a_new_row_still_shows_without_its_notes() -> void:
	var rows: Array[Dictionary] = [{
		"asset": "Lantern prop (`lantern.glb`, game/art/x/)",
		"author": "Jo Bloggs (free plan, to be confirmed)",
	}]
	var lines: Array[Dictionary] = CreditsScreen.build_lines(rows)
	if lines.size() != 1 or lines[0]["what"] != "Lantern prop" or lines[0]["who"] != "Jo Bloggs":
		fail("unknown row should show as plain what and who, got %s" % [lines])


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
