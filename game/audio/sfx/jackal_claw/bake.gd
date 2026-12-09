extends SceneTree
## Rewrites the Jackal Claw WAVs from the synth:
## `godot --headless --path game --script res://audio/sfx/jackal_claw/bake.gd`

const Synth := preload("res://audio/sfx/jackal_claw/jackal_claw_sfx_synth.gd")
const DIR := "res://audio/sfx/jackal_claw"


func _initialize() -> void:
	for cue: StringName in Synth.TAKES:
		for take: int in Synth.TAKES[cue]:
			var path: String = "%s/%s_%d.wav" % [DIR, cue, take + 1]
			var err: Error = Synth.build(cue, take + 1).save_to_wav(path)
			print("%s %s" % [path, error_string(err)])
	quit()
