extends Node
## #2140, added under the root by `Settings.shared()` in a real run: on the very first launch it picks the
## quality preset behind the splash, and during play it feeds `render_scale_watch.gd`. Silent either way.

const ProbeScript := preload("res://ui/options/quality_probe.gd")
const WatchScript := preload("res://ui/options/render_scale_watch.gd")
const MENU_PATH := "res://ui/menu/main_menu.tscn"
## Screens slower than this, or a frame cap this low, make long frames on purpose.
const MIN_HZ := 50

var settings: RefCounted

var _watch := WatchScript.new()
var _last_us: int = 0
var _probing: bool = false


## Not for tools, proofs or the smoke test: their timings and pictures must stay as they set them.
static func attach(owner_settings: RefCounted) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or "--smoke" in OS.get_cmdline_user_args():
		return
	for arg: String in OS.get_cmdline_args():
		if arg.contains("res://tools/") or arg.contains("/proof") or arg.contains("/dev/"):
			return
	var node: Node = load("res://ui/options/auto_quality.gd").new()
	node.name = "AutoQuality"
	node.set(&"settings", owner_settings)
	tree.root.add_child.call_deferred(node)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings.get(&"first_run") and not OS.has_feature("web"):
		_probe()


func _probe() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or scene.scene_file_path != MENU_PATH:
		return
	_probing = true
	var probe: Node = ProbeScript.new()
	add_child(probe)
	# A player already past the title is not made to wait or stutter: try again next launch.
	if await probe.call(&"load_arena") and get_tree().current_scene == scene and not _loading():
		var pick: RefCounted = await probe.call(&"run")
		if pick.get(&"choice") != "":
			settings.call(&"set_auto", &"quality", pick.get(&"choice"))
	probe.queue_free()
	_probing = false


func _process(_delta: float) -> void:
	# The wall clock: `delta` is scaled by hit-stop and clamped on long frames.
	var now: int = Time.get_ticks_usec()
	var frame_s: float = (now - _last_us) / 1000000.0 if _last_us > 0 else 0.0
	_last_us = now
	_watch.tick(frame_s, _blocked(), settings)


func _loading() -> bool:
	var loader: Node = get_tree().root.get_node_or_null(^"SceneLoader")
	return loader != null and loader.call(&"is_loading")


## Only play counts: not menus, pauses, loads or a window in the background.
func _blocked() -> bool:
	if _probing or get_tree().paused or _loading() or not get_window().has_focus():
		return true
	if Engine.max_fps > 0 and Engine.max_fps < MIN_HZ:
		return true
	var hz: float = DisplayServer.screen_get_refresh_rate()
	if hz > 0.0 and hz < MIN_HZ:
		return true
	return get_tree().get_first_node_in_group(&"player") == null
