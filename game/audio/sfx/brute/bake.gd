extends SceneTree
## Rewrites the Brute WAVs from the synth (editor / headless only, never run in game):
## `godot --headless --path game --script res://audio/sfx/brute/bake.gd`
## A WAV stores no loop settings: `brute_audio.gd` sets `LOOP_FORWARD` on `LOOPS` cues in code.

const Synth := preload("res://audio/sfx/brute/brute_sfx_synth.gd")
const DIR := "res://audio/sfx/brute"


func _initialize() -> void:
	for cue: StringName in Synth.CUES:
		var path: String = "%s/%s.wav" % [DIR, cue]
		var err: Error = Synth.build(cue).save_to_wav(path)
		print("%s %s" % [path, error_string(err)])
	quit()
