class_name OverpassPlazaController
extends Node3D
## Level 3 Arena 2 (Overpass Plaza) scene controller.
## Opens the north tunnel `BlastShutter` when Wave 2 begins so the Brute bursts into the plaza,
## triggers `SpawnChute` tells for active wave chutes, and re-locks the tunnel on arena reset.

const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const BlastShutterScript := preload("res://levels/props/blast_shutter.gd")
const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")

## 1-based wave index that blasts open the north tunnel for the Brute.
@export_range(1, 10, 1) var brute_wave_index: int = 2

@onready var _arena: ArenaScript = get_node_or_null(^"Arena") as ArenaScript
@onready var _north_tunnel_shutter: BlastShutterScript = get_node_or_null(^"NorthTunnelShutter") as BlastShutterScript
@onready var _kite_orbit: Marker3D = get_node_or_null(^"KiteOrbit1") as Marker3D


func _ready() -> void:
	if not Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.connect(_on_wave_started)
	if _arena != null and not _arena.arena_reset.is_connected(_on_arena_reset):
		_arena.arena_reset.connect(_on_arena_reset)


func _exit_tree() -> void:
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if _arena != null and _arena.arena_reset.is_connected(_on_arena_reset):
		_arena.arena_reset.disconnect(_on_arena_reset)


## Returns the Wave-2 Brute north tunnel `BlastShutter`.
func get_north_tunnel_shutter() -> BlastShutterScript:
	return _north_tunnel_shutter


## Returns the reserved aerial marker for the later Scrap Kite wave hook-up.
func get_kite_orbit_marker() -> Marker3D:
	return _kite_orbit


func _on_wave_started(started_arena_id: StringName, wave: int) -> void:
	if _arena == null or started_arena_id != _arena.resolved_arena_id():
		return
	if wave == brute_wave_index and _north_tunnel_shutter != null:
		_north_tunnel_shutter.unlock()
	_trigger_wave_chute_tells(wave - 1)


func _on_arena_reset() -> void:
	if _north_tunnel_shutter != null:
		_north_tunnel_shutter.lock(true)


func _trigger_wave_chute_tells(wave_index: int) -> void:
	if _arena == null or wave_index < 0 or wave_index >= _arena.waves.size():
		return
	var wave_res: ArenaWaveScript = _arena.waves[wave_index]
	if wave_res == null:
		return
	var spawns_container: Node = _arena.get_node_or_null(^"SpawnPoints")
	if spawns_container == null:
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
