extends Node
## #2140: each preset's frame time on this machine, in the busiest arena stand-in the first-launch probe uses.
## Run through `agent-tools capture` (`tools/shots/task-2140.json`), or rendered:
##   godot --path game res://tools/perf/quality_table.tscn
## Writes `tools/perf/quality_table.md` and a picture per row to `res://proof_out/`, then quits.

const ProbeScript := preload("res://ui/options/quality_probe.gd")
const FRAMES := 240
const WARMUP := 90


const SIZE := Vector2i(1920, 1080)
const OUT := "res://tools/perf/quality_table.md"


func _ready() -> void:
	# The screenshot rig caps frames; the probe measures render time, but the run should be short.
	await get_tree().process_frame
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proof_out"))
	# The probe as the game runs it, timed.
	var probe: Node = ProbeScript.new()
	add_child(probe)
	var t0: int = Time.get_ticks_msec()
	await probe.call(&"load_arena")
	var t1: int = Time.get_ticks_msec()
	var pick: RefCounted = await probe.call(&"run")
	var lines: Array[String] = ["# Quality presets: frame time in the busiest arena (#2140)", "",
			"First-launch probe at %s: load %d ms (behind the splash), measure %d ms, choice '%s', medians %s." % [
			get_window().size, t1 - t0, Time.get_ticks_msec() - t1, pick.get(&"choice"), pick.get(&"medians")], ""]

	await probe.call(&"load_arena")
	probe.call(&"build", probe.get(&"_arena_scene"))
	var view: SubViewport = probe.get(&"_view")
	view.size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	lines.append_array(["%s, %dx%d, hidden stand-in of l3_a1_slanted_bazaar with its biggest wave. Render time only (no AI or physics)."
			% [RenderingServer.get_video_adapter_name(), SIZE.x, SIZE.y], "",
			"| Preset | Render scale | Render ms (median) | Render ms (95th) | Whole frame ms, v-sync off (median) |",
			"|---|---|---|---|---|"])
	for preset: String in ["high", "low"]:
		for scale: int in [100, 70]:
			probe.call(&"apply_preset", preset)
			view.scaling_3d_scale = scale / 100.0
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 100 else Viewport.SCALING_3D_MODE_BILINEAR
			var times := PackedFloat64Array()
			var wall := PackedFloat64Array()
			var last: int = Time.get_ticks_usec()
			for i: int in range(WARMUP + FRAMES):
				await get_tree().process_frame
				var now: int = Time.get_ticks_usec()
				if i >= WARMUP:
					times.append(probe.call(&"frame_ms"))
					wall.append((now - last) / 1000.0)
				last = now
			times.sort()
			wall.sort()
			lines.append("| %s | %d %% | %.2f | %.2f | %.2f |" % [preset, scale, times[times.size() / 2],
					times[int(times.size() * 0.95)], wall[wall.size() / 2]])
			view.get_texture().get_image().save_png("res://proof_out/task-2140-%s-%d.png" % [preset, scale])
	var file: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	get_tree().quit()
