extends Node
## #837 proof: starts level 1 through `SceneLoader.go` from a menu-like scene, saves PNGs of the
## panel at its start, middle and the first frame of the level, and logs the longest frame time.
## Run windowed: godot --path game --rendering-driver vulkan res://ui/menu/proof/loading_panel_proof.tscn

const OUT_DIR := "user://loading_panel_proof"

var _loader: Node
var _progress: float = 0.0
var _shot_mid: bool = false
var _longest_ms: float = 0.0
var _last_us: int = 0
var _started: bool = false
var _frames_after_swap: int = -1


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_loader = get_tree().root.get_node(^"SceneLoader")
	_loader.progress_changed.connect(func(f: float) -> void: _progress = f)
	_loader.finished.connect(_on_finished)
	await get_tree().create_timer(1.0).timeout
	_started = true
	_last_us = Time.get_ticks_usec()
	_loader.go("res://levels/level1/level_1.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	_save("0_start")


func _process(_delta: float) -> void:
	if not _started:
		return
	var now: int = Time.get_ticks_usec()
	_longest_ms = maxf(_longest_ms, (now - _last_us) / 1000.0)
	_last_us = now
	if not _shot_mid and _progress >= 0.4:
		_shot_mid = true
		_save("1_mid")


func _on_finished(_path: String, _error: Error) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_save("2_first_frame")
	print("PROOF longest frame during load: %.1f ms" % _longest_ms)
	get_tree().quit()


func _save(label: String) -> void:
	var path: String = ProjectSettings.globalize_path(OUT_DIR).path_join(label + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("PROOF saved ", path, " progress=", _progress)
