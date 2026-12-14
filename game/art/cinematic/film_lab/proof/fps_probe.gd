extends Node
## Frame-rate check for the film set (#2195): runs each camera at 1920x1080 with vsync off, heart lit,
## and prints the average and worst frame.
##   godot --path game res://art/cinematic/film_lab/proof/fps_probe.tscn

const STAGE := preload("res://art/cinematic/film_lab/film_lab_lit.tscn")
const CAMS: Array[StringName] = [&"CamBed", &"CamRow", &"CamWindow"]
const WARMUP := 90
const FRAMES := 300


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_window().size = Vector2i(1920, 1080)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var stage := STAGE.instantiate()
	add_child(stage)
	for cam: StringName in CAMS:
		stage.use_camera(cam)
		for i in WARMUP:
			await get_tree().process_frame
		var total := 0.0
		var worst := 0.0
		var last := Time.get_ticks_usec()
		for i in FRAMES:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var ms := (now - last) / 1000.0
			last = now
			total += ms
			worst = maxf(worst, ms)
		print("[fps_probe] %s %s avg %.0f fps (%.2f ms), worst %.2f ms" % [cam, get_viewport().size,
			1000.0 * FRAMES / total, total / FRAMES, worst])
	get_tree().quit(0)
