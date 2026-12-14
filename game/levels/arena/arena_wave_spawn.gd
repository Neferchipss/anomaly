class_name ArenaWaveSpawn
extends Resource
## One enemy spawn group inside an `ArenaWave`: which scene, how many, and which spawn markers.

## Enemy scene to instantiate (any scene with a `Damageable` or stand-in emitting `Events.enemy_killed`).
@export var enemy_scene: PackedScene
## Number of enemies to spawn for this entry.
@export_range(1, 64, 1) var count: int = 1
## Names (or relative paths under the Arena's SpawnPoints) of Marker3D nodes to spawn at.
## When empty, the Arena distributes spawns round-robin across all of its spawn markers.
@export var spawn_marker_names: Array[StringName] = []

## Seconds after the wave starts before this group's chutes open (a wave that arrives in two groups). Chute spawns only.
@export_range(0.0, 60.0, 0.5) var start_delay_s: float = 0.0


func is_valid() -> bool:
	return enemy_scene != null and count > 0
