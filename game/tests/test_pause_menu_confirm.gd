extends RefCounted
## #827: the pause menu's button list, RESTART ARENA and the confirm panel for the risky entries.

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _button_texts(menu: Node) -> Array[String]:
	var out: Array[String] = []
	for b: Node in menu.get_node("%Root/Center/Card/Margin/Content/Buttons").get_children():
		if b is Button and not b.is_queued_for_deletion():
			out.append((b as Button).text.split(" · ")[0])
	return out


func test_button_order_and_quit_only_on_desktop() -> void:
	var menu: Node = await _spawn()
	var want: Array[String] = ["RESUME", "UPGRADES", "SAVE GAME", "OPTIONS", "RESTART ARENA", "RESTART LEVEL", "MAIN MENU"]
	if OS.has_feature("pc"):
		want.append("QUIT TO DESKTOP")
	var got: Array[String] = _button_texts(menu)
	if got != want:
		fail("Pause buttons must be %s, got %s" % [str(want), str(got)])
	_despawn(menu)


func test_restart_arena_disabled_without_arena_and_emits_when_active() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var btn: Button = menu.get_node("%RestartButton") as Button
	var fired: Array[int] = [0]
	var on_restart := func() -> void: fired[0] += 1
	Events.restart_requested.connect(on_restart)

	var was_open: bool = Skills.is_open()
	Skills.reopen()
	menu.pause()
	await tree.process_frame
	if not btn.disabled:
		fail("RESTART ARENA must be disabled when no arena fight is active")
	menu.resume()

	Skills.set(&"_open", false)  # a locked arena fight
	menu.pause()
	await tree.process_frame
	if btn.disabled:
		fail("RESTART ARENA must be enabled during an arena fight")
	btn.pressed.emit()
	await tree.process_frame
	if fired[0] != 1:
		fail("RESTART ARENA must emit Events.restart_requested once, got %d" % fired[0])
	if tree.paused:
		fail("RESTART ARENA must unpause the tree")

	Skills.set(&"_open", was_open)
	Events.restart_requested.disconnect(on_restart)
	_despawn(menu)


func test_risky_buttons_confirm_first() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	menu.allow_scene_change = false
	var counts: Dictionary = {"menu": 0, "restart": 0}
	menu.main_menu_requested.connect(func() -> void: counts["menu"] += 1)
	menu.restarted.connect(func() -> void: counts["restart"] += 1)
	var yes: Button = menu.find_child("ConfirmYes", true, false) as Button
	var no: Button = menu.find_child("ConfirmNo", true, false) as Button
	var main_btn: Button = menu.get_node("%MainMenuButton") as Button
	var level_btn: Button = menu.get_node("%RestartLevelButton") as Button

	menu.pause()
	await tree.process_frame
	main_btn.pressed.emit()
	await tree.process_frame
	if not menu.is_confirm_open() or counts["menu"] != 0:
		fail("MAIN MENU must open the confirm and do nothing yet")
	if no.get_viewport().gui_get_focus_owner() != no:
		fail("NO must be focused by default in the confirm")
	no.pressed.emit()
	if menu.is_confirm_open() or not tree.paused or counts["menu"] != 0:
		fail("NO must close the confirm with the tree still paused")

	level_btn.pressed.emit()
	if not menu.is_confirm_open() or counts["restart"] != 0:
		fail("RESTART LEVEL must open the confirm and do nothing yet")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	menu._unhandled_input(cancel)
	if menu.is_confirm_open() or not tree.paused or counts["restart"] != 0:
		fail("ui_cancel must act as NO with the tree still paused")

	main_btn.pressed.emit()
	yes.pressed.emit()
	await tree.process_frame
	if counts["menu"] != 1 or tree.paused:
		fail("YES on MAIN MENU must go to the menu and unpause (count=%d paused=%s)" % [counts["menu"], tree.paused])
	_despawn(menu)


func _spawn() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.paused = false
	var menu: Node = PAUSE_MENU.instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	return menu


func _despawn(menu: Node) -> void:
	if menu.get_parent() != null:
		menu.get_parent().remove_child(menu)
	menu.free()
