extends Node
## Autoload (#837). `go(path)` fades to the comic loading panel (the #788 `ShaderWarmup` cover),
## loads the scene on a background thread, fills the ink bar from the load progress, swaps the
## scene, then hands over to the shader warm-up. Replaces a frozen, synchronous scene change.

const MAIN_MENU_PATH := "res://ui/menu/main_menu.tscn"
## The loading cover (#2034): a picture of the level, its plates, a tip and a weld for the progress.
const LOADING_SCENE_PATH := "res://ui/loading/loading_screen.tscn"
## Part of the bar the load fills. The shader warm-up fills the rest.
const LOAD_SHARE := 0.6
## Steps after the load, so the bar still moves while the scene is built (that blocks a frame or two).
const SWAP_SHARE := 0.64
const BUILT_SHARE := 0.7
## The panel stays up at least this long, so a tip can be read.
const MIN_SHOW_SEC := 2.5
const MENU_SCRIPT_PATH := "res://ui/menu/main_menu.gd"

## Tests set this to show the panel on the headless runner. Normally the panel is skipped there.
var force_panel: bool = false

## Where a failed load goes. Tests point it at a small scene.
var menu_path: String = MAIN_MENU_PATH
## The panel while a load runs, else null.
var panel: Node = null

signal progress_changed(fraction: float)
signal finished(path: String, error: Error)


func panel_enabled() -> bool:
	return force_panel or ShaderWarmup.should_run()


func is_loading() -> bool:
	return panel != null


## {number, name} of a level scene, from the main menu catalog. Empty if it is not a level.
static func level_title(path: String) -> Dictionary:
	var menu: GDScript = load(MENU_SCRIPT_PATH)
	var catalog: Array = menu.get(&"LEVEL_CATALOG") if menu != null else []
	for i: int in range(catalog.size()):
		if String(catalog[i].get("path", "")) == path:
			return {"number": i + 1, "name": String(catalog[i].get("name", ""))}
	return {}


## Starts the load of `path` behind the panel. Returns OK when it has started (or, without the
## panel, when the plain change succeeded). A path that does not exist goes to the main menu.
func go(path: String) -> Error:
	if panel != null:
		return ERR_BUSY
	var tree: SceneTree = get_tree()
	if not panel_enabled():
		if not ResourceLoader.exists(path):
			push_error("SceneLoader: scene not found: %s, going to the main menu" % path)
			return tree.change_scene_to_file(menu_path)
		return tree.change_scene_to_file(path)
	var target: String = path
	if not ResourceLoader.exists(target):
		push_error("SceneLoader: scene not found: %s, going to the main menu" % path)
		target = menu_path
	# Read the device before the old scene (and its tracker) goes.
	var gamepad: bool = InputGlyphs.using_gamepad(tree)
	panel = (load(LOADING_SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(panel)
	_run(target, gamepad)
	return OK


func _run(path: String, gamepad: bool) -> void:
	var tree: SceneTree = get_tree()
	var cover: Node = panel
	var shown_at: int = Time.get_ticks_msec()
	cover.call(&"show_level", level_title(path))
	cover.call(&"start_tips", LoadingTips.owned_tools(Progress.shared()), gamepad)
	tree.paused = true
	cover.call(&"set_active", true)
	cover.call(&"set_progress", 0.0)
	progress_changed.emit(0.0)
	# Fade in; the panel reaches the screen before the thread starts.
	await cover.call(&"fade_in")
	var packed: PackedScene = await _load_threaded(path, cover)
	if packed == null and path != menu_path:
		push_error("SceneLoader: could not load %s, going to the main menu" % path)
		packed = await _load_threaded(menu_path, cover)
	var error: Error = ERR_CANT_OPEN
	if packed != null:
		# Building the scene blocks the next frame or two: draw the step first so the weld has moved.
		cover.call(&"set_progress", SWAP_SHARE)
		await tree.process_frame
		error = tree.change_scene_to_packed(packed)
	if error == OK:
		await tree.scene_changed
		cover.call(&"set_progress", BUILT_SHARE)
		# Last under the root, so the panel sees input before the level does.
		tree.root.move_child(cover, -1)
		await tree.process_frame
		# The panel is only up when warm-ups run (or a test forces both).
		await cover.call(&"warm_up", tree.current_scene)
	cover.call(&"set_progress", 1.0)
	# Wall clock, not a SceneTreeTimer: that counts frame deltas and can fire early after a long frame.
	while Time.get_ticks_msec() - shown_at < int(MIN_SHOW_SEC * 1000.0):
		await tree.process_frame
	cover.call(&"set_active", false)
	# A focus or pad loss during the warm-up opens the level's pause card: stay paused behind it.
	tree.paused = _pause_card_open()
	panel = null
	cover.queue_free()
	finished.emit(path, error)


func _pause_card_open() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"pause_menu"):
		if node.call(&"is_menu_open"):
			return true
	return false


func _load_threaded(path: String, cover: Node) -> PackedScene:
	var tree: SceneTree = get_tree()
	if ResourceLoader.load_threaded_request(path) != OK:
		return null
	var progress: Array = []
	var status: int = ResourceLoader.load_threaded_get_status(path, progress)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var fraction: float = progress[0] if progress.size() > 0 else 0.0
		cover.call(&"set_progress", fraction * LOAD_SHARE)
		progress_changed.emit(fraction)
		await tree.process_frame
		status = ResourceLoader.load_threaded_get_status(path, progress)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	cover.call(&"set_progress", LOAD_SHARE)
	progress_changed.emit(1.0)
	return ResourceLoader.load_threaded_get(path) as PackedScene
