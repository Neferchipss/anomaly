extends RefCounted

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const MainMenuScript := preload("res://ui/menu/main_menu.gd")
const EMPTY_SAVE := "user://test_main_menu_empty.cfg"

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
	if title_label == null or title_label.text != "DEADPUMP":
		fail("expected masthead TitleLabel 'DEADPUMP', got '%s'" % (title_label.text if title_label != null else "null"))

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
	var level_btn: Control = menu.get_node("%LevelSelectButton") as Control
	var upgrades_btn: Control = menu.get_node("%UpgradesButton") as Control
	var expected_order: Array[Control] = [play_btn, level_btn, upgrades_btn, demos_btn, options_btn, quit_btn]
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

	# Options opens the full OptionsMenu screen; closing it restores focus to OptionsButton.
	options_btn.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.OPTIONS:
		fail("OptionsButton did not open Options")
	var options_menu: OptionsMenu = menu.get_node("%OptionsMenu") as OptionsMenu
	if not options_menu.is_open():
		fail("OptionsButton should open the OptionsMenu screen")
	options_menu.close()
	await (Engine.get_main_loop() as SceneTree).process_frame
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE or not options_btn.has_focus():
		fail("closing Options did not return to the main panel and restore focus")

	# Quit button emits quit_requested cleanly.
	var quit_fired: Array[bool] = [false]
	menu.connect("quit_requested", func() -> void: quit_fired[0] = true)
	quit_btn.pressed.emit()
	if not quit_fired[0]:
		fail("QuitButton did not emit quit_requested")

	_despawn(menu)


func test_play_and_demo_scenes_load_cleanly() -> void:
	# An empty save of its own: earlier tests in the run complete levels in the shared one,
	# and then PLAY reads CONTINUE and starts a later level (#835).
	var menu: Control = await _spawn_menu(_empty_progress())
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

	menu.call("open_demos")
	await tree.process_frame
	if left_col.get_rect().intersects(demos_panel.get_rect()):
		fail("LeftColumn %s overlaps DemosPanel %s" % [left_col.get_rect(), demos_panel.get_rect()])
	if demos_panel.get_rect().intersects(footer_bar.get_rect()):
		fail("DemosPanel %s overlaps FooterBar %s" % [demos_panel.get_rect(), footer_bar.get_rect()])

	_despawn(menu)


func _spawn_menu(save: Progress = null) -> Control:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	if save != null:
		menu.set("progress", save)
	tree.root.add_child(menu)
	await tree.process_frame
	return menu


func _empty_progress() -> Progress:
	if FileAccess.file_exists(EMPTY_SAVE):
		DirAccess.remove_absolute(EMPTY_SAVE)
	return Progress.new(EMPTY_SAVE)


func _despawn(menu: Node) -> void:
	if menu.get_parent() != null:
		menu.get_parent().remove_child(menu)
	menu.free()
