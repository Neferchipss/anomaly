extends SceneTree
## Draws the four skill sounds (envelope + peak/RMS labels) into a PNG, as audio proof:
## `godot --headless --path game --script res://audio/skills/waveform_proof.gd`
## Writes `res://proof_out/task-525-skill-sfx-waveforms.png` (needs no GPU: pure Image drawing).

const Synth := preload("res://audio/skills/skill_ui_sfx_synth.gd")
const W := 960
const ROW_H := 150
const COLORS: Dictionary = {
	&"buy": Color("#ffb21f"),
	&"refund": Color("#9dff4a"),
	&"point_earned": Color("#f4efe2"),
	&"denied": Color("#ff2d3a"),
}


func _initialize() -> void:
	var ids: Array[StringName] = Synth.SOUND_IDS
	var img := Image.create(W, ROW_H * ids.size(), false, Image.FORMAT_RGB8)
	img.fill(Color("#141012"))
	var scale_x: float = float(W - 20) / (Synth.MAX_DURATION_S * float(Synth.SAMPLE_RATE))
	for row: int in range(ids.size()):
		var id: StringName = ids[row]
		var samples: PackedFloat32Array = Synth.synthesize_samples(id)
		var mid: int = row * ROW_H + ROW_H / 2
		var col: Color = COLORS[id]
		# 0.6 s limit marker + centre line
		img.fill_rect(Rect2i(10, mid, W - 20, 1), Color(1, 1, 1, 0.25))
		img.fill_rect(Rect2i(W - 10, row * ROW_H + 8, 2, ROW_H - 16), Color("#ff2d3a"))
		var bucket: int = maxi(1, int(1.0 / scale_x))
		var i: int = 0
		while i < samples.size():
			var lo: float = 0.0
			var hi: float = 0.0
			for j: int in range(i, mini(i + bucket, samples.size())):
				lo = minf(lo, samples[j])
				hi = maxf(hi, samples[j])
			var x: int = 10 + int(float(i) * scale_x)
			var y0: int = mid - int(hi * (ROW_H / 2.0 - 10.0))
			var y1: int = mid - int(lo * (ROW_H / 2.0 - 10.0))
			img.fill_rect(Rect2i(x, y0, 1, maxi(1, y1 - y0)), col)
			i += bucket
		var m: Dictionary = Synth.measure(id)
		print("%s  %.3f s  peak %.2f dBFS  rms %.2f dBFS" % [String(id), m["duration_s"], m["peak_dbfs"], m["rms_dbfs"]])
	var out_dir: String = ProjectSettings.globalize_path("res://proof_out")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var err: Error = img.save_png(out_dir + "/task-525-skill-sfx-waveforms.png")
	print("png ", error_string(err))
	quit()
