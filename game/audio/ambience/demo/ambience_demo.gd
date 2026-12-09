extends Control
## Demo and proof for `TraversalAmbience` (#328). Live ambience plays while the scene runs:
## press 1 for `arena_started`, 2 for `arena_cleared`. The graph is 30 s of the same controller
## rendered offline (lock-in at 10 s, clear at 18 s); the mix is saved to `proof_out/`.

const AmbienceScene := preload("res://audio/ambience/traversal_ambience.tscn")
const AmbienceScript := preload("res://audio/ambience/traversal_ambience.gd")
const Synth := preload("res://audio/ambience/ambience_synth.gd")

const LENGTH_S: float = 30.0
const STARTED_AT_S: float = 10.0
const CLEARED_AT_S: float = 18.0
const STEP_S: float = 0.01
const DEMO_SEED: int = 11
const ARENA_ID := &"ambience_demo"
const WAV_PATH := "res://proof_out/task-328-ambience-30s.wav"

const BG := Color("141012")
const PAPER := Color("f4efe2")
const AMBER := Color("ffb21f")
const RED := Color("ff2d3a")
const SAND := Color("b8a27a")
const COLOURS: Dictionary = {&"knock": Color("36f0ff"), &"skitter": Color("9dff4a"), &"groan": AMBER}

var _mix := PackedFloat32Array()
var _gains := PackedFloat32Array()
var _events: Array = [] # [time, kind, stream, volume_db, pitch]


func _ready() -> void:
	_simulate()
	_render_mix()
	_save_wav()
	add_child(AmbienceScene.instantiate())
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_1:
		Events.arena_started.emit(ARENA_ID)
	elif key.keycode == KEY_2:
		Events.arena_cleared.emit(ARENA_ID)


## Runs a muted, seeded controller through 30 s and records its fade and one-shots.
func _simulate() -> void:
	var node: AmbienceScript = AmbienceScene.instantiate()
	node.random_seed = DEMO_SEED
	add_child(node)
	node.set_process(false)
	var clock: Array[float] = [0.0]
	node.one_shot_played.connect(func(kind: StringName, stream: AudioStreamWAV, db: float, pitch: float, _at: Vector3) -> void:
		_events.append([clock[0], kind, stream, db, pitch]))
	var steps: int = int(round(LENGTH_S / STEP_S))
	for i: int in range(steps):
		clock[0] = i * STEP_S
		if i == int(round(STARTED_AT_S / STEP_S)):
			Events.arena_started.emit(ARENA_ID)
		if i == int(round(CLEARED_AT_S / STEP_S)):
			Events.arena_cleared.emit(ARENA_ID)
		node.step(STEP_S)
		_gains.append(node.get_gain())
	remove_child(node)
	node.free()


func _gain_at(time_s: float) -> float:
	return _gains[clampi(int(time_s / STEP_S), 0, _gains.size() - 1)]


## Same sum the engine does (bus effects aside; these levels sit under the SFX compressor).
func _render_mix() -> void:
	var rate: int = Synth.RATE
	_mix.resize(int(LENGTH_S * rate))
	var wind: PackedFloat32Array = Synth.samples(Synth.streams(&"wind")[0])
	var wind_amp: float = db_to_linear(Tune.data.ambience_wind_db)
	for i: int in range(_mix.size()):
		_mix[i] = wind[i % wind.size()] * wind_amp * _gain_at(float(i) / rate)
	for event: Array in _events:
		var data: PackedFloat32Array = Synth.samples(event[2])
		var amp: float = db_to_linear(event[3])
		var pitch: float = event[4]
		var start: int = int(float(event[0]) * rate)
		var count: int = mini(int(data.size() / pitch), _mix.size() - start)
		for i: int in range(count):
			var gain: float = _gain_at(float(start + i) / rate)
			if gain <= 0.0:
				break
			_mix[start + i] += data[mini(int(i * pitch), data.size() - 1)] * amp * gain


func _save_wav() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var data := PackedByteArray()
	data.resize(_mix.size() * 2)
	for i: int in range(_mix.size()):
		data.encode_s16(i * 2, int(clampf(_mix[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = Synth.RATE
	wav.data = data
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	wav.save_to_wav(WAV_PATH)


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var area := Rect2(60.0, 130.0, size.x - 120.0, size.y - 240.0)
	var mid: float = area.position.y + area.size.y * 0.5
	var px_per_s: float = area.size.x / LENGTH_S
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	draw_string(font, Vector2(60, 50), "TRAVERSAL AMBIENCE: 30 s of the dead outskirts", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, PAPER)
	draw_string(font, Vector2(60, 85), "sand = mixed waveform (x3)   red = fade gain   marks = one-shots", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
	draw_rect(Rect2(area.position.x + STARTED_AT_S * px_per_s, area.position.y, (CLEARED_AT_S - STARTED_AT_S) * px_per_s, area.size.y), Color(RED, 0.12))

	var columns: int = int(area.size.x)
	var per_column: int = maxi(1, int(_mix.size() / float(columns)))
	for x: int in range(columns):
		var peak: float = 0.0
		for i: int in range(x * per_column, mini((x + 1) * per_column, _mix.size())):
			peak = maxf(peak, absf(_mix[i]))
		var half: float = minf(peak * 3.0, 1.0) * area.size.y * 0.5
		draw_line(Vector2(area.position.x + x, mid - half), Vector2(area.position.x + x, mid + half + 1.0), SAND, 1.0)

	var curve := PackedVector2Array()
	for i: int in range(0, _gains.size(), 10):
		curve.append(Vector2(area.position.x + i * STEP_S * px_per_s, area.end.y - _gains[i] * area.size.y))
	draw_polyline(curve, RED, 3.0)

	for index: int in range(_events.size()):
		var event: Array = _events[index]
		var x: float = area.position.x + float(event[0]) * px_per_s
		var colour: Color = COLOURS[event[1]]
		var drop: float = (index % 3) * 22.0 # neighbouring labels would overlap
		draw_line(Vector2(x, area.position.y), Vector2(x, area.position.y + 24.0 + drop), colour, 3.0)
		draw_string(font, Vector2(x + 5, area.position.y + 20 + drop),String(event[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, colour)

	for second: int in range(0, int(LENGTH_S) + 1, 5):
		var x: float = area.position.x + second * px_per_s
		draw_string(font, Vector2(x - 12, area.end.y + 30), "%d s" % second, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
	draw_string(font, Vector2(area.position.x + STARTED_AT_S * px_per_s + 8, area.end.y + 60), "arena_started: out in 1.5 s", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, RED)
	draw_string(font, Vector2(area.position.x + CLEARED_AT_S * px_per_s + 8, area.end.y + 85), "arena_cleared: back in 3 s", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
