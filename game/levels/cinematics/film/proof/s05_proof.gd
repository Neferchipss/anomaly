extends Node3D
## Proof for #2200, run by the screenshot rig: plays each shot by its `shot` animation at 1920x1080, saves its
## start, middle and end frame to proof_out, then plays it in real time and prints the frame times.

const SHOTS: Array[String] = ["s03", "s05a", "s05b", "s06", "s08b"]
const DIR := "res://levels/cinematics/film/"

var _times: PackedStringArray = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	view.msaa_3d = get_viewport().msaa_3d
	view.screen_space_aa = get_viewport().screen_space_aa
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# `-- s05a s05b` renders only those.
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for id: String in SHOTS:
		if not only.is_empty() and not id in only:
			continue
		if not ResourceLoader.exists(DIR + id + ".tscn"):
			continue
		for timed: bool in [false, true]:
			var shot: Node = (load(DIR + id + ".tscn") as PackedScene).instantiate()
			view.add_child(shot)
			(shot.get_node(^"Camera") as Camera3D).make_current()
			var anim := shot.get_node(^"AnimationPlayer") as AnimationPlayer
			var length: float = anim.get_animation(&"shot").length
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			anim.play(&"shot")
			anim.advance(0.0)
			for i: int in 20:
				await get_tree().process_frame
			if timed:
				await _time(id, anim, length)
			else:
				await _stills(id, view, anim, length)
			view.remove_child(shot)
			shot.free()
	print("[s05_proof] done")
	get_tree().quit(0)


func _stills(id: String, view: SubViewport, anim: AnimationPlayer, length: float) -> void:
	var at: float = 0.0
	var wanted: Array = [["a", 0.05], ["b", length * 0.5], ["c", length - 0.02]]
	if id == "s08b":
		# Its point is the two beats: dark, the burst with its light half way down the ward, the second.
		wanted = [["a", 0.05], ["b", 0.32], ["c", 1.8]]
	for entry: Array in wanted:
		while at < entry[1] - 0.0001:
			var step: float = minf(1.0 / 30.0, entry[1] - at)
			anim.advance(step)
			at += step
		for i: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = view.get_texture().get_image()
		image.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		image.save_png(ProjectSettings.globalize_path("res://proof_out/task-2200-%s-%s.png" % [id, entry[0]]))


func _time(id: String, anim: AnimationPlayer, length: float) -> void:
	var start: int = Time.get_ticks_usec()
	var last: int = start
	var at: float = 0.0
	var frames: int = 0
	var worst: float = 0.0
	while at < length:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var delta: float = (now - last) / 1000000.0
		last = now
		worst = maxf(worst, delta)
		frames += 1
		anim.advance(minf(delta, length - at))
		at += delta
	var total: float = (last - start) / 1000000.0
	var line: String = "%s len %.2f s, played %.2f s, %d frames, avg %.0f fps, worst %.1f ms" % [
			id, length, total, frames, frames / total, worst * 1000.0]
	print("[s05_proof] ", line)
	_times.append(line)
	var file := FileAccess.open("res://proof_out/task-2200-times.txt", FileAccess.WRITE)
	file.store_string("\n".join(_times))
