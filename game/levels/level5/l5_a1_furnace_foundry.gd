class_name FurnaceFoundryController
extends Node3D
## Level 5 Arena 1 (The Furnace Foundry) scene controller.
## Fires each `SpawnChute` tell (0.7 s clang + dust) as its wave starts; a second Brute of the same wave
## comes `BRUTE_GAP_S` later, with its chute's warning at that moment. The two `FurnaceVent`s run
## by themselves on staggered cycles (`Vent_NorthWest` / `Vent_NorthEast`); this script never touches them.
## Also holds this hall's Kites at 10-12 m: a Kite measures its own band (6-12 m) from the player's
## feet, which from a 6 m ring would carry it up between the trusses.

const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")

## Seconds between two Brutes of one wave.
const BRUTE_GAP_S := 4.0
const BRUTE_SCENE := "res://enemies/brute/brute.tscn"
## Kite height over the hall floor (y = 0). The top stays 1.2 m under the trusses (13 m).
const KITE_MIN_Y := 10.0
const KITE_MAX_Y := 11.8
## Faster than the Kite's own 3 m/s climb, so it cannot drift out of the band.
const KITE_CORRECT_MPS := 6.0

@onready var _arena: ArenaScript = get_node_or_null(^"Arena") as ArenaScript


func _ready() -> void:
	process_physics_priority = 1  # after the Kites have moved
	if not Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.connect(_on_wave_started)


func _exit_tree() -> void:
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)


func _physics_process(delta: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(&"scrap_kite"):
		var kite := node as Node3D
		# A shot-down Kite has to fall.
		if kite == null or not is_ancestor_of(kite) or kite.get("is_dead") == true:
			continue
		var y: float = kite.global_position.y
		var wanted: float = clampf(y, KITE_MIN_Y, KITE_MAX_Y)
		if not is_equal_approx(y, wanted):
			kite.global_position.y = move_toward(y, wanted, KITE_CORRECT_MPS * delta)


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
	_trigger_wave_chute_tells(wave - 1, _hold_back_later_brutes())


## Delays every Brute after the first by `BRUTE_GAP_S` each and returns their markers. `Arena` has no
## per-enemy delay, so this lengthens its pending chute spawns: `wave_started` fires once they are queued.
## They still count as alive and as threat while they wait.
func _hold_back_later_brutes() -> Array[StringName]:
	var held: Array[StringName] = []
	var brutes: int = 0
	for pending: ArenaScript.PendingSpawn in _arena._pending_spawns:
		if pending.scene.resource_path != BRUTE_SCENE:
			continue
		if brutes > 0:
			pending.delay_s += BRUTE_GAP_S * brutes
			held.append(StringName(pending.marker.name))
		brutes += 1
	return held


## Previews the tells of the wave's chutes, except `held` ones: those warn when their enemy comes.
func _trigger_wave_chute_tells(wave_index: int, held: Array[StringName]) -> void:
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
			if triggered.has(marker_name) or held.has(marker_name):
				continue
			triggered[marker_name] = true
			var node: Node = spawns_container.get_node_or_null(NodePath(String(marker_name)))
			if node is SpawnChuteScript:
				(node as SpawnChuteScript).trigger_tell_preview(true)
