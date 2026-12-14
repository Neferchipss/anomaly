extends Node
## Proof for s02, s10 and s11: saves stills into res://proof_out and times each shot played through at 1080p.
## godot --path game res://levels/cinematics/film/s02_capture.tscn -- --shots=s02,s10,s11 [--fps] [--wide]
## `--wide` renders the 2.39:1 picture the film player shows, as *-wide-* files.

const TIMES := {
	"s02": [0.0, 2.8, 5.5],
	"s10": [0.3, 0.55, 2.0],
	"s11": [0.6, 1.9, 4.6, 6.6, 9.5],
}


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_window().size = Vector2i(1920, 1080)
	var ids: Array = TIMES.keys()
	var timed: bool = false
	var wide: bool = OS.get_cmdline_user_args().has("--wide")
	if wide:
		get_window().size = Vector2i(1920, 803)
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			ids = Array(arg.trim_prefix("--shots=").split(","))
		timed = timed or arg == "--fps"
	for id: String in ids:
		var shot: Node = (load("res://levels/cinematics/film/%s.tscn" % id) as PackedScene).instantiate()
		add_child(shot)
		var player := shot.get_node(^"AnimationPlayer") as AnimationPlayer
		player.play(&"shot")
		player.pause()
		for time: float in TIMES[id]:
			player.seek(time, true)
			for i: int in 6:
				await RenderingServer.frame_post_draw
			var image: Image = get_viewport().get_texture().get_image()
			image.resize(960, roundi(960.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
			var path: String = "res://proof_out/task-2199-%s%s-%02d.png" % [id, "-wide" if wide else "", roundi(time * 10.0)]
			image.save_png(path)
			print("saved ", path)
		if timed:
			await _time(player, id)
		shot.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _time(player: AnimationPlayer, id: String) -> void:
	player.stop()
	player.play(&"shot")
	await get_tree().process_frame
	var frames: int = 0
	var worst_ms: float = 0.0
	var slow: int = 0
	var start: int = Time.get_ticks_usec()
	var last: int = start
	while player.is_playing():
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		last = now
		frames += 1
		worst_ms = maxf(worst_ms, ms)
		if ms > 16.7:
			slow += 1
			print("  slow frame at %.2f s: %.1f ms" % [(now - start) / 1000000.0, ms])
	var seconds: float = (last - start) / 1000000.0
	print("%s: %.2f s, %.0f fps average, worst frame %.1f ms, %d frames over 16.7 ms, window %s" % [
			id, seconds, frames / seconds, worst_ms, slow, str(get_window().size)])
