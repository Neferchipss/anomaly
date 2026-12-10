class_name LedgerAudioTest
extends Control
## Proof and audition scene for #660. Draws the waveform and spectrogram of all five Ledger sounds
## (real PCM from `LedgerAudioSynth`) and drives the real `Events` signals on keys 1-5:
## 1 remnant, 2 salvage (rate limited), 3 secret, 4 contraband, 5 Mark completed.
## `-- --dump` also writes the five WAVs to `proof_out/ledger_audio/`.

const SynthScript := preload("res://audio/ledger_audio_synth.gd")
const LedgerAudioScene := preload("res://audio/ledger_audio.tscn")

const INK := Color("#141012")
const PAPER := Color("#f4ecdf")
const PANEL := Color("#261f24")
const COLORS := {
	&"remnant": Color("#d2bb8d"), &"salvage": Color("#9dff4a"), &"secret": Color("#36f0ff"),
	&"contraband": Color("#ff2d3a"), &"mark": Color("#ffb21f"),
}
const SPEC_COLS := 110
const SPEC_ROWS := 40
const SPEC_MAX_HZ := 8000.0
const WINDOW := 512

var _audio: Node
var _wave: Dictionary = {}
var _spec: Dictionary = {}
var _status: String = "[1] remnant  [2] salvage  [3] secret  [4] contraband  [5] Mark"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_audio = LedgerAudioScene.instantiate()
	add_child(_audio)
	for id: StringName in SynthScript.SOUND_IDS:
		var samples: PackedFloat32Array = SynthScript.decode(SynthScript.build(id))
		_wave[id] = samples
		_spec[id] = _spectrogram(samples)
	if "--dump" in OS.get_cmdline_user_args():
		_dump_wavs()
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var ev: Node = get_node("/root/Events")
	match (event as InputEventKey).keycode:
		KEY_1: ev.ledger_item_found.emit(&"level_1", &"remnant", &"r1")
		KEY_2: ev.ledger_item_found.emit(&"level_1", &"salvage", &"s1")
		KEY_3: ev.ledger_item_found.emit(&"level_1", &"secret", &"x1")
		KEY_4: ev.ledger_item_found.emit(&"level_1", &"contraband", &"c1")
		KEY_5: ev.ledger_mark_completed.emit(&"level_1", &"remnants")
	_status = "last: %s" % String(_audio.last_sound)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(24, 34), "Ledger sounds (#660): waveform | spectrogram 0-8 kHz", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAPER)
	draw_string(font, Vector2(24, size.y - 14), _status, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	var row_h: float = (size.y - 90.0) / 5.0
	var i: int = 0
	for id: StringName in SynthScript.SOUND_IDS:
		var y: float = 50.0 + row_h * i
		var col: Color = COLORS[id]
		var samples: PackedFloat32Array = _wave[id]
		var dur: float = float(samples.size()) / SynthScript.SAMPLE_RATE
		draw_string(font, Vector2(24, y + 22), "%s  %.2f s" % [String(id), dur], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
		var wave_rect := Rect2(24, y + 32, 560, row_h - 44)
		var spec_rect := Rect2(640, y + 4, 600, row_h - 16)
		# Both plots share one time scale: the longest sound (0.9 s) fills the width.
		var frac: float = dur / 0.9
		_draw_wave(samples, Rect2(wave_rect.position, Vector2(wave_rect.size.x * frac, wave_rect.size.y)), col)
		_draw_spec(_spec[id], Rect2(spec_rect.position, Vector2(spec_rect.size.x * frac, spec_rect.size.y)))
		i += 1


func _draw_wave(samples: PackedFloat32Array, r: Rect2, col: Color) -> void:
	draw_rect(r, PANEL)
	var mid: float = r.position.y + r.size.y * 0.5
	var bins: int = int(r.size.x / 2.0)
	var per: int = maxi(samples.size() / bins, 1)
	for b: int in bins:
		var lo: float = 0.0
		var hi: float = 0.0
		for k: int in range(b * per, mini((b + 1) * per, samples.size())):
			lo = minf(lo, samples[k])
			hi = maxf(hi, samples[k])
		var x: float = r.position.x + float(b) * 2.0
		draw_line(Vector2(x, mid - hi * r.size.y * 0.5), Vector2(x, mid - lo * r.size.y * 0.5), col, 2.0)


func _draw_spec(grid: Array, r: Rect2) -> void:
	draw_rect(r, PANEL)
	var cw: float = r.size.x / SPEC_COLS
	var ch: float = r.size.y / SPEC_ROWS
	for c: int in SPEC_COLS:
		for row: int in SPEC_ROWS:
			var v: float = grid[c][row]
			if v < 0.04:
				continue
			var heat := Color(0.1 + v * 0.9, 0.05 + v * v * 0.8, 0.25 * (1.0 - v) + v * v * 0.3)
			draw_rect(Rect2(r.position.x + c * cw, r.end.y - (row + 1) * ch, cw + 0.5, ch + 0.5), heat)


## Magnitude spectrogram (log-compressed, 50 dB range) via a Hann-windowed DFT at SPEC_ROWS frequencies.
func _spectrogram(samples: PackedFloat32Array) -> Array:
	var grid: Array = []
	var hop: float = float(samples.size()) / SPEC_COLS
	var mx: float = 0.0001
	for c: int in SPEC_COLS:
		var start: int = int(c * hop)
		var col := PackedFloat32Array()
		col.resize(SPEC_ROWS)
		for row: int in SPEC_ROWS:
			var f: float = SPEC_MAX_HZ * (float(row) + 0.5) / SPEC_ROWS
			var w: float = TAU * f / SynthScript.SAMPLE_RATE
			var re: float = 0.0
			var im: float = 0.0
			for k: int in range(0, WINDOW, 2):
				var idx: int = start + k
				if idx >= samples.size():
					break
				var hann: float = 0.5 - 0.5 * cos(TAU * k / WINDOW)
				re += samples[idx] * hann * cos(w * k)
				im += samples[idx] * hann * sin(w * k)
			col[row] = sqrt(re * re + im * im)
			mx = maxf(mx, col[row])
		grid.append(col)
	for col: PackedFloat32Array in grid:
		for row: int in SPEC_ROWS:
			col[row] = clampf((20.0 * log(maxf(col[row] / mx, 0.00001)) / log(10.0) + 50.0) / 50.0, 0.0, 1.0)
	return grid


func _dump_wavs() -> void:
	var dir: String = ProjectSettings.globalize_path("res://proof_out/ledger_audio")
	DirAccess.make_dir_recursive_absolute(dir)
	for id: StringName in SynthScript.SOUND_IDS:
		SynthScript.build(id).save_to_wav("%s/%s.wav" % [dir, String(id)])
