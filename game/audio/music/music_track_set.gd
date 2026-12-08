class_name MusicTrackSet
extends Resource
## Data-driven vertical stem pack for `CombatMusic`.
## All streams in a track set must share BPM, loop length, and loop boundaries so
## `AudioStreamSynchronized` keeps every layer phase-locked. Leaving any stream null
## lets `CombatMusic` populate it with deterministic placeholder metal loops from `MetalLoopSynth`.

@export var track_id: StringName = &"combat_metal_default"
@export var display_name: String = "Outskirts Metal (Placeholder)"
@export_range(40.0, 240.0, 0.5) var bpm: float = 140.0
@export_range(2, 12, 1) var beats_per_bar: int = 4
@export_range(1, 32, 1) var loop_bars: int = 2
@export var is_placeholder: bool = true
@export_file("*.md") var recipe_path: String = "res://audio/music/combat_metal_default.prompt.md"
@export var licence: String = "CC0-1.0 (Swarm procedural placeholder; swap for commercially licensed AI stems)"

@export_group("Synchronized Stems")
## Sparse traversal ambience played outside arena fights.
@export var ambience: AudioStream = null
## Ordered combat wave layers: index 0 = Wave 1 (base), index 1 = Wave 2, index 2 = Wave 3+.
@export var wave_layers: Array[AudioStream] = []
## Peak intensity layer added on top while Rage is active.
@export var rage_peak: AudioStream = null


func get_bar_duration_s() -> float:
	return (60.0 / maxf(bpm, 1.0)) * float(maxi(beats_per_bar, 1))


func get_loop_duration_s() -> float:
	return get_bar_duration_s() * float(maxi(loop_bars, 1))


func get_wave_layer_count() -> int:
	return maxi(wave_layers.size(), 3)


func has_custom_streams() -> bool:
	if ambience == null or rage_peak == null or wave_layers.is_empty():
		return false
	for stream: AudioStream in wave_layers:
		if stream == null:
			return false
	return true
