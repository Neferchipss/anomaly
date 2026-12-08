extends Node3D
## Benchmark & off-mode probe spawned by screenshot_rig for task #16.
## Warms up GPU clocks, then measures 1080p Vulkan GPU/CPU/frame time across:
##   0: off (standard PBR, no compositor)
##   1: surface_only (comic 3-band + halftone spatial shader, no compositor)
##   2: low (comic spatial without halftone + Roberts Cross outline, no grain)
##   3: high (full comic: spatial + 45-deg halftone + Sobel outline + paper grain)
## Writes JSON results to res://proof_out/task-16-bench.json, then leaves mode OFF
## so the rig captures the exact 5 m "without comic effect" comparison PNG.

const ComicTestScript := preload("res://shaders/test/comic_test.gd")
const OUTPUT_PATH := "res://proof_out/task-16-bench.json"
const PRE_WARMUP_FRAMES := 40
const PHASE_WARMUP_FRAMES := 30
const SAMPLE_FRAMES := 90

const PHASE_NAMES: Array[String] = ["off", "surface_only", "low", "high"]

var _target: Node3D = null
var _pre_warmup: int = 0
var _phase: int = -1
var _phase_frame: int = 0
var _gpu_samples: Array[float] = []
var _cpu_samples: Array[float] = []
var _frame_samples: Array[float] = []
var _results: Dictionary = {}
var _prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED


func _ready() -> void:
	var parent_node: Node = get_parent()
	if is_instance_of(parent_node, ComicTestScript):
		_target = parent_node as Node3D
	if _target == null:
		return

	_prev_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# Warm up with full HIGH mode so all compute & spatial pipelines are compiled before timing.
	_target.call(&"apply_comic_mode", ComicTestScript.ComicMode.HIGH)


func _exit_tree() -> void:
	DisplayServer.window_set_vsync_mode(_prev_vsync)


func _process(delta: float) -> void:
	if _target == null or _phase >= PHASE_NAMES.size():
		return

	if _phase < 0:
		_pre_warmup += 1
		if _pre_warmup >= PRE_WARMUP_FRAMES:
			_start_phase(0)
		return

	_phase_frame += 1
	if _phase_frame > PHASE_WARMUP_FRAMES:
		var vp_rid: RID = get_viewport().get_viewport_rid()
		_gpu_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		_cpu_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		_frame_samples.append(delta * 1000.0)

	if _phase_frame >= PHASE_WARMUP_FRAMES + SAMPLE_FRAMES:
		_finish_phase()


func _start_phase(idx: int) -> void:
	_phase = idx
	_phase_frame = 0
	_gpu_samples.clear()
	_cpu_samples.clear()
	_frame_samples.clear()

	var world_env: WorldEnvironment = _target.get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	match idx:
		0: # off: standard PBR, no compositor
			_target.call(&"apply_comic_mode", ComicTestScript.ComicMode.OFF)
		1: # surface_only: spatial comic shader + halftone, no compositor
			_target.call(&"apply_comic_mode", ComicTestScript.ComicMode.HIGH)
			if world_env != null:
				world_env.compositor = null
		2: # low: Roberts Cross outline, no halftone, no grain
			_target.call(&"apply_comic_mode", ComicTestScript.ComicMode.LOW)
		3: # high: Sobel 3x3 outline + halftone + subtle paper grain
			_target.call(&"apply_comic_mode", ComicTestScript.ComicMode.HIGH)


func _finish_phase() -> void:
	var key: String = PHASE_NAMES[_phase]
	_results[key] = {
		"samples": _gpu_samples.size(),
		"gpu_median_ms": _median(_gpu_samples),
		"gpu_mean_ms": _mean(_gpu_samples),
		"cpu_median_ms": _median(_cpu_samples),
		"cpu_mean_ms": _mean(_cpu_samples),
		"frame_median_ms": _median(_frame_samples),
		"frame_mean_ms": _mean(_frame_samples),
	}

	if _phase + 1 < PHASE_NAMES.size():
		_start_phase(_phase + 1)
	else:
		_phase = PHASE_NAMES.size()
		# Leave OFF so the rig captures the matching "without comic effect" 5 m comparison frame.
		_target.call(&"apply_comic_mode", ComicTestScript.ComicMode.OFF)
		_write_report()


func _write_report() -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var win_size: Vector2i = DisplayServer.window_get_size()
	var payload: Dictionary = {
		"adapter": RenderingServer.get_video_adapter_name(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"viewport_size": [int(vp_size.x), int(vp_size.y)],
		"window_size": [win_size.x, win_size.y],
		"modes": _results,
	}

	var abs_path: String = ProjectSettings.globalize_path(OUTPUT_PATH)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var file: FileAccess = FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "  "))
		file.close()


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var copy: Array[float] = values.duplicate()
	copy.sort()
	var mid: int = copy.size() / 2
	if copy.size() % 2 == 1:
		return snappedf(copy[mid], 0.001)
	return snappedf((copy[mid - 1] + copy[mid]) * 0.5, 0.001)


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total: float = 0.0
	for v: float in values:
		total += v
	return snappedf(total / float(values.size()), 0.001)
