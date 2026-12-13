extends Node3D
## Proof and bench driver for the comic player. Spawned by the screenshot rig, it plays the demo
## up to `stop_at` and holds there. With `bench` on it plays the whole demo in real time, then shows
## the frame times on screen (and prints them).

const PLAYER := preload("res://ui/cinematic/comic_player.tscn")
const DEMO := preload("res://ui/cinematic/demo/demo_comic.tres")

## Comic second to hold at.
@export var stop_at: float = 6.8
## Show the skip ring part filled.
@export var show_ring: bool = false
@export var bench: bool = false
## Above -1: the first panel leads on with this `ComicPanel.Transition` (to show the blink).
@export var first_transition: int = -1

var _player: ComicPlayer
var _frames_ms: Array[float] = []
var _cuts_ms: Array[float] = []
var _last_usec: int = 0
var _cut_frames: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = PLAYER.instantiate() as ComicPlayer
	_player.auto_advance = bench
	add_child(_player)
	# A still shot moves the clock itself, and the player must not empty the ring it shows.
	_player.set_process(bench)
	_player.panel_started.connect(func(_i: int) -> void: _cut_frames = 4)
	if bench:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		_player.finished.connect(_report)
	var demo: ComicScript = DEMO
	if first_transition >= 0:
		demo.pages[0].panels[0].transition = first_transition as ComicPanel.Transition
	_player.play(demo)


func _process(_delta: float) -> void:
	if bench:
		var now: int = Time.get_ticks_usec()
		# The first panel's load is before the comic starts, not between panels.
		if _last_usec > 0 and _player.playing and _player.time > 0.5:
			var ms: float = (now - _last_usec) / 1000.0
			_frames_ms.append(ms)
			if _cut_frames > 0:
				_cuts_ms.append(ms)
				_cut_frames -= 1
		_last_usec = now
		return
	if _player.playing and _player.time < stop_at - 0.001:
		_player.advance(minf(0.1, stop_at - _player.time))
	elif show_ring:
		(_player.get_node("%SkipRing") as ComicSkipRing).progress = 0.65


func _report() -> void:
	var sorted: Array[float] = _frames_ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	for ms: float in sorted:
		total += ms
	var slow: int = sorted.filter(func(ms: float) -> bool: return ms > 16.7).size()
	var text: String = "%s, window %s\nframes %d, slower than 16.7 ms: %d\n" % [
			RenderingServer.get_video_adapter_name(), get_window().size, sorted.size(), slow]
	text += "avg %.2f ms, p95 %.2f ms, p99 %.2f ms\nworst %.2f ms, worst at a panel change %.2f ms" % [
			total / sorted.size(), sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)],
			sorted[-1], _cuts_ms.max()]
	print(text)
	var layer := CanvasLayer.new()
	layer.layer = 100
	var label := Label.new()
	label.text = text
	label.position = Vector2(40, 40)
	label.add_theme_font_size_override(&"font_size", 40)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 12)
	layer.add_child(label)
	add_child(layer)
