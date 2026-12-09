class_name FurnaceFoundryController
extends Node3D
## Level 5 Arena 1 (The Furnace Foundry) scene controller.
## Fires each `SpawnChute` tell (0.7 s clang + dust) as its wave starts. The two `FurnaceVent`s run
## by themselves on staggered cycles (`Vent_NorthWest` / `Vent_NorthEast`); this script never touches them.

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


## The two furnace vents, west one first.
func get_vents() -> Array[FurnaceVent]:
	var vents: Array[FurnaceVent] = []
	for n: String in ["Vent_NorthWest", "Vent_NorthEast"]:
		var v := get_node_or_null(n) as FurnaceVent
		if v != null:
			vents.append(v)
	return vents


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
