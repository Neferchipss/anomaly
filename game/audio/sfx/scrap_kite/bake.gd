extends SceneTree
## Rewrites the Scrap Kite WAVs from the synth:
## `godot --headless --path game --script res://audio/sfx/scrap_kite/bake.gd`
## Prints each file's length and peak level (the numbers for the PR).

const Synth := preload("res://audio/sfx/scrap_kite/scrap_kite_sfx_synth.gd")
const DIR := "res://audio/sfx/scrap_kite"


func _initialize() -> void:
	for cue: StringName in Synth.CUES:
		var wav: AudioStreamWAV = Synth.build(cue)
		var path: String = "%s/%s.wav" % [DIR, cue]
		var err: Error = wav.save_to_wav(path)
		var peak: int = 0
		for i: int in wav.data.size() / 2:
			peak = maxi(peak, absi(wav.data.decode_s16(i * 2)))
		print("%s %s  %.2f s  peak %.1f dBFS" % [path, error_string(err), wav.get_length(),
			20.0 * log(maxf(float(peak), 1.0) / 32768.0) / log(10.0)])
	quit()
