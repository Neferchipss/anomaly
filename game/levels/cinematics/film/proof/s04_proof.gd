extends Node3D
## Screenshot proof for s04, s07 and s08a (#2201). Each `s04_moment.tscn` the rig spawns asks for one still; the
## moment at x = 9 plays all three shots in real time and prints what each frame costs.

const SHOTS: Array[String] = ["s04", "s07", "s08a"]
## Start, middle, end of each shot.
const TIMES: Array = [[0.0, 2.6, 5.0], [0.0, 2.0, 3.5], [1.3, 2.35, 3.5]]

var _shot: Node3D
var _playing: int = -1
var _frames: int = 0
var _gpu_ms: float = 0.0
var _worst_ms: float = 0.0
var _from_usec: int = 0
var _report: String = ""


func show_moment(index: int) -> void:
	if index == 9:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		_play(0)
		return
	@warning_ignore("integer_division")
	var shot: int = index / 3
	var anim: AnimationPlayer = _show(SHOTS[shot])
	anim.play(&"shot")
	anim.pause()
	anim.seek(TIMES[shot][index % 3], true)


func _show(id: String) -> AnimationPlayer:
	if _shot != null:
		remove_child(_shot)
		_shot.queue_free()
	_shot = (load("res://levels/cinematics/film/%s.tscn" % id) as PackedScene).instantiate()
	add_child(_shot)
	(_shot.get_node(^"Camera") as Camera3D).make_current()
	return _shot.get_node(^"AnimationPlayer") as AnimationPlayer


func _play(number: int) -> void:
	_playing = number
	_frames = 0
	_gpu_ms = 0.0
	_worst_ms = 0.0
	_show(SHOTS[number]).play(&"shot")


func _process(_delta: float) -> void:
	if _playing < 0:
		return
	var anim := _shot.get_node(^"AnimationPlayer") as AnimationPlayer
	_frames += 1
	# The first frames compile shaders (the film player warms those behind black).
	if _frames == 20:
		_from_usec = Time.get_ticks_usec()
	elif _frames > 20:
		var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		_gpu_ms += gpu
		_worst_ms = maxf(_worst_ms, gpu)
	if anim.is_playing():
		return
	var counted: int = maxi(_frames - 20, 1)
	var seconds: float = (Time.get_ticks_usec() - _from_usec) / 1000000.0
	var size: Vector2 = get_viewport().get_visible_rect().size
	var line: String = "[film] %s %s: %.0f fps, gpu %.1f ms average, %.1f ms worst, shot %.2f s long" % [
			SHOTS[_playing], size, counted / maxf(seconds, 0.001), _gpu_ms / counted, _worst_ms,
			anim.get_animation(&"shot").length]
	print(line)
	_report += line + "\n"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proof_out"))
	var file := FileAccess.open("res://proof_out/task-2201-fps.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(_report)
	if _playing + 1 < SHOTS.size():
		_play(_playing + 1)
	else:
		_playing = -1
