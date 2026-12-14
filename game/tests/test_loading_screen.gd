extends RefCounted
## #2034: the loading screen shows the level's picture and plates, draws the progress as a weld with a
## spark at its tip, and the bar keeps moving through the scene swap (it never sits still at the end).
## The level select is its own scene, with a picture card per level.

const TARGET := "res://tests/fixtures/scene_loader_target.tscn"
const SAVE := "user://test_loading_screen_progress.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_the_screen_shows_level_name_plates_and_a_weld_that_follows_the_bar() -> void:
	var screen: LoadingScreen = (load(LoadingScreen.SCENE_PATH_LOADING) as PackedScene).instantiate()
	_tree().root.add_child(screen)
	screen.show_level({"number": 3, "name": "Outpost into the Factory"})
	var number: PlateLabel = screen.get_node("%LevelNumber")
	var title: PlateLabel = screen.get_node("%LevelName")
	if number.text != "LEVEL 3" or title.text != "OUTPOST INTO THE FACTORY":
		fail("plates read '%s' / '%s'" % [number.text, title.text])
	if not number.visible or not title.visible:
		fail("the plates should show for a level")
	var weld: WeldBar = screen.get_node("%Weld")
	screen.set_progress(0.35)
	await _tree().process_frame
	if not is_equal_approx(weld.value, 0.35):
		fail("the weld should be at 0.35, is %s" % weld.value)
	if weld.heat <= 0.0:
		fail("no spark at the tip while the weld moves")
	screen.show_level({})
	if number.visible or title.visible:
		fail("no plates without a level")
	screen.free()


## A scene swap blocks the frames after it: the weld creeps on its own, never past the bar plus a little,
## never backwards, and it is full the moment the bar is.
func test_the_weld_creeps_while_the_bar_waits_and_never_runs_ahead_or_back() -> void:
	var screen: LoadingScreen = (load(LoadingScreen.SCENE_PATH_LOADING) as PackedScene).instantiate()
	_tree().root.add_child(screen)
	var weld: WeldBar = screen.get_node("%Weld")
	screen.set_progress(0.6)
	await _tree().process_frame
	var seen: Array[float] = []
	for _i: int in range(40):
		screen._process(0.1)
		seen.append(weld.value)
	for i: int in range(1, seen.size()):
		if seen[i] < seen[i - 1]:
			fail("the weld went backwards: %s" % [seen])
			break
	if seen[-1] <= 0.6:
		fail("the weld froze at 0.6 while waiting, ends at %s" % seen[-1])
	if seen[-1] > 0.6 + LoadingScreen.CREEP_MAX + 0.0001:
		fail("the weld ran ahead of the bar to %s" % seen[-1])
	screen.set_progress(1.0)
	screen._process(0.016)
	if not is_equal_approx(weld.value, 1.0):
		fail("a full bar should be a full weld, is %s" % weld.value)
	screen.free()


func test_the_bar_steps_through_the_scene_swap_up_to_full() -> void:
	var tree: SceneTree = _tree()
	await tree.process_frame
	var loader: Node = tree.root.get_node(^"SceneLoader")
	loader.set(&"force_panel", true)
	var values: Array[float] = []
	loader.go(TARGET)
	var bar: ProgressBar = loader.panel.get_node("%Progress")
	bar.value_changed.connect(func(v: float) -> void: values.append(v))
	await loader.finished
	loader.set(&"force_panel", false)
	for step: float in [100.0 * loader.LOAD_SHARE, 100.0 * loader.SWAP_SHARE, 100.0 * loader.BUILT_SHARE, 100.0]:
		var found := false
		for v: float in values:
			found = found or is_equal_approx(v, step)
		if not found:
			fail("the bar never showed %s, saw %s" % [step, values])
	if tree.current_scene != null:
		tree.current_scene.free()
		tree.current_scene = null


func test_the_level_select_is_its_own_scene_with_a_picture_card_per_level() -> void:
	var tree: SceneTree = _tree()
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", Progress.FORMAT)
	cfg.set_value("level_1", "completed", true)
	cfg.set_value("level_1", "best_time", 161.4)
	cfg.save(SAVE)
	var menu: Control = (load("res://ui/menu/main_menu.tscn") as PackedScene).instantiate() as Control
	menu.set("allow_scene_change", false)
	menu.set("progress", Progress.new(SAVE))
	tree.root.add_child(menu)
	await tree.process_frame
	menu.call(&"open_levels")
	await tree.process_frame
	var panel: Node = menu.get_node("%LevelsPanel")
	if not panel is LevelSelect or panel.scene_file_path != "res://ui/levels/level_select.tscn":
		fail("the level select should be the scene res://ui/levels/level_select.tscn, got %s" % panel.scene_file_path)
	else:
		var select: LevelSelect = panel as LevelSelect
		var rows: Array[Node] = select.rows()
		if rows.size() != 4 or rows != menu.get_node("%LevelsList").get_children():
			fail("the scene's list and the menu's %LevelsList should be the same four cards")
		else:
			var first: Control = rows[0] as Control
			var locked: Control = rows[3] as Control
			if not first.has_focus():
				fail("the first open level should hold focus")
			var plate: PlateArt = first.get(&"_plate")
			if plate.kind != &"powered" or not plate.glow:
				fail("the chosen card should be powered and glowing, is %s / %s" % [plate.kind, plate.glow])
			var shut: PlateArt = locked.get(&"_plate")
			if shut.kind != &"shut" or shut.glow:
				fail("a locked card should be shut and dark, is %s / %s" % [shut.kind, shut.glow])
			var glowing: int = 0
			for row: Node in rows:
				if (row.get(&"_plate") as PlateArt).glow:
					glowing += 1
			if glowing != 1:
				fail("exactly one card should glow, %d do" % glowing)
	menu.get_parent().remove_child(menu)
	menu.free()
	DirAccess.remove_absolute(SAVE)
