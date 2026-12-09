extends RefCounted

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const MainMenuScript := preload("res://ui/menu/main_menu.gd")
const TuningScript := preload("res://core/tuning.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_project_main_scene_is_the_menu() -> void:
	var main_scene: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main_scene != "res://ui/menu/main_menu.tscn":
		fail("application/run/main_scene must be the main menu, got '%s'" % main_scene)


func test_main_menu_masthead_and_initial_focus() -> void:
	var menu: Control = await _spawn_menu()

	var title_label: Label = menu.get_node("%TitleLabel") as Label
	if title_label == null or title_label.text != "ANOMALY":
		fail("expected masthead TitleLabel 'ANOMALY', got '%s'" % (title_label.text if title_label != null else "null"))

	var play_btn: Button = menu.get_node("%PlayButton") as Button
	var demos_btn: Button = menu.get_node("%DemosButton") as Button
	var options_btn: Button = menu.get_node("%OptionsButton") as Button
	var quit_btn: Button = menu.get_node("%QuitButton") as Button

	for btn: Button in [play_btn, demos_btn, options_btn, quit_btn]:
		if btn == null:
			fail("missing primary menu button")
			_despawn(menu)
			return
		if btn.focus_mode != Control.FOCUS_ALL:
			fail("%s must have FOCUS_ALL for keyboard/gamepad navigation" % btn.name)

	if not play_btn.has_focus():
		fail("PlayButton should have initial focus when MainMenu opens")
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE:
		fail("expected Subpanel.NONE on initial open")

	_despawn(menu)


func test_primary_focus_navigation_and_subpanels() -> void:
	var menu: Control = await _spawn_menu()
	menu.set("allow_quit", false)
	var play_btn: Control = menu.get_node("%PlayButton") as Control
	var demos_btn: Button = menu.get_node("%DemosButton") as Button
	var options_btn: Button = menu.get_node("%OptionsButton") as Button
	var quit_btn: Button = menu.get_node("%QuitButton") as Button

	# Verify full vertical focus neighbor wrap-around for keyboard/gamepad D-pad & stick.
	var expected_order: Array[Control] = [play_btn, demos_btn, options_btn, quit_btn]
	for i: int in range(expected_order.size()):
		var cur: Control = expected_order[i]
		var want_next: Control = expected_order[(i + 1) % expected_order.size()]
		var want_prev: Control = expected_order[(i - 1 + expected_order.size()) % expected_order.size()]
		var got_next: Control = cur.find_valid_focus_neighbor(SIDE_BOTTOM)
		var got_prev: Control = cur.find_valid_focus_neighbor(SIDE_TOP)
		if got_next != want_next:
			fail("%s bottom neighbor expected %s, got %s" % [cur.name, want_next.name, got_next.name if got_next else "null"])
		if got_prev != want_prev:
			fail("%s top neighbor expected %s, got %s" % [cur.name, want_prev.name, got_prev.name if got_prev else "null"])

	# Open Demos / Arenas subpanel and verify focus enters first playable scene button.
	demos_btn.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.DEMOS:
		fail("DemosButton did not open Demos subpanel")
	var demos_list: VBoxContainer = menu.get_node("%DemosList") as VBoxContainer
	if demos_list.get_child_count() == 0:
		fail("DemosList has zero playable scenes")
	elif not (demos_list.get_child(0) as Control).has_focus():
		fail("opening Demos subpanel should focus the first demo button")

	# Back button closes Demos and restores focus to DemosButton.
	(menu.get_node("%DemosBackButton") as Button).pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE:
		fail("DemosBackButton did not return to main panel")
	if not demos_btn.has_focus():
		fail("closing Demos should restore focus to DemosButton")

	# Open Options subpanel and verify focus enters SensSlider.
	options_btn.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.OPTIONS:
		fail("OptionsButton did not open Options subpanel")
	var sens_slider: HSlider = menu.get_node("%SensSlider") as HSlider
	if not sens_slider.has_focus():
		fail("opening Options subpanel should focus SensSlider")

	# Verify Options vertical focus chain: Sens -> FOV -> Stick -> Reset -> Back -> Sens.
	var fov_slider: Control = menu.get_node("%FovSlider") as Control
	var stick_slider: Control = menu.get_node("%StickSlider") as Control
	var reset_btn: Control = menu.get_node("%ResetOptionsButton") as Control
	var opt_back_btn: Button = menu.get_node("%OptionsBackButton") as Button
	if sens_slider.find_valid_focus_neighbor(SIDE_BOTTOM) != fov_slider:
		fail("SensSlider bottom neighbor should be FovSlider")
	if fov_slider.find_valid_focus_neighbor(SIDE_BOTTOM) != stick_slider:
		fail("FovSlider bottom neighbor should be StickSlider")
	if stick_slider.find_valid_focus_neighbor(SIDE_BOTTOM) != reset_btn:
		fail("StickSlider bottom neighbor should be ResetOptionsButton")
	if reset_btn.find_valid_focus_neighbor(SIDE_BOTTOM) != opt_back_btn:
		fail("ResetOptionsButton bottom neighbor should be OptionsBackButton")

	opt_back_btn.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE or not options_btn.has_focus():
		fail("OptionsBackButton did not close Options and restore focus")

	# Quit button emits quit_requested cleanly.
	var quit_fired: Array[bool] = [false]
	menu.connect("quit_requested", func() -> void: quit_fired[0] = true)
	quit_btn.pressed.emit()
	if not quit_fired[0]:
		fail("QuitButton did not emit quit_requested")

	_despawn(menu)


func test_options_sync_live_to_tune_data_and_reset() -> void:
	var saved_sens: float = Tune.data.player_mouse_sensitivity_deg
	var saved_fov: float = Tune.data.player_fov_deg
	var saved_stick: float = Tune.data.player_stick_look_speed_deg

	var menu: Control = await _spawn_menu()
	menu.call("open_options")
	await (Engine.get_main_loop() as SceneTree).process_frame

	var sens_slider: HSlider = menu.get_node("%SensSlider") as HSlider
	var fov_slider: HSlider = menu.get_node("%FovSlider") as HSlider
	var stick_slider: HSlider = menu.get_node("%StickSlider") as HSlider
	var sens_label: Label = menu.get_node("%SensValueLabel") as Label
	var fov_label: Label = menu.get_node("%FovValueLabel") as Label

	sens_slider.value = 0.27
	fov_slider.value = 82.0
	stick_slider.value = 250.0

	if not is_equal_approx(Tune.data.player_mouse_sensitivity_deg, 0.27):
		fail("expected Tune.data.player_mouse_sensitivity_deg=0.27, got %.3f" % Tune.data.player_mouse_sensitivity_deg)
	if not is_equal_approx(Tune.data.player_fov_deg, 82.0):
		fail("expected Tune.data.player_fov_deg=82.0, got %.2f" % Tune.data.player_fov_deg)
	if not is_equal_approx(Tune.data.player_stick_look_speed_deg, 250.0):
		fail("expected Tune.data.player_stick_look_speed_deg=250.0, got %.2f" % Tune.data.player_stick_look_speed_deg)
	if not sens_label.text.begins_with("0.27"):
		fail("expected SensValueLabel to show 0.27, got '%s'" % sens_label.text)
	if not fov_label.text.begins_with("82°"):
		fail("expected FovValueLabel to show 82°, got '%s'" % fov_label.text)

	(menu.get_node("%ResetOptionsButton") as Button).pressed.emit()
	var defaults := TuningScript.new()
	if not is_equal_approx(Tune.data.player_mouse_sensitivity_deg, defaults.player_mouse_sensitivity_deg):
		fail("Reset did not restore default mouse sensitivity")
	if not is_equal_approx(Tune.data.player_fov_deg, defaults.player_fov_deg):
		fail("Reset did not restore default FOV")
	if not is_equal_approx(Tune.data.player_stick_look_speed_deg, defaults.player_stick_look_speed_deg):
		fail("Reset did not restore default stick look speed")

	Tune.data.player_mouse_sensitivity_deg = saved_sens
	Tune.data.player_fov_deg = saved_fov
	Tune.data.player_stick_look_speed_deg = saved_stick
	_despawn(menu)


func test_play_and_demo_scenes_load_cleanly() -> void:
	var menu: Control = await _spawn_menu()
	menu.set("allow_scene_change", false)

	var play_path: String = String(menu.call("get_play_scene_path"))
	if not play_path.ends_with("levels/level1/level_1.tscn"):
		fail("Play scene should resolve to levels/level1/level_1.tscn, got '%s'" % play_path)

	var launched: Array[String] = []
	menu.connect("scene_launch_requested", func(path: String) -> void: launched.append(path))
	(menu.get_node("%PlayButton") as Button).pressed.emit()
	if launched.size() != 1 or launched[0] != play_path:
		fail("PlayButton did not request launching '%s'" % play_path)

	var demos: Array[Dictionary] = menu.call("get_available_demos")
	if demos.size() < 2:
		fail("expected at least 2 playable demo scenes in Demos / Arenas, got %d" % demos.size())

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for entry: Dictionary in demos:
		var path: String = String(entry["path"])
		var err: Error = menu.call("launch_scene", path)
		if err != OK:
			fail("launch_scene failed for %s (err=%d)" % [path, err])
			continue
		var packed: Resource = ResourceLoader.load(path)
		if not (packed is PackedScene):
			fail("scene %s did not load as PackedScene" % path)
			continue
		var inst: Node = (packed as PackedScene).instantiate()
		tree.root.add_child(inst)
		await tree.process_frame
		if not inst.is_inside_tree():
			fail("instantiated scene %s failed to stay in tree" % path)
		tree.root.remove_child(inst)
		inst.free()

	_despawn(menu)


func test_menu_layout_fits_1280x720_without_overlap() -> void:
	var menu: Control = await _spawn_menu()
	var menu_root: Control = menu.get_node("%MenuRoot") as Control
	menu_root.size = Vector2(1280.0, 720.0)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree

	var left_col: Control = menu_root.get_node("LeftColumn") as Control
	var footer_bar: Control = menu_root.get_node("FooterBar") as Control
	var demos_panel: Control = menu.get_node("%DemosPanel") as Control
	var options_panel: Control = menu.get_node("%OptionsPanel") as Control

	menu.call("open_demos")
	await tree.process_frame
	if left_col.get_rect().intersects(demos_panel.get_rect()):
		fail("LeftColumn %s overlaps DemosPanel %s" % [left_col.get_rect(), demos_panel.get_rect()])
	if demos_panel.get_rect().intersects(footer_bar.get_rect()):
		fail("DemosPanel %s overlaps FooterBar %s" % [demos_panel.get_rect(), footer_bar.get_rect()])

	menu.call("open_options")
	await tree.process_frame
	if left_col.get_rect().intersects(options_panel.get_rect()):
		fail("LeftColumn %s overlaps OptionsPanel %s" % [left_col.get_rect(), options_panel.get_rect()])
	if options_panel.get_rect().intersects(footer_bar.get_rect()):
		fail("OptionsPanel %s overlaps FooterBar %s" % [options_panel.get_rect(), footer_bar.get_rect()])

	_despawn(menu)


func _spawn_menu() -> Control:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	tree.root.add_child(menu)
	await tree.process_frame
	return menu


func _despawn(menu: Node) -> void:
	if menu.get_parent() != null:
		menu.get_parent().remove_child(menu)
	menu.free()
