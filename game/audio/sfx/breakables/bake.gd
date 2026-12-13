extends SceneTree
## Rewrites the break WAVs from the synth:
## `godot --headless --path game --script res://audio/sfx/breakables/bake.gd`
## Prints each file's length and peak level (the table for the PR).

const Synth := preload("res://audio/sfx/breakables/break_sfx_synth.gd")
const DIR := "res://audio/sfx/breakables"


func _initialize() -> void:
	for material: StringName in Synth.MATERIALS:
		var wav: AudioStreamWAV = Synth.build(material)
		var path: String = "%s/break_%s.wav" % [DIR, material]
		var err: Error = wav.save_to_wav(path)
		var peak: int = 0
		for i: int in wav.data.size() / 2:
			peak = maxi(peak, absi(wav.data.decode_s16(i * 2)))
		print("%s %s  %.2f s  peak %.1f dBFS" % [path, error_string(err), wav.get_length(),
			20.0 * log(maxf(float(peak), 1.0) / 32768.0) / log(10.0)])
	quit()
