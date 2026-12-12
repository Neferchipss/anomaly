extends SceneTree
## Rewrites the Pouncer placeholder whistle and parry chime AudioStreamWAV resources (`.res`, lossless, loop kept, no import step) from the synth (#786), so the game never synthesizes them:
## `godot --headless --path game --script res://audio/sfx/jackal_pouncer/bake.gd`
## The whistle is baked for three tell lengths (short / normal / long); the Pouncer plays the nearest.

const Synth := preload("res://audio/combat_sfx_synth.gd")
const WhistleScript := preload("res://enemies/jackal_pouncer/pouncer_whistle.gd")
const DIR := "res://audio/sfx/jackal_pouncer"
## Tell lengths in seconds (`Tune.pouncer_tell_s` is 0.7; its range is 0.2..3.0).
const WHISTLE_TELLS := {&"whistle_short": 0.5, &"whistle_normal": 0.7, &"whistle_long": 1.0}


func _initialize() -> void:
	var cues := {&"chime": WhistleScript.build_chime()}
	for cue: StringName in WHISTLE_TELLS:
		cues[cue] = Synth.build_pouncer_whistle(WHISTLE_TELLS[cue])
	for cue: StringName in cues:
		var path: String = "%s/%s.res" % [DIR, cue]
		var err: Error = ResourceSaver.save(cues[cue] as AudioStreamWAV, path)
		print("%s %s" % [path, error_string(err)])
	quit()
