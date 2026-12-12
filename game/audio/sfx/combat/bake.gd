extends SceneTree
## Rewrites the combat cue AudioStreamWAV resources (`.res`, lossless, loop kept, no import step) from the synth (#786), so the level load never synthesizes them:
## `godot --headless --path game --script res://audio/sfx/combat/bake.gd`

const Synth := preload("res://audio/combat_sfx_synth.gd")
const DIR := "res://audio/sfx/combat"


func _initialize() -> void:
	var cues := {
		&"parry_clang": Synth.build_parry_clang(),
		&"parry_chime": Synth.build_parry_chime(),
		&"weakpoint_hit": Synth.build_weakpoint_hit(false),
		&"rage_weakpoint_hit": Synth.build_weakpoint_hit(true),
		&"body_hit": Synth.build_body_hit(),
		&"kill_sting": Synth.build_kill_sting(false),
		&"kill_sting_weakpoint": Synth.build_kill_sting(true),
	}
	for cue: StringName in cues:
		var path: String = "%s/%s.res" % [DIR, cue]
		var err: Error = ResourceSaver.save(cues[cue] as AudioStreamWAV, path)
		print("%s %s" % [path, error_string(err)])
	quit()
