extends Node
## #837 proof: opens the real main menu, starts level 1 from it, saves PNGs of the panel at its
## start, middle and the first frame of the level, and prints the longest frame during the load.
## Run windowed: godot --path game --rendering-driver vulkan res://ui/menu/proof/loading_panel_proof.tscn

const OUT_DIR := "res://proof_out"
const MENU := "res://ui/menu/main_menu.tscn"
const LEVEL := "res://levels/level1/level_1.tscn"
## Quits even if the load never finishes, so a capture run cannot hang.
const TIMEOUT_SEC := 90.0

var _loader: Node
var _progress: float = 0.0
var _timing: bool = false
var _shot_start: bool = false
var _shot_mid: bool = false
var _longest_ms: float = 0.0
var _last_us: int = 0
var _frame_ms: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	get_tree().create_timer(TIMEOUT_SEC, true, false, true).timeout.connect(get_tree().quit.bind(1))
	_loader = get_tree().root.get_node(^"SceneLoader")
	_loader.progress_changed.connect(func(f: float) -> void: _progress = f)
	_loader.finished.connect(_on_finished)
	_start_from_menu.call_deferred()


## The menu becomes the current scene, so the level swap frees it and leaves this node alive.
func _start_from_menu() -> void:
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await get_tree().create_timer(1.5).timeout
	_last_us = Time.get_ticks_usec()
	_timing = true
	menu.call(&"launch_scene", LEVEL)


func _process(_delta: float) -> void:
	if not _timing:
		return
	var now: int = Time.get_ticks_usec()
	_frame_ms = (now - _last_us) / 1000.0
	_longest_ms = maxf(_longest_ms, _frame_ms)
	_last_us = now
	var scene: Node = get_tree().current_scene
	if _frame_ms > 100.0:
		print("PROOF long frame %.0f ms, progress=%.2f, scene=%s" % [_frame_ms, _progress, scene.name if scene != null else &"-"])
	var panel: Node = _loader.get(&"panel")
	if panel == null:
		return
	if not _shot_start and (panel.get_node(^"Panel") as Control).modulate.a >= 0.99:
		_shot_start = true
		_save("task-837-0-start")
	elif _shot_start and not _shot_mid and _progress >= 0.3:
		_shot_mid = true
		_save("task-837-1-mid")


func _on_finished(_path: String, _error: Error) -> void:
	_timing = false
	await get_tree().process_frame
	await get_tree().process_frame
	await _save("task-837-2-level")
	print("PROOF longest frame during load: %.1f ms" % _longest_ms)
	get_tree().quit()


func _save(label: String) -> void:
	# The image is the last drawn frame; wait so it shows the bar as it is now.
	await RenderingServer.frame_post_draw
	var path: String = ProjectSettings.globalize_path(OUT_DIR).path_join(label + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("PROOF saved ", path, " progress=", _progress)
	# Writing the PNG is not part of the load.
	_last_us = Time.get_ticks_usec()
