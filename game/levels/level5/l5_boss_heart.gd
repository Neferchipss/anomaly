class_name BossHeartStage
extends Node3D
## Level 5 boss stage: the Heart of the Wreck (task #448).
## A 56 m circular reactor hall built so any multi-phase boss can plug in (council D-004).
## The stage owns the shell, the entry seal, fodder spawning and the phase signal; the boss task
## parents its rig under `BossAnchor` and drives `start_phase(n)` / `spawn_wave(...)`.
##
## Hooks for the boss task:
## - Group `boss_stage` (set on the scene root): how the `BossController` finds the stage (`boss` contract).
## - `BossAnchor` (Marker3D, empty): where the boss sits (plinth top, 1.5 m).
## - `phase_changed(phase)`: emitted by `start_phase`. Phases are 1-based.
## - `spawn_wave_requested(count, chutes)` then `fodder_spawned(enemy)`: fodder from the 4 rim chutes.
## - `fight_started(body)` / `fight_ended()`: the entry shutter seals on start and opens on end.

const BlastShutterScript := preload("res://levels/props/blast_shutter.gd")
const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")
const SupplyStationScript := preload("res://levels/level5/l5_supply_station.gd")

## Emitted when the player crosses the fight trigger; the entry shutter is already closing.
signal fight_started(player: Node3D)
## Emitted by `start_phase(n)` (1-based). The boss task listens to this to switch attack sets.
signal phase_changed(phase: int)
## Emitted before a fodder wave leaves the chutes.
signal spawn_wave_requested(count: int, chutes: Array)
## Emitted once per fodder enemy when its chute tell finishes and it enters the hall.
signal fodder_spawned(enemy: Node3D)
## Emitted by `end_fight()` once the entry shutter is unsealed.
signal fight_ended()

## Where the boss sits (an empty `Marker3D`).
@export var boss_anchor_path: NodePath = ^"BossAnchor"
## The single entry `BlastShutter` (sealed on fight start).
@export var entry_shutter_path: NodePath = ^"EntryShutter"
## Parent of the 4 rim `SpawnChute`s.
@export var spawn_chutes_path: NodePath = ^"SpawnChutes"
## Parent of the 8 crane `GrapplePoint`s.
@export var grapple_points_path: NodePath = ^"GrapplePoints"
## Parent of the rotating ammo/health stations.
@export var supply_stations_path: NodePath = ^"SupplyStations"
## Where spawned fodder is added.
@export var enemies_path: NodePath = ^"Enemies"
## Area3D that starts the fight (just inside the entry, never in the doorway).
@export var fight_trigger_path: NodePath = ^"FightTrigger"

@export_group("Fodder")
## Fodder scene the stage spawns on its own (a boss task may pass another to `spawn_wave`).
@export var fodder_scene: PackedScene
## Fodder per phase, indexed by phase number (index 0 unused). One enemy per chute at most, so 4 is the cap.
@export var phase_fodder_counts: Array[int] = [0, 0, 4, 4, 4]

var _phase: int = 0
var _fight_active: bool = false
var _target: Node3D = null

@onready var _boss_anchor: Marker3D = get_node_or_null(boss_anchor_path) as Marker3D
@onready var _entry_shutter: BlastShutterScript = get_node_or_null(entry_shutter_path) as BlastShutterScript
@onready var _enemies: Node = get_node_or_null(enemies_path)


func _ready() -> void:
	var trigger: Area3D = get_node_or_null(fight_trigger_path) as Area3D
	if trigger != null and not trigger.body_entered.is_connected(_on_trigger_body_entered):
		trigger.body_entered.connect(_on_trigger_body_entered)
	if not Events.player_respawned.is_connected(reset_fight):
		Events.player_respawned.connect(reset_fight)


func _exit_tree() -> void:
	if Events.player_respawned.is_connected(reset_fight):
		Events.player_respawned.disconnect(reset_fight)


func get_boss_anchor() -> Marker3D:
	return _boss_anchor


func get_entry_shutter() -> BlastShutterScript:
	return _entry_shutter


func get_phase() -> int:
	return _phase


func is_fight_active() -> bool:
	return _fight_active


## The 8 crane hooks in ring order (each one within grapple range of the next).
func get_grapple_hooks() -> Array[Node3D]:
	var hooks: Array[Node3D] = []
	var root: Node = get_node_or_null(grapple_points_path)
	if root != null:
		for child: Node in root.get_children():
			if child is Node3D:
				hooks.append(child as Node3D)
	return hooks


## The 4 rim spawn chutes.
func get_spawn_chutes() -> Array[SpawnChuteScript]:
	var chutes: Array[SpawnChuteScript] = []
	var root: Node = get_node_or_null(spawn_chutes_path)
	if root != null:
		for child: Node in root.get_children():
			if child is SpawnChuteScript:
				chutes.append(child as SpawnChuteScript)
	return chutes


func get_supply_stations() -> Array[SupplyStationScript]:
	var stations: Array[SupplyStationScript] = []
	var root: Node = get_node_or_null(supply_stations_path)
	if root != null:
		for child: Node in root.get_children():
			if child is SupplyStationScript:
				stations.append(child as SupplyStationScript)
	return stations


## Closes the entry shutter. Idempotent.
func seal_entry(instant: bool = false) -> void:
	if _entry_shutter != null:
		_entry_shutter.lock(instant)


## Opens the entry shutter. Idempotent.
func unseal_entry(instant: bool = false) -> void:
	if _entry_shutter != null:
		_entry_shutter.unlock(instant)


## Starts the fight: seals the entry, begins phase 1. Idempotent. `body` becomes the fodder's target.
func begin_fight(body: Node3D = null) -> void:
	if _fight_active:
		return
	_fight_active = true
	_target = body
	seal_entry()
	fight_started.emit(body)
	start_phase(1)


## Ends the fight (boss dead): unseals the entry and stops chute tells.
func end_fight() -> void:
	if not _fight_active:
		return
	_fight_active = false
	_cancel_chutes()
	unseal_entry()
	fight_ended.emit()


## Switches to `phase` (1-based) and emits `phase_changed`. If `phase_fodder_counts` asks for fodder
## in that phase, a wave leaves the chutes. Also the debug entry point: `start_phase(2)` works
## without a boss in the scene.
func start_phase(phase: int) -> void:
	_phase = phase
	phase_changed.emit(phase)
	var count: int = 0
	if phase >= 0 and phase < phase_fodder_counts.size():
		count = phase_fodder_counts[phase]
	if count > 0 and fodder_scene != null:
		spawn_wave(count, fodder_scene)


## Sends `count` enemies of `scene` out of the rim chutes, one per chute in turn (the boss task
## decides when and what). Returns the number of spawn requests made.
func spawn_wave(count: int, scene: PackedScene = null) -> int:
	var chosen: PackedScene = scene if scene != null else fodder_scene
	var chutes: Array[SpawnChuteScript] = get_spawn_chutes()
	if chosen == null or chutes.is_empty() or count <= 0:
		return 0
	spawn_wave_requested.emit(count, chutes)
	for i: int in range(count):
		_spawn_from_chute(chutes[i % chutes.size()], chosen)
	return count


## Puts the stage back to its pre-fight state (player respawned): fodder cleared, shutter open.
func reset_fight() -> void:
	_cancel_chutes()
	if _enemies != null:
		for e: Node in _enemies.get_children():
			e.queue_free()
	_fight_active = false
	_phase = 0
	_target = null
	unseal_entry(true)
	for s: SupplyStationScript in get_supply_stations():
		s.reset()


func _spawn_from_chute(chute: SpawnChuteScript, scene: PackedScene) -> void:
	var node: Node3D = await chute.spawn(scene, _enemies)
	if node == null or not is_instance_valid(node):
		return
	if _target != null and is_instance_valid(_target) and node.has_method(&"set_target"):
		node.call(&"set_target", _target)
	fodder_spawned.emit(node)


func _cancel_chutes() -> void:
	for c: SpawnChuteScript in get_spawn_chutes():
		c.cancel_pending()


func _on_trigger_body_entered(body: Node3D) -> void:
	if _fight_active or not (body is Player):
		return
	# body_entered fires inside the physics flush; start on the next idle frame.
	begin_fight.call_deferred(body)
