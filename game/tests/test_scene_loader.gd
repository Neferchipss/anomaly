extends RefCounted
## #837: `SceneLoader.go` fades to the comic loading panel, loads on a background thread, fills the
## progress bar, swaps the scene and frees the panel. A missing path lands on the main menu path.

const TARGET := "res://tests/fixtures/scene_loader_target.tscn"
const CALL_SITES: Array[String] = [
	"res://ui/menu/main_menu.gd",
	"res://ui/level_clear/level_clear_screen.gd",
	"res://ui/death/death_screen.gd",
	"res://ui/pause/pause_menu.gd",
	"res://ui/ending/ending_screen.gd",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## The autoloads are not in the tree yet when the runner starts its first test.
func _ready_loader() -> Node:
	var tree: SceneTree = _tree()
	await tree.process_frame
	return tree.root.get_node_or_null(^"SceneLoader")


func _reset(tree: SceneTree) -> void:
	if tree.current_scene != null:
		tree.current_scene.free()
		tree.current_scene = null


func test_go_shows_the_panel_reports_progress_and_lands_on_the_target() -> void:
	var tree: SceneTree = _tree()
	var loader: Node = await _ready_loader()
	if loader == null:
		fail("SceneLoader autoload is not registered")
		return
	loader.set(&"force_panel", true)
	var seen: Array[float] = []
	loader.progress_changed.connect(func(f: float) -> void: seen.append(f))
	var error: Error = loader.go(TARGET)
	if error != OK:
		fail("go returned %s" % error_string(error))
	if loader.panel == null or not loader.panel.is_inside_tree():
		fail("the loading panel is not up right after go")
	else:
		var bar: ProgressBar = loader.panel.get_node("%Progress")
		if bar.value != 0.0:
			fail("the bar should start at 0, was %s" % bar.value)
		if loader.panel.get_node("%Tagline").text == "":
			fail("the panel has no tagline")
	await loader.finished
	loader.set(&"force_panel", false)
	if seen.is_empty() or not is_zero_approx(seen[0]) or not is_equal_approx(seen[-1], 1.0):
		fail("progress should run from 0 to 1, saw %s" % [seen])
	for i: int in range(1, seen.size()):
		if seen[i] < seen[i - 1]:
			fail("progress went backwards: %s" % [seen])
	if tree.current_scene == null or tree.current_scene.scene_file_path != TARGET:
		fail("current_scene should be the target")
	if loader.panel != null or loader.is_loading():
		fail("the panel is still referenced after the load")
	await tree.process_frame
	await tree.process_frame
	for child: Node in tree.root.get_children():
		if child is CanvasLayer and child.scene_file_path == "res://core/shader_warmup.tscn":
			fail("the panel was not freed")
	if tree.paused:
		fail("the tree is still paused")
	_reset(tree)


## The load fills the first part of the bar and the shader warm-up fills the rest.
func test_the_bar_only_moves_forward_through_load_and_warm_up() -> void:
	var tree: SceneTree = _tree()
	var loader: Node = await _ready_loader()
	if loader == null:
		fail("SceneLoader autoload is not registered")
		return
	loader.set(&"force_panel", true)
	var values: Array[float] = []
	loader.go(TARGET)
	var bar: ProgressBar = loader.panel.get_node("%Progress")
	bar.value_changed.connect(func(v: float) -> void: values.append(v))
	var at_load_end: Array[float] = []
	var on_progress := func(f: float) -> void:
		if is_equal_approx(f, 1.0):
			at_load_end.append(bar.value)
	loader.progress_changed.connect(on_progress)
	await loader.finished
	loader.progress_changed.disconnect(on_progress)
	loader.set(&"force_panel", false)
	for i: int in range(1, values.size()):
		if values[i] < values[i - 1]:
			fail("the bar went backwards: %s" % [values])
			break
	if at_load_end.is_empty() or at_load_end[0] >= 100.0:
		fail("the load alone should not fill the bar, was %s" % [at_load_end])
	if values.is_empty() or not is_equal_approx(values[-1], 100.0):
		fail("the bar should end full, saw %s" % [values])
	_reset(tree)


func test_a_missing_path_goes_to_the_main_menu_path_without_crashing() -> void:
	var tree: SceneTree = _tree()
	var loader: Node = await _ready_loader()
	if loader == null:
		fail("SceneLoader autoload is not registered")
		return
	loader.set(&"menu_path", TARGET)
	loader.set(&"force_panel", true)
	loader.go("res://does/not/exist.tscn")
	await loader.finished
	loader.set(&"force_panel", false)
	loader.set(&"menu_path", loader.get(&"MAIN_MENU_PATH"))
	if tree.current_scene == null or tree.current_scene.scene_file_path != TARGET:
		fail("a missing path should land on the main menu path")
	_reset(tree)


func test_a_missing_path_without_the_panel_also_goes_to_the_menu() -> void:
	var tree: SceneTree = _tree()
	var loader: Node = await _ready_loader()
	if loader == null:
		fail("SceneLoader autoload is not registered")
		return
	loader.set(&"menu_path", TARGET)
	loader.go("res://does/not/exist.tscn")
	await tree.process_frame
	await tree.process_frame
	loader.set(&"menu_path", loader.get(&"MAIN_MENU_PATH"))
	if tree.current_scene == null or tree.current_scene.scene_file_path != TARGET:
		fail("headless fallback should land on the menu path")
	_reset(tree)


func test_no_call_site_changes_a_level_with_change_scene_to_file() -> void:
	for path: String in CALL_SITES:
		var text: String = FileAccess.get_file_as_string(path)
		if text == "":
			fail("cannot read %s" % path)
		elif text.contains("change_scene_to_file"):
			fail("%s still calls change_scene_to_file" % path)
		elif not text.contains("SceneLoader.go"):
			fail("%s does not go through SceneLoader.go" % path)
