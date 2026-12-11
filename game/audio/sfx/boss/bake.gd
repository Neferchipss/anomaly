extends SceneTree
## Rewrites the boss WAVs from the synths (editor / headless only, never run in game):
## `godot --headless --path game --script res://audio/sfx/boss/bake.gd`
## Every `boss_sfx_synth.gd` cue is a one-shot. The Core's two tell cues (`boss_core_audio.gd`) are
## baked at the default tell lengths as `core_chime.wav` and `core_roar.wav`.

const Synth := preload("res://audio/sfx/boss/boss_sfx_synth.gd")
const CoreSynth := preload("res://enemies/boss/boss_core_audio.gd")
const DIR := "res://audio/sfx/boss"


func _initialize() -> void:
	for cue: StringName in Synth.CUES:
		_save(Synth.build(cue), "%s/%s.wav" % [DIR, cue])
	_save(CoreSynth.build_chime(), "%s/core_chime.wav" % DIR)
	_save(CoreSynth.build_roar(), "%s/core_roar.wav" % DIR)
	quit()


func _save(wav: AudioStreamWAV, path: String) -> void:
	print("%s %s" % [path, error_string(wav.save_to_wav(path))])
