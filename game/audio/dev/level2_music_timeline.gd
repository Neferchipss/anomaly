extends Control
## Proof plot for the Crusher Pit's music (#401): a `CombatMusic` set up as in `l2_a1_crusher_pit.tscn`
## (`arena_l2.tres`, no ambience stem) is stepped through one fight: lock-in, waves 2 and 3, Rage, clear.
## Event times are staged; the gains are what the controller really produces.

const MusicScene := preload("res://audio/combat_music.tscn")
const MusicScript := preload("res://audio/combat_music.gd")
const TrackSet := preload("res://audio/music/arena_l2/arena_l2.tres")

const ARENA := &"l2_a1_crusher_pit"
const LENGTH_S: float = 40.0
const STEP_S: float = 0.01
## [time, label, signal, args]
const SCRIPTED: Array = [
	[4.0, "arena_started (lock-in)", &"arena_started", [ARENA]],
	[4.0, "", &"wave_started", [ARENA, 1]],
	[11.0, "wave_started 2", &"wave_started", [ARENA, 2]],
	[18.0, "wave_started 3", &"wave_started", [ARENA, 3]],
	[24.0, "rage_activated", &"rage_activated", []],
	[30.0, "rage_ended", &"rage_ended", []],
	[34.0, "arena_cleared", &"arena_cleared", [ARENA]],
]
const ROWS: Array[StringName] = [&"ambience", &"wave_1", &"wave_2", &"wave_3", &"rage_peak"]

const BG := Color("141012")
const PAPER := Color("f4efe2")
const RED := Color("ff2d3a")
const AMBER := Color("ffb21f")

var _gains: Dictionary = {} # StringName row -> Array of float, one per step
var _played_set_id: String = ""
var _requested_set_id: String = ""


func _ready() -> void:
	_simulate()
	queue_redraw()


func _simulate() -> void:
	var music: MusicScript = MusicScene.instantiate()
	music.track_set = TrackSet
	music.play_ambience_layer = false
	music.auto_play = false
	add_child(music)
	music.set_process(false)
	_requested_set_id = String(music.get_requested_track_set().track_id)
	_played_set_id = String(music.get_track_set().track_id)

	for row: StringName in ROWS:
		_gains[row] = []
	var next: int = 0
	for i: int in range(int(round(LENGTH_S / STEP_S))):
		while next < SCRIPTED.size() and i >= int(round(float(SCRIPTED[next][0]) / STEP_S)):
			var event: Array = SCRIPTED[next]
			Events.callv(&"emit_signal", [event[2]] + (event[3] as Array))
			next += 1
		music.advance_fades(STEP_S)
		for row: StringName in ROWS:
			_gains[row].append(music.get_layer_gain(row))

	remove_child(music)
	music.free()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var area := Rect2(190.0, 150.0, size.x - 230.0, size.y - 220.0)
	var px_per_s: float = area.size.x / LENGTH_S
	var row_h: float = area.size.y / ROWS.size()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	draw_string(font, Vector2(30, 40), "CRUSHER PIT MUSIC: layer gain over one fight", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PAPER)
	draw_string(font, Vector2(30, 68), "set requested: %s   files playing: %s (fallback until the Suno files exist)" % [_requested_set_id, _played_set_id], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	draw_string(font, Vector2(30, 90), "amber = CombatMusic stems (gain 0 to 1)   shaded = arena locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	draw_rect(Rect2(area.position.x + 4.0 * px_per_s, area.position.y, 30.0 * px_per_s, area.size.y), Color(RED, 0.12))

	for r: int in range(ROWS.size()):
		var base: float = area.position.y + (r + 1) * row_h - 6.0
		var label: String = "ambience stem (unused)" if ROWS[r] == &"ambience" else String(ROWS[r])
		draw_string(font, Vector2(30, base - 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AMBER)
		draw_line(Vector2(area.position.x, base), Vector2(area.end.x, base), Color(PAPER, 0.25), 1.0)
		var data: Array = _gains[ROWS[r]]
		var curve := PackedVector2Array()
		for i: int in range(0, data.size(), 5):
			curve.append(Vector2(area.position.x + i * STEP_S * px_per_s, base - data[i] * (row_h - 16.0)))
		draw_polyline(curve, AMBER, 3.0)

	var drop: int = 0
	for event: Array in SCRIPTED:
		if String(event[1]).is_empty():
			continue
		var x: float = area.position.x + float(event[0]) * px_per_s
		var y: float = 112.0 + (drop % 2) * 20.0
		draw_line(Vector2(x, y + 6.0), Vector2(x, area.end.y), Color(PAPER, 0.6), 1.0)
		draw_string(font, Vector2(x + 5.0, y), String(event[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
		drop += 1

	for second: int in range(0, int(LENGTH_S) + 1, 5):
		draw_string(font, Vector2(area.position.x + second * px_per_s - 12.0, area.end.y + 28.0), "%d s" % second, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
