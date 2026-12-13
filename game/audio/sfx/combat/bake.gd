extends SceneTree
## Rewrites the two kill sting AudioStreamWAV resources (`.res`, lossless, no import step) from the synth (#745),
## so no sound is synthesized at runtime. Every other combat sound is a recorded take since #844:
## `godot --headless --path game --script res://audio/sfx/combat/bake.gd`

const Synth := preload("res://audio/combat_sfx_synth.gd")
const DIR := "res://audio/sfx/combat"


func _initialize() -> void:
	var cues := {
		&"kill_sting": Synth.build_kill_sting(false),
		&"kill_sting_weakpoint": Synth.build_kill_sting(true),
	}
	for cue: StringName in cues:
		var path: String = "%s/%s.res" % [DIR, cue]
		var err: Error = ResourceSaver.save(cues[cue] as AudioStreamWAV, path)
		print("%s %s" % [path, error_string(err)])
	quit()
