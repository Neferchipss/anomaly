class_name ArenaWave
extends Resource
## Data definition for a single combat wave inside an `Arena`.

const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")

## Enemy groups spawned together when this wave starts.
@export var spawns: Array[ArenaWaveSpawnScript] = []
## Optional override for the remaining-enemy fraction that starts the next wave.
## Any negative value uses `Tune.data.arena_wave_advance_ratio` (~0.20).
@export_range(-1.0, 1.0, 0.05) var advance_ratio_override: float = -1.0


func total_count() -> int:
	var total: int = 0
	for entry: ArenaWaveSpawnScript in spawns:
		if entry != null and entry.is_valid():
			total += entry.count
	return total


func resolved_advance_ratio() -> float:
	if advance_ratio_override >= 0.0:
		return clampf(advance_ratio_override, 0.0, 1.0)
	return clampf(Tune.data.arena_wave_advance_ratio, 0.0, 1.0)
