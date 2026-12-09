extends CanvasLayer
## Proof sheet for the boss_heart layer plan in audio/music/SUNO-PROMPTS.md (#558).
## Draws which file plays in each fight state. Plays no audio.

const STATES: Array[String] = ["Boss starts", "1 Strip", "Window", "2 Climb", "Window", "3 Cut", "Iris opens", "Defeated", "After"]
const EVENTS: Array[String] = ["boss_started", "phase 1", "boss_window", "phase 2", "boss_window", "phase 3", "4th cable cut", "boss_defeated", "+1.5 s silence"]
## File name -> indices into STATES where it plays.
const ROWS: Dictionary = {
	"boss_p1_horn": [0, 1, 2],
	"boss_p1_low": [1],
	"boss_p1_gtr": [1],
	"boss_p2": [3, 4],
	"boss_p3": [5],
	"boss_finisher": [6],
	"boss_finisher_hit": [7],
	"boss_end": [8],
}
const LABEL_W := 220.0
const COL_W := 115.0
const ROW_H := 56.0
const TOP := 150.0


func _ready() -> void:
	_rect(Vector2.ZERO, Vector2(1280, 720), Color("14110f"))
	_text("Final boss music: which file plays when (128 BPM, E Phrygian)", Vector2(24, 24), 28)
	for i in STATES.size():
		var x := LABEL_W + i * COL_W
		_text(STATES[i], Vector2(x + 4, 90), 17)
		_text(EVENTS[i], Vector2(x + 4, 118), 13, Color("a89f91"))
	var row := 0
	for file: String in ROWS:
		var y := TOP + row * ROW_H
		_text(file, Vector2(24, y + 12), 18)
		for i in STATES.size():
			var on: bool = i in ROWS[file]
			_rect(Vector2(LABEL_W + i * COL_W, y), Vector2(COL_W - 4, ROW_H - 6), Color("c0392b") if on else Color("26211d"))
		row += 1
	_text("Windows: after Strip only the horn stays; after Climb the mix fades to silence.", Vector2(24, 620), 18)
	_text("This is the plan. No audio has been generated yet.", Vector2(24, 650), 18, Color("a89f91"))


func _rect(at: Vector2, size: Vector2, color: Color) -> void:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = color
	add_child(rect)


func _text(value: String, at: Vector2, font_size: int, color := Color("efe6d8")) -> void:
	var label := Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
