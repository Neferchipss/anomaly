extends Control
## Proof for #487: every layer of the Level 2 and Level 3 beds, drawn as a waveform with its
## length and peak. Reads the same streams the levels play.

const Beds := preload("res://audio/ambience/ambience_bed_synth.gd")
const Synth := preload("res://audio/ambience/ambience_synth.gd")

const BG := Color("141012")
const PAPER := Color("f4efe2")
const COLOURS: Dictionary = {&"junkyard": Color("ffb21f"), &"dead_street": Color("36f0ff")}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font: Font = ThemeDB.fallback_font
	var col_w: float = size.x / 2.0
	var beds: Array[StringName] = [Beds.BED_JUNKYARD, Beds.BED_DEAD_STREET]
	for c: int in range(beds.size()):
		var bed: StringName = beds[c]
		var x0: float = c * col_w + 16.0
		var title: String = "LEVEL 2: JUNKYARD" if c == 0 else "LEVEL 3: DEAD STREET"
		draw_string(font, Vector2(x0, 34.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, PAPER)
		var rows: Array = Beds.layer_list(bed)
		var row_h: float = (size.y - 60.0) / float(rows.size())
		for r: int in range(rows.size()):
			var row: Dictionary = rows[r]
			var data: PackedFloat32Array = Synth.samples(row["stream"])
			var top: float = 0.0
			for v: float in data:
				top = maxf(top, absf(v))
			var y: float = 50.0 + r * row_h
			var w: float = col_w - 32.0
			var mid: float = y + row_h * 0.5
			var buckets: int = int(w)
			var per: int = maxi(data.size() / buckets, 1)
			for b: int in range(buckets):
				var m: float = 0.0
				for i: int in range(b * per, mini((b + 1) * per, data.size())):
					m = maxf(m, absf(data[i]))
				var h: float = m * row_h * 0.46
				draw_line(Vector2(x0 + b, mid - h), Vector2(x0 + b, mid + h), COLOURS[bed], 1.0)
			var text: String = "%s #%d  %.1f s  %.1f dBFS" % [row["label"], int(row["variant"]) + 1, float(data.size()) / Beds.RATE, 20.0 * log(maxf(top, 0.00001)) / log(10.0)]
			draw_string(font, Vector2(x0 + 4.0, y + 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
