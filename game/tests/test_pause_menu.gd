extends RefCounted

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_process_mode_always_and_controls_present() -> void:
	var menu: Node = await _spawn()
	if menu.process_mode != Node.PROCESS_MODE_ALWAYS:
		fail("PauseMenu must use PROCESS_MODE_ALWAYS, got %d" % menu.process_mode)

	var root: Control = menu.get_node_or_null("%Root") as Control
	if root == null or root.visible:
		fail("PauseMenu %Root must exist and start hidden")

	for required: String in [
		"%ResumeButton",
		"%RestartButton",
		"%SensitivitySlider",
		"%FovSlider",
		"%SensitivityValueLabel",
		"%FovValueLabel",
	]:
		if menu.get_node_or_null(required) == null:
			fail("PauseMenu missing required node %s" % required)

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree.paused:
		fail("SceneTree must not start paused")

	_despawn(menu)


func test_pause_action_toggles_pause_and_visibility() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var root: Control = menu.get_node("%Root") as Control
	var states: Array[bool] = []
	menu.pause_changed.connect(func(paused: bool) -> void: states.append(paused))

	_send_pause_action(true)
	await tree.process_frame

	if not tree.paused or not root.visible or not menu.is_menu_open():
		fail("First pause press must pause tree and show menu (paused=%s visible=%s)" % [tree.paused, root.visible])

	# Repeat press while paused (with ResumeButton focused) must unpause cleanly.
	_send_pause_action(false)
	await tree.process_frame
	_send_pause_action(true)
	await tree.process_frame
	_send_pause_action(false)

	if tree.paused or root.visible or menu.is_menu_open():
		fail("Second pause press must unpause tree and hide menu (paused=%s visible=%s)" % [tree.paused, root.visible])

	if states != [true, false]:
		fail("Expected pause_changed sequence [true, false], got %s" % str(states))

	_despawn(menu)


func test_resume_button_unpauses_and_emits_signal() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var root: Control = menu.get_node("%Root") as Control
	var resume_btn: Button = menu.get_node("%ResumeButton") as Button

	var resumed_count: Array[int] = [0]
	menu.resumed.connect(func() -> void: resumed_count[0] += 1)

	menu.pause()
	await tree.process_frame
	if not tree.paused or not root.visible:
		fail("menu.pause() failed to pause tree and show root")

	resume_btn.pressed.emit()
	await tree.process_frame

	if tree.paused or root.visible or menu.is_menu_open():
		fail("Resume button must unpause tree and hide menu")
	if resumed_count[0] != 1:
		fail("Expected resumed signal once, got %d" % resumed_count[0])

	_despawn(menu)


func test_sliders_update_tuning_and_active_camera_without_player() -> void:
	var orig_sens: float = Tune.data.player_mouse_sensitivity_deg
	var orig_fov: float = Tune.data.player_fov_deg

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var sens_slider: HSlider = menu.get_node("%SensitivitySlider") as HSlider
	var fov_slider: HSlider = menu.get_node("%FovSlider") as HSlider
	var sens_label: Label = menu.get_node("%SensitivityValueLabel") as Label
	var fov_label: Label = menu.get_node("%FovValueLabel") as Label

	menu.pause()
	await tree.process_frame

	# Standalone (no Player, no Camera3D): must update Tune.data cleanly without crashing.
	sens_slider.value = 0.35
	fov_slider.value = 82.0

	if not is_equal_approx(Tune.data.player_mouse_sensitivity_deg, 0.35):
		fail("Expected Tune.data.player_mouse_sensitivity_deg 0.35, got %s" % Tune.data.player_mouse_sensitivity_deg)
	if sens_label.text != "0.35":
		fail("Expected sensitivity label '0.35', got '%s'" % sens_label.text)
	if not is_equal_approx(Tune.data.player_fov_deg, 82.0):
		fail("Expected Tune.data.player_fov_deg 82.0, got %s" % Tune.data.player_fov_deg)
	if fov_label.text != "82°":
		fail("Expected FOV label '82°', got '%s'" % fov_label.text)

	# With a live Camera3D present (still no Player): FOV updates camera live too.
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	cam.current = true
	await tree.process_frame

	fov_slider.value = 74.0
	if not is_equal_approx(cam.fov, 74.0):
		fail("Expected active Camera3D.fov 74.0, got %s" % cam.fov)
	if not is_equal_approx(Tune.data.player_fov_deg, 74.0):
		fail("Expected Tune.data.player_fov_deg 74.0, got %s" % Tune.data.player_fov_deg)

	tree.root.remove_child(cam)
	cam.free()
	_despawn(menu)

	Tune.data.player_mouse_sensitivity_deg = orig_sens
	Tune.data.player_fov_deg = orig_fov


func test_mouse_mode_release_and_restore() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()

	var prev_mode: Input.MouseMode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mode_before_pause: Input.MouseMode = Input.mouse_mode

	menu.pause()
	await tree.process_frame
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		fail("Expected MOUSE_MODE_VISIBLE while paused, got %d" % Input.mouse_mode)

	menu.resume()
	await tree.process_frame
	if Input.mouse_mode != mode_before_pause:
		fail("Expected mouse_mode restored to %d on resume, got %d" % [mode_before_pause, Input.mouse_mode])

	Input.mouse_mode = prev_mode
	_despawn(menu)


func test_standalone_restart_and_exit_tree_cleanup() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var restart_btn: Button = menu.get_node("%RestartButton") as Button

	var restarted_count: Array[int] = [0]
	menu.restarted.connect(func() -> void: restarted_count[0] += 1)

	menu.pause()
	await tree.process_frame
	restart_btn.pressed.emit()
	await tree.process_frame

	if tree.paused or menu.is_menu_open():
		fail("Restart when mounted standalone must still unpause and close cleanly")
	if restarted_count[0] != 1:
		fail("Expected restarted signal once, got %d" % restarted_count[0])

	# Freeing while paused must never leave the SceneTree stuck paused.
	menu.pause()
	await tree.process_frame
	_despawn(menu)
	if tree.paused:
		fail("Removing PauseMenu while open left SceneTree paused")


func _button_texts(menu: Node) -> Array[String]:
	var out: Array[String] = []
	for b: Node in menu.get_node("%Root/Center/Card/Margin/Content/Buttons").get_children():
		if b is Button and not b.is_queued_for_deletion():
			out.append((b as Button).text.split(" · ")[0])
	return out


func test_button_order_and_quit_only_on_desktop() -> void:
	var menu: Node = await _spawn()
	var want: Array[String] = ["RESUME", "UPGRADES", "OPTIONS", "RESTART ARENA", "RESTART LEVEL", "MAIN MENU"]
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


func _send_pause_action(pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = &"pause"
	ev.pressed = pressed
	Input.parse_input_event(ev)
