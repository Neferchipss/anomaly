class_name KillingYardController
extends Node3D
## Level 4 Arena 2 (The Killing Yard) scene controller.
## When Wave 3 begins a tremor from the wreck blows both east Munitions Bunker `BlastShutter`s open:
## the yard grows by 15 m, a flank loop and a supply cache open, and the Brute and Herald stride out.
## Re-locks the bunker on arena reset and triggers `SpawnChute` tells for each wave.

const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const BlastShutterScript := preload("res://levels/props/blast_shutter.gd")
const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")

## Emitted once per fight when the east bunker shutters begin to open.
signal bunker_opened()

## 1-based wave index that blows open the east bunker.
@export_range(1, 10, 1) var bunker_wave_index: int = 3
## How far the yard grows east when the bunker opens (metres).
@export var expansion_m: float = 15.0

var _bunker_open: bool = false

@onready var _arena: ArenaScript = get_node_or_null(^"Arena") as ArenaScript
@onready var _shutter_north: BlastShutterScript = get_node_or_null(^"BunkerNorthShutter") as BlastShutterScript
@onready var _shutter_south: BlastShutterScript = get_node_or_null(^"BunkerSouthShutter") as BlastShutterScript
@onready var _annex_roof: CSGBox3D = get_node_or_null(^"Geometry/AnnexProps/AnnexRoof") as CSGBox3D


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


## True once the east bunker has been blown open this fight.
func is_bunker_open() -> bool:
	return _bunker_open


## Both east bunker shutters (north first).
func get_bunker_shutters() -> Array[BlastShutterScript]:
	var shutters: Array[BlastShutterScript] = []
	if _shutter_north != null:
		shutters.append(_shutter_north)
	if _shutter_south != null:
		shutters.append(_shutter_south)
	return shutters


func _on_wave_started(started_arena_id: StringName, wave: int) -> void:
	if _arena == null or started_arena_id != _arena.resolved_arena_id():
		return
	if wave == bunker_wave_index and not _bunker_open:
		open_bunker()
	_trigger_wave_chute_tells(wave - 1)


## Blows the east bunker open (roof slab gone, both shutters lifting). `instant` skips the shutter animation.
func open_bunker(instant: bool = false) -> void:
	_bunker_open = true
	_set_annex_roof(false)
	for shutter: BlastShutterScript in get_bunker_shutters():
		shutter.unlock(instant)
	bunker_opened.emit()


## The tremor blows the bunker's roof slab off: it stops being solid and visible, so the open yard
## reads as having grown from above. Restored on arena reset.
func _set_annex_roof(present: bool) -> void:
	if _annex_roof == null:
		return
	_annex_roof.visible = present
	_annex_roof.use_collision = present


func _on_arena_reset() -> void:
	_bunker_open = false
	_set_annex_roof(true)
	for shutter: BlastShutterScript in get_bunker_shutters():
		shutter.lock(true)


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
