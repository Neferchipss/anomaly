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


func get_bar_duration_s() -> float:
	return (60.0 / maxf(bpm, 1.0)) * float(maxi(beats_per_bar, 1))


func get_loop_duration_s() -> float:
	return get_bar_duration_s() * float(maxi(loop_bars, 1))
