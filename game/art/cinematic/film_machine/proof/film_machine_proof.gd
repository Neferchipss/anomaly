extends Node
## #2196 proof: seeks each of the three shots to its start, middle and end and saves 1080p pictures,
## then plays each shot through and writes its average frame rate with vsync off.

const SHOTS: Array[String] = ["s09a", "s09b", "s09c"]
const MARKS := {"s09a": [0.05, 0.8, 1.2, 2.45], "s09b": [0.75, 1.5, 2.3, 2.48], "s09c": [0.2, 1.1, 1.75]}


func _ready() -> void:
	var out := ProjectSettings.globalize_path("res://proof_out/")
	DirAccess.make_dir_recursive_absolute(out)
	var lines := PackedStringArray()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for id: String in SHOTS:
		var shot := (load("res://levels/cinematics/film/%s.tscn" % id) as PackedScene).instantiate()
		add_child(shot)
		(shot.get_node("Camera3D") as Camera3D).make_current()
		var player := shot.get_node("AnimationPlayer") as AnimationPlayer
		player.play("shot")
		player.pause()
		for i: int in 90:
			await get_tree().process_frame
		var index := 0
		for at: float in MARKS[id]:
			index += 1
			player.seek(at, true)
			# The capture rig makes its own camera current after this scene's first frame: take it back.
			(shot.get_node("Camera3D") as Camera3D).make_current()
			for i: int in 6:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "task-2223-%s-%d.png" % [id, index])
		Engine.max_fps = 0
		player.seek(0.0, true)
		player.play("shot")
		var frames := 0
		var worst := 0.0
		var start := Time.get_ticks_usec()
		var last := start
		while player.is_playing():
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			frames += 1
		lines.append("%s: %.0f fps average, worst frame %.1f ms" % [id, frames / ((last - start) / 1000000.0), worst])
		Engine.max_fps = 30
		shot.queue_free()
		await get_tree().process_frame
	var file := FileAccess.open(out + "task-2223-fps.txt", FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	get_tree().quit()
