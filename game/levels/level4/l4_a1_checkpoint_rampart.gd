class_name CheckpointRampartController
extends Node3D
## Level 4 Arena 1 (Checkpoint Rampart) scene controller (Task #449).
## Plays the 0.7 s `SpawnChute` clang + dust tell for the chutes a wave is about to use (the Herald's
## east-roof hutch in Wave 2 included). Doors, waves and lockdown are handled by `Arena`.

const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")

@onready var _arena: ArenaScript = get_node_or_null(^"Arena") as ArenaScript


func _ready() -> void:
	if not Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.connect(_on_wave_started)


func _exit_tree() -> void:
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)


func _on_wave_started(started_arena_id: StringName, wave: int) -> void:
	if _arena == null or started_arena_id != _arena.resolved_arena_id():
		return
	_trigger_wave_chute_tells(wave - 1)


func _trigger_wave_chute_tells(wave_index: int) -> void:
	if wave_index < 0 or wave_index >= _arena.waves.size():
		return
	var wave_res: ArenaWaveScript = _arena.waves[wave_index]
	var spawns_container: Node = _arena.get_node_or_null(^"SpawnPoints")
	if wave_res == null or spawns_container == null:
		return
	var triggered: Dictionary[StringName, bool] = {}
	for entry: ArenaWaveSpawnScript in wave_res.spawns:
		if entry == null:
			continue
		for marker_name: StringName in entry.spawn_marker_names:
			if triggered.has(marker_name):
				continue
			triggered[marker_name] = true
			var node: Node = spawns_container.get_node_or_null(NodePath(String(marker_name)))
			if node is SpawnChuteScript:
				(node as SpawnChuteScript).trigger_tell_preview(true)
