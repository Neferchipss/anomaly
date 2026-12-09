extends SceneTree
## Proof for #607: draws the two footsteps (dust and metal), the jump clank and a low and a high
## landing into one PNG. Run: godot --headless --path game --script res://audio/proof/player_movement_waveforms.gd
## Writes res://proof_out/task-607-waveforms.png (git-ignored).

const SynthScript := preload("res://audio/player/player_sfx_synth.gd")

const W := 1200
const ROW_H := 110
const BG := Color(0.08, 0.08, 0.1)
const LINE := Color(1.0, 0.82, 0.25)


func _initialize() -> void:
	# [label, samples, level in dB relative to full scale, as the game plays them]
	var rows: Array = [
		["step 1 (dust/rock)", SynthScript.samples_of("step_0_dust"), -18.0],
		["step 2 (dust/rock)", SynthScript.samples_of("step_1_dust"), -18.0],
		["step 1 (metal)", SynthScript.samples_of("step_0_metal"), -18.0],
		["step 2 (metal)", SynthScript.samples_of("step_1_metal"), -18.0],
		["jump clank", SynthScript.samples_of("jump"), -14.0],
		["landing, 6 m/s", SynthScript.samples_of("land"), -17.0],
		["landing, 14+ m/s (blast jump)", SynthScript.samples_of("land"), -6.0],
	]
	var img := Image.create(W, ROW_H * rows.size(), false, Image.FORMAT_RGB8)
	img.fill(BG)
	var longest: float = float(SynthScript.LAND_S)
	for r: int in rows.size():
		var samples: PackedFloat32Array = rows[r][1]
		var peak: float = 0.0001
		for s: float in samples:
			peak = maxf(peak, absf(s))
		var gain: float = db_to_linear(rows[r][2]) / peak * 0.9
		var mid: int = r * ROW_H + ROW_H / 2
		for x: int in W:
			img.set_pixel(x, mid, Color(0.25, 0.25, 0.3))
		var width: int = int(W * (float(samples.size()) / SynthScript.SAMPLE_RATE) / longest) - 1
		for x: int in width:
			var a: int = int(float(x) / width * samples.size())
			var b: int = maxi(int(float(x + 1) / width * samples.size()), a + 1)
			var lo: float = 0.0
			var hi: float = 0.0
			for i: int in range(a, mini(b, samples.size())):
				lo = minf(lo, samples[i] * gain)
				hi = maxf(hi, samples[i] * gain)
			var y0: int = clampi(mid - int(hi * (ROW_H / 2 - 4)), r * ROW_H, (r + 1) * ROW_H - 1)
			var y1: int = clampi(mid - int(lo * (ROW_H / 2 - 4)), r * ROW_H, (r + 1) * ROW_H - 1)
			for y: int in range(y0, y1 + 1):
				img.set_pixel(x, y, LINE)
		for x: int in W:
			img.set_pixel(x, (r + 1) * ROW_H - 1, Color(0.3, 0.3, 0.35))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proof_out"))
	var path: String = ProjectSettings.globalize_path("res://proof_out/task-607-waveforms.png")
	print("wrote ", path, " ", img.save_png(path))
	quit()
