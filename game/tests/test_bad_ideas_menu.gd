extends RefCounted
## #1069: the Bad Ideas button on a finished level row and the card it opens.

const RowScript := preload("res://ui/menu/level_row_button.gd")
const PanelScript := preload("res://ui/bad_ideas/bad_ideas_panel.gd")
const BadIdeasScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const SAVE := "user://test_bad_ideas_menu.json"
const PROGRESS := "user://test_bad_ideas_menu_progress.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _bad_ideas(unlock: int, tag: String = "") -> Node:
	var save: String = SAVE + tag
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	var bi: Node = BadIdeasScript.new()
	bi.set("save_path", save)
	bi.set("progress", Progress.new(PROGRESS))
	_tree().root.add_child(bi)
	for i: int in range(unlock):
		bi.call("on_contraband", &"level_1", StringName("c%d" % i))
	return bi


func _row(bi: Node, state: int) -> Button:
	var row: Button = RowScript.new()
	row.set("level_id", &"level_1")
	row.set("bad_ideas", bi)
	row.call("configure", "1 Outskirts", "", "", "res://x.tscn")
	_tree().root.add_child(row)
	await _tree().process_frame
	row.call("set_level_state", state, 12.0, 0)
	return row


func _free(nodes: Array) -> void:
	for n: Node in nodes:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.free()


func _panel_of(row: Button) -> Control:
	for c: Node in _tree().root.get_children():
		if c is Control and c.get_script() == PanelScript:
			return c
	return null


func test_button_only_on_finished_level_with_something_unlocked() -> void:
	var none: Node = _bad_ideas(0, ".none")
	var some: Node = _bad_ideas(1, ".some")
	var finished_none: Button = await _row(none, RowScript.State.FINISHED)
	var open_some: Button = await _row(some, RowScript.State.OPEN)
	var locked_some: Button = await _row(some, RowScript.State.LOCKED)
	var finished_some: Button = await _row(some, RowScript.State.FINISHED)
	await _tree().process_frame
	if (finished_none.get("bad_ideas_button") as Button).visible:
		fail("button shown with nothing unlocked")
	if (open_some.get("bad_ideas_button") as Button).visible:
		fail("button shown on an unfinished level")
	if (locked_some.get("bad_ideas_button") as Button).visible:
		fail("button shown on a locked level")
	if not (finished_some.get("bad_ideas_button") as Button).visible:
		fail("button missing on a finished level with an idea unlocked")
	# Unlocking later shows it live.
	some.call("on_contraband", &"level_1", &"later")
	none.call("on_contraband", &"level_1", &"first")
	if not (finished_none.get("bad_ideas_button") as Button).visible:
		fail("button should appear once Contraband unlocks an idea")
	_free([finished_none, open_some, locked_some, finished_some, none, some])


func test_panel_lists_exactly_ids_and_toggles_persist() -> void:
	var bi: Node = _bad_ideas(1)
	var row: Button = await _row(bi, RowScript.State.FINISHED)
	await _tree().process_frame
	row.call("open_bad_ideas")
	await _tree().process_frame
	var panel: Control = _panel_of(row)
	if panel == null:
		fail("panel did not open")
		_free([row, bi])
		return
	var ids: Array = panel.call("listed_ids")
	var want: Array = bi.get("IDS")
	if ids != want:
		fail("panel lists %s, want %s" % [ids, want])
	var first: Button = panel.call("card", &"ink_only")
	if first == null or first.text.find("Colour was a luxury") < 0 or first.text.find("Looks") < 0:
		fail("ink_only card lacks its line or class")
	var locked: Button = panel.call("card", &"pinata_dead")
	if locked == null or locked.text.find("Contraband needed") < 0:
		fail("locked card should say 'Contraband needed'")
	# Toggle on, and a locked one refuses.
	if not panel.call("toggle", &"ink_only") or not bi.call("is_active", &"ink_only"):
		fail("toggling an unlocked card should turn it on")
	if panel.call("toggle", &"pinata_dead") or bi.call("is_active", &"pinata_dead"):
		fail("a locked idea must not toggle")
	# Close and reopen: state survives.
	panel.call("close")
	await _tree().process_frame
	row.call("open_bad_ideas")
	await _tree().process_frame
	var again: Control = _panel_of(row)
	var card: Button = again.call("card", &"ink_only")
	if not bool(card.get_meta(&"on")) or card.text.find("ON") < 0:
		fail("ink_only should still be on after reopening")
	again.call("toggle", &"ink_only")
	if bi.call("is_active", &"ink_only"):
		fail("second toggle should turn it off")
	again.call("close")
	await _tree().process_frame
	_free([row, bi])


func test_rule_lines_and_focus_returns_to_row() -> void:
	var bi: Node = _bad_ideas(1)
	var row: Button = await _row(bi, RowScript.State.FINISHED)
	await _tree().process_frame
	row.call("open_bad_ideas")
	await _tree().process_frame
	var panel: Control = _panel_of(row)
	var rule: Node = panel.find_child("RuleLooks", true, false)
	if rule == null or (rule as Label).text.find("Changes nothing that counts") < 0:
		fail("Looks rule line missing")
	var owner_ctrl: Control = panel.get_viewport().gui_get_focus_owner()
	if owner_ctrl == null or owner_ctrl.name != "Card_ink_only":
		fail("focus should start on the first unlocked card")
	# Back (ui_cancel) closes and returns focus to the row's button.
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	_tree().root.push_input(cancel)
	await _tree().process_frame
	if _panel_of(row) != null:
		fail("ui_cancel should close the panel")
	var back: Control = row.get_viewport().gui_get_focus_owner()
	if back != row.get("bad_ideas_button"):
		fail("focus should return to the row's Bad Ideas button")
	_free([row, bi])
