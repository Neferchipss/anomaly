extends RefCounted
## Smoke test: every scene under ROOTS loads, instantiates and survives one frame
## in the tree without an engine error. proof/ and dev/ folders are skipped.

const ROOTS: Array[String] = [
	"res://levels", "res://enemies", "res://ui", "res://pickups", "res://vfx",
]
const SKIP_DIRS: Array[String] = ["proof", "dev"]
## Scenes that cannot be instantiated alone: path -> one-line reason.
const SKIP: Dictionary = {
	"res://levels/level5/l5_phase_proof.tscn":
		"screenshot driver, not shipped; run alone it segfaults Godot at exit (see #694)",
}
## Engine messages caused by running headless, not by the scene.
const IGNORED_ERRORS: Array[String] = [
	# HUD key prompts ask the display server for the keyboard layout.
	"keyboard_get_keycode_from_physical",
]

var _failed: Array[String] = []
## Holding every loaded scene keeps shared models and textures cached.
var _loaded: Array[PackedScene] = []


class ErrorCatcher extends Logger:
	var errors: PackedStringArray = PackedStringArray()
	var ignored_functions: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var what: String = rationale if not rationale.is_empty() else code
		for ignored: String in ignored_functions:
			if ignored == function:
				return
		_mutex.lock()
		errors.append("%s (%s:%d %s)" % [what, file, line, function])
		_mutex.unlock()


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_scene_loads_and_instantiates() -> void:
	var scenes: Array[String] = []
	for root: String in ROOTS:
		var before: int = scenes.size()
		_collect_scenes(root, scenes)
		if scenes.size() == before:
			fail("no scenes found under %s" % root)
	scenes.sort()

	var tree := Engine.get_main_loop() as SceneTree
	var catcher := ErrorCatcher.new()
	catcher.ignored_functions = IGNORED_ERRORS
	var start: int = Time.get_ticks_msec()
	var checked: int = 0

	# Flush what earlier suites left queued, so it is not blamed on the first scene.
	for i: int in 2:
		await tree.process_frame
	OS.add_logger(catcher)
	for path: String in scenes:
		if SKIP.has(path):
			print("  scene smoke: skipped %s (%s)" % [path, SKIP[path]])
			continue
		catcher.errors.clear()
		var problems: PackedStringArray = await _check_scene(tree, path)
		problems.append_array(catcher.errors)
		checked += 1
		if not problems.is_empty():
			fail("%s: %s" % [path, " | ".join(problems)])
	# Let deferred frees and one-shot sounds finish, then drop the cache.
	for i: int in 10:
		await tree.process_frame
	OS.remove_logger(catcher)
	_loaded.clear()

	print("  scene smoke: checked %d scenes in %d ms" % [checked, Time.get_ticks_msec() - start])


## Loads, instantiates and runs one scene for a frame. Engine errors are
## collected by the caller; this returns the problems Godot does not print.
func _check_scene(tree: SceneTree, path: String) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var packed := ResourceLoader.load(path, "PackedScene",
			ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		problems.append("failed to load")
		return problems
	_loaded.append(packed)

	var state: SceneState = packed.get_state()
	for node: int in state.get_node_count():
		for prop: int in state.get_node_property_count(node):
			if state.get_node_property_name(node, prop) == &"script" \
					and state.get_node_property_value(node, prop) == null:
				problems.append("null script on node %s" % state.get_node_path(node))

	if not packed.can_instantiate():
		problems.append("cannot be instantiated")
		return problems

	# Scenes may pause, slow time, grab the mouse or add siblings: undo all of it.
	var root_before: Array[Node] = tree.root.get_children()
	var paused: bool = tree.paused
	var time_scale: float = Engine.time_scale
	var mouse_mode: Input.MouseMode = Input.mouse_mode

	var instance: Node = packed.instantiate()
	if instance == null:
		problems.append("instantiate() returned null")
		return problems
	_check_scripts(instance, instance, problems)
	tree.root.add_child(instance)
	await tree.process_frame

	for child: Node in tree.root.get_children():
		if not root_before.has(child):
			tree.root.remove_child(child)
			child.free()
	tree.paused = paused
	Engine.time_scale = time_scale
	Input.mouse_mode = mouse_mode
	return problems


## A script with parse errors stays attached but cannot run.
func _check_scripts(scene_root: Node, node: Node, problems: PackedStringArray) -> void:
	var script := node.get_script() as Script
	if script != null and not script.can_instantiate():
		problems.append("broken script %s on node %s" % [
				script.resource_path, scene_root.get_path_to(node)])
	for child: Node in node.get_children():
		_check_scripts(scene_root, child, problems)


func _collect_scenes(dir_path: String, results: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		if file_name.ends_with(".tscn"):
			results.append(dir_path.path_join(file_name))
	for sub_dir: String in dir.get_directories():
		if not SKIP_DIRS.has(sub_dir):
			_collect_scenes(dir_path.path_join(sub_dir), results)
