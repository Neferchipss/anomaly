class_name MusicTrackSet
extends Resource
## One music theme for `CombatMusic`: one audio file per layer (see `README.md` in this folder).
## All files must share BPM, key and loop length so `AudioStreamSynchronized` keeps them locked.

@export var track_id: StringName = &""
@export var display_name: String = ""
@export_range(40.0, 240.0, 0.5) var bpm: float = 140.0
@export_range(2, 12, 1) var beats_per_bar: int = 4
@export_range(1, 64, 1) var loop_bars: int = 16
@export var is_placeholder: bool = true
@export_file("*.md") var recipe_path: String = ""
@export var licence: String = ""

@export_group("Layers")
## Played outside arena fights.
@export var ambience: AudioStream = null
## What each wave adds: index 0 = wave 1, index 1 = wave 2, index 2 = wave 3 and later.
@export var wave_layers: Array[AudioStream] = []
## Full-intensity mix that replaces the other layers while Rage is active.
@export var rage_peak: AudioStream = null

@export_group("Fallback")
## Folder holding `ambience`/`wave1`/`wave2`/`wave3`/`rage` `.ogg` files. Used when the layer fields above are empty.
@export_dir var audio_folder: String = ""
## Theme to play while this one's files are not there yet (NEFER makes them in Suno later).
@export var fallback: Resource = null

const LAYER_FILES: PackedStringArray = ["ambience", "wave1", "wave2", "wave3", "rage"]


func get_bar_duration_s() -> float:
	return (60.0 / maxf(bpm, 1.0)) * float(maxi(beats_per_bar, 1))


func get_loop_duration_s() -> float:
	return get_bar_duration_s() * float(maxi(loop_bars, 1))


## True when all five layers are set in the resource or exist as files in `audio_folder`.
## All or nothing: layers of two themes would drift apart (different tempo and loop length).
func has_audio() -> bool:
	if ambience != null and rage_peak != null and wave_layers.size() >= 3:
		return true
	if audio_folder.is_empty():
		return false
	for layer: String in LAYER_FILES:
		if not ResourceLoader.exists("%s/%s.ogg" % [audio_folder.trim_suffix("/"), layer]):
			return false
	return true


## The theme to actually play: this one when its audio exists, else the fallback chain, else this one.
## Loads the files from `audio_folder` into the layer fields the first time.
func resolve() -> Resource:
	if has_audio():
		if ambience == null or rage_peak == null or wave_layers.size() < 3:
			var base: String = audio_folder.trim_suffix("/")
			ambience = load("%s/ambience.ogg" % base)
			wave_layers = [load("%s/wave1.ogg" % base), load("%s/wave2.ogg" % base), load("%s/wave3.ogg" % base)]
			rage_peak = load("%s/rage.ogg" % base)
		return self
	if fallback != null and fallback.has_method(&"resolve"):
		return fallback.call(&"resolve")
	return self
