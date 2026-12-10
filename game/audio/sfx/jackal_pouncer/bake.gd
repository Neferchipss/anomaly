extends SceneTree
## Rewrites the Jackal Pouncer WAVs from the synth (#786), so the game never synthesizes them:
## `godot --headless --path game --script res://audio/sfx/jackal_pouncer/bake.gd`
## After baking, run `godot --headless --path game --import` and keep each `.wav.import` at `compress/mode=0`
## (the default QOA changes the peak and drops the loop); `hiss.wav.import` also needs `edit/loop_mode=2`.
## The whistle is baked for three tell lengths (short / normal / long); the Pouncer plays the nearest.

const Synth := preload("res://audio/combat_sfx_synth.gd")
const WhistleScript := preload("res://enemies/jackal_pouncer/pouncer_whistle.gd")
const DIR := "res://audio/sfx/jackal_pouncer"
## Tell lengths in seconds (`Tune.pouncer_tell_s` is 0.7; its range is 0.2..3.0).
const WHISTLE_TELLS := {&"whistle_short": 0.5, &"whistle_normal": 0.7, &"whistle_long": 1.0}


func _initialize() -> void:
	var cues := {
		&"hiss": Synth.build_pouncer_hiss_loop(),
		&"chime": WhistleScript.build_chime(),
		&"whoosh": Synth.build_pouncer_whoosh(),
		&"landing": Synth.build_pouncer_landing(),
		&"yelp": Synth.build_pouncer_yelp(),
		&"bottle_burst": Synth.build_pouncer_bottle_burst(),
		&"death": Synth.build_pouncer_death(),
	}
	for cue: StringName in WHISTLE_TELLS:
		cues[cue] = Synth.build_pouncer_whistle(WHISTLE_TELLS[cue])
	for cue: StringName in cues:
		var path: String = "%s/%s.wav" % [DIR, cue]
		var err: Error = (cues[cue] as AudioStreamWAV).save_to_wav(path)
		print("%s %s" % [path, error_string(err)])
	quit()
