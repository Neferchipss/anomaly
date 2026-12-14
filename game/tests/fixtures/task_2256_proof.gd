extends Node3D
## #2256 proof: the Slanted Bazaar as the player gets it, plus the average render time of whatever the rig's camera
## sees first (printed once, for the before/after frame time).

## Rendered frames: the rig's `initial_settle_frames` counts physics ticks, twice as many as frames at its 30 fps.
const WARMUP := 40
const SAMPLES := 90

var _frames := 0
var _cpu := 0.0
var _gpu := 0.0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames <= WARMUP or _frames > WARMUP + SAMPLES:
		return
	var rid: RID = get_viewport().get_viewport_rid()
	_cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if _frames == WARMUP + SAMPLES:
		var out := FileAccess.open("res://proof_out/task-2256-frame.txt", FileAccess.WRITE)
		out.store_line("frame time (first view): cpu %.2f ms, gpu %.2f ms, draws %d" % [
			_cpu / SAMPLES, _gpu / SAMPLES,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
