extends Control
## Proof plot for Level 1's music (#369): a `CombatMusic` set up as in `level_1.tscn` and a
## `TraversalAmbience` are stepped through one A1 fight, the walk, and the A2 lock-in.
## Event times are staged; the gains are what the controllers really produce.

const MusicScene := preload("res://audio/combat_music.tscn")
const MusicScript := preload("res://audio/combat_music.gd")
const AmbienceScene := preload("res://audio/ambience/traversal_ambience.tscn")
const AmbienceScript := preload("res://audio/ambience/traversal_ambience.gd")

const A1 := &"l1_a1_dry_cistern"
const A2 := &"l1_a2_windmill_basin"
const LENGTH_S: float = 48.0
const STEP_S: float = 0.01
## [time, label, signal, args]
const SCRIPTED: Array = [
	[5.0, "A1 arena_started", &"arena_started", [A1]],
	[5.0, "", &"wave_started", [A1, 1]],
	[12.0, "wave_started 2", &"wave_started", [A1, 2]],
	[19.0, "rage_activated", &"rage_activated", []],
	[25.0, "rage_ended", &"rage_ended", []],
	[30.0, "A1 arena_cleared", &"arena_cleared", [A1]],
	[40.0, "A2 arena_started", &"arena_started", [A2]],
	[40.0, "", &"wave_started", [A2, 1]],
]
const ROWS: Array[StringName] = [&"traversal", &"ambience", &"wave_1", &"wave_2", &"wave_3", &"rage_peak"]

const BG := Color("141012")
const PAPER := Color("f4efe2")
const RED := Color("ff2d3a")
const SAND := Color("b8a27a")
const AMBER := Color("ffb21f")

var _gains: Dictionary = {} # StringName row -> Array of float, one per step


func _ready() -> void:
	_simulate()
	queue_redraw()


func _simulate() -> void:
	var music: MusicScript = MusicScene.instantiate()
	music.play_ambience_layer = false
	music.auto_play = false
	add_child(music)
	music.set_process(false)
	var ambience: AmbienceScript = AmbienceScene.instantiate()
	add_child(ambience)
	ambience.set_process(false)
	ambience.get_wind_player().stop()

	for row: StringName in ROWS:
		_gains[row] = []
	var next: int = 0
	for i: int in range(int(round(LENGTH_S / STEP_S))):
		while next < SCRIPTED.size() and i >= int(round(float(SCRIPTED[next][0]) / STEP_S)):
			var event: Array = SCRIPTED[next]
			Events.callv(&"emit_signal", [event[2]] + (event[3] as Array))
			next += 1
		music.advance_fades(STEP_S)
		ambience.step(STEP_S)
		for row: StringName in ROWS:
			var gain: float = ambience.get_gain() if row == &"traversal" else music.get_layer_gain(row)
			_gains[row].append(gain)

	remove_child(music)
	music.free()
	remove_child(ambience)
	ambience.free()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var area := Rect2(190.0, 150.0, size.x - 230.0, size.y - 220.0)
	var px_per_s: float = area.size.x / LENGTH_S
	var row_h: float = area.size.y / ROWS.size()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	draw_string(font, Vector2(30, 40), "LEVEL 1 MUSIC: layer gain over one A1 fight and the walk to A2", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PAPER)
	draw_string(font, Vector2(30, 68), "sand = TraversalAmbience   amber = CombatMusic stems (0 to 1)   shaded = arena locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	for span: Vector2 in [Vector2(5.0, 30.0), Vector2(40.0, LENGTH_S)]:
		draw_rect(Rect2(area.position.x + span.x * px_per_s, area.position.y, (span.y - span.x) * px_per_s, area.size.y), Color(RED, 0.12))

	for r: int in range(ROWS.size()):
		var base: float = area.position.y + (r + 1) * row_h - 6.0
		var colour: Color = SAND if ROWS[r] == &"traversal" else AMBER
		var label: String = "ambience stem" if ROWS[r] == &"ambience" else String(ROWS[r])
		draw_string(font, Vector2(30, base - 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, colour)
		draw_line(Vector2(area.position.x, base), Vector2(area.end.x, base), Color(PAPER, 0.25), 1.0)
		var data: Array = _gains[ROWS[r]]
		var curve := PackedVector2Array()
		for i: int in range(0, data.size(), 5):
			curve.append(Vector2(area.position.x + i * STEP_S * px_per_s, base - data[i] * (row_h - 16.0)))
		draw_polyline(curve, colour, 3.0)

	var drop: int = 0
	for event: Array in SCRIPTED:
		if String(event[1]).is_empty():
			continue
		var x: float = area.position.x + float(event[0]) * px_per_s
		var y: float = 100.0 + (drop % 2) * 24.0
		draw_line(Vector2(x, y + 6.0), Vector2(x, area.end.y), Color(PAPER, 0.6), 1.0)
		draw_string(font, Vector2(x + 5.0, y), String(event[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
		drop += 1

	for second: int in range(0, int(LENGTH_S) + 1, 5):
		draw_string(font, Vector2(area.position.x + second * px_per_s - 12.0, area.end.y + 28.0), "%d s" % second, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
