class_name Arena
extends Node3D
## Enemy-agnostic combat arena controller: trigger lock-in, data-driven waves, and clear unlock.
## Drop into a level with child `TriggerVolume` (Area3D), `Doors` (ArenaDoor children),
## `SpawnPoints` (Marker3D children), and optional `CheckpointSpawn` (Marker3D).

const ArenaCheckpointScript := preload("res://levels/arena/arena_checkpoint.gd")
const ArenaDoorScript := preload("res://levels/arena/arena_door.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const PlayerScript := preload("res://player/player.gd")

const THRESHOLD_EPSILON := 0.0001

enum State { IDLE, ACTIVE, CLEARED }

## Emitted once when the player triggers the arena and the entry checkpoint snapshot is saved.
signal checkpoint_saved(checkpoint: Resource)

## Identifier emitted on `Events.arena_started`, `Events.wave_started`, and `Events.arena_cleared`.
## Falls back to `StringName(name)` when left empty.
@export var arena_id: StringName = &""
## Ordered list of waves spawned in this arena.
@export var waves: Array[ArenaWaveScript] = []

@export_group("Scene Wiring")
@export var trigger_volume_path: NodePath = NodePath("TriggerVolume")
@export var doors_container_path: NodePath = NodePath("Doors")
## Optional explicit door paths in addition to any `ArenaDoor` children under `Doors`.
@export var door_paths: Array[NodePath] = []
@export var spawn_points_container_path: NodePath = NodePath("SpawnPoints")
@export var checkpoint_spawn_path: NodePath = NodePath("CheckpointSpawn")
@export var enemy_parent_path: NodePath = NodePath("Enemies")
## Group name recognised as the player on trigger entry (in addition to `Player` instances).
@export var trigger_group: StringName = &"player"

## Snapshot captured when the arena starts; exposed for the death/restart system.
var entry_checkpoint: ArenaCheckpointScript = null

var _state: State = State.IDLE
var _trigger: Area3D = null
var _doors: Array[ArenaDoorScript] = []
var _spawn_points: Array[Marker3D] = []
var _spawn_points_by_name: Dictionary[StringName, Marker3D] = {}
var _current_wave_index: int = -1
var _current_wave_total: int = 0
var _current_wave_alive: int = 0
## Maps spawned enemy `instance_id` -> `wave_index` so every kill is counted once and scoped to its wave.
var _tracked_enemies: Dictionary[int, int] = {}
var _entering_body: Node3D = null
var _tearing_down: bool = false

var _last_player_health: float = 0.0
var _last_player_max_health: float = 0.0
var _last_weapon_mode: StringName = &""
var _last_ammo_in_mag: Dictionary[StringName, int] = {}
var _last_ammo_reserve: Dictionary[StringName, int] = {}


func _ready() -> void:
	_last_player_health = Tune.data.player_max_health
	_last_player_max_health = Tune.data.player_max_health
	refresh_references()
	_connect_bus()


func _exit_tree() -> void:
	_tearing_down = true
	_disconnect_bus()


## Re-scans trigger, doors, and spawn points (useful when assembling an Arena from code).
func refresh_references() -> void:
	if _trigger != null and _trigger.body_entered.is_connected(_on_trigger_body_entered):
		_trigger.body_entered.disconnect(_on_trigger_body_entered)
	_trigger = _find_trigger()
	if _trigger != null:
		_trigger.body_entered.connect(_on_trigger_body_entered)

	_doors.clear()
	for door_path: NodePath in door_paths:
		var node: Node = get_node_or_null(door_path)
		if node is ArenaDoorScript and not _doors.has(node):
			_doors.append(node as ArenaDoorScript)
	var doors_container: Node = get_node_or_null(doors_container_path)
	if doors_container != null:
		for child: Node in doors_container.get_children():
			if child is ArenaDoorScript and not _doors.has(child):
				_doors.append(child as ArenaDoorScript)
	for child: Node in get_children():
		if child is ArenaDoorScript and not _doors.has(child):
			_doors.append(child as ArenaDoorScript)

	_spawn_points.clear()
	_spawn_points_by_name.clear()
	var checkpoint_node: Node = get_node_or_null(checkpoint_spawn_path)
	var spawns_container: Node = get_node_or_null(spawn_points_container_path)
	if spawns_container != null:
		for child: Node in spawns_container.get_children():
			if child is Marker3D:
				_register_spawn_point(child as Marker3D)
	else:
		for child: Node in get_children():
			if child is Marker3D and child != checkpoint_node:
				_register_spawn_point(child as Marker3D)


## Starts the arena encounter (idempotent: ignored if already active or cleared).
func start_arena(entering_body: Node3D = null) -> void:
	if _state != State.IDLE:
		return
	_state = State.ACTIVE
	_entering_body = entering_body
	entry_checkpoint = _capture_checkpoint(entering_body)
	checkpoint_saved.emit(entry_checkpoint)

	for door: ArenaDoorScript in _doors:
		door.lock()

	Events.arena_started.emit(resolved_arena_id())

	if waves.is_empty():
		_clear_arena()
		return
	_start_wave(0)


func resolved_arena_id() -> StringName:
	return arena_id if arena_id != &"" else StringName(name)


func get_state() -> State:
	return _state


func is_active() -> bool:
	return _state == State.ACTIVE


func is_cleared() -> bool:
	return _state == State.CLEARED


## 1-based index of the current wave, or `0` before the arena starts.
func get_current_wave() -> int:
	return _current_wave_index + 1


func get_wave_count() -> int:
	return waves.size()


func get_alive_enemy_count() -> int:
	return _tracked_enemies.size()


func get_current_wave_alive_count() -> int:
	return _current_wave_alive


func get_doors() -> Array[ArenaDoorScript]:
	return _doors.duplicate()


func get_spawn_points() -> Array[Marker3D]:
	return _spawn_points.duplicate()


func get_checkpoint() -> ArenaCheckpointScript:
	return entry_checkpoint


func has_checkpoint() -> bool:
	return entry_checkpoint != null


func _connect_bus() -> void:
	if not Events.enemy_killed.is_connected(_on_events_enemy_killed):
		Events.enemy_killed.connect(_on_events_enemy_killed)
	if not Events.player_health_changed.is_connected(_on_player_health_changed):
		Events.player_health_changed.connect(_on_player_health_changed)
	if not Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	if not Events.ammo_changed.is_connected(_on_ammo_changed):
		Events.ammo_changed.connect(_on_ammo_changed)


func _disconnect_bus() -> void:
	if Events.enemy_killed.is_connected(_on_events_enemy_killed):
		Events.enemy_killed.disconnect(_on_events_enemy_killed)
	if Events.player_health_changed.is_connected(_on_player_health_changed):
		Events.player_health_changed.disconnect(_on_player_health_changed)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)
	if Events.ammo_changed.is_connected(_on_ammo_changed):
		Events.ammo_changed.disconnect(_on_ammo_changed)


func _find_trigger() -> Area3D:
	var by_path: Node = get_node_or_null(trigger_volume_path)
	if by_path is Area3D:
		return by_path as Area3D
	for child: Node in get_children():
		if child is Area3D:
			return child as Area3D
	return null


func _register_spawn_point(marker: Marker3D) -> void:
	if not _spawn_points.has(marker):
		_spawn_points.append(marker)
	_spawn_points_by_name[StringName(marker.name)] = marker


func _resolve_enemy_parent() -> Node:
	var container: Node = get_node_or_null(enemy_parent_path)
	return container if container != null else self


func _resolve_markers_for_entry(entry: ArenaWaveSpawnScript) -> Array[Marker3D]:
	var markers: Array[Marker3D] = []
	for marker_name: StringName in entry.spawn_marker_names:
		if _spawn_points_by_name.has(marker_name):
			markers.append(_spawn_points_by_name[marker_name])
			continue
		var by_path: Node = get_node_or_null(NodePath(String(marker_name)))
		if by_path is Marker3D:
			markers.append(by_path as Marker3D)
	if markers.is_empty():
		markers = _spawn_points.duplicate()
	return markers


func _start_wave(wave_index: int) -> void:
	_current_wave_index = wave_index
	_current_wave_total = 0
	_current_wave_alive = 0

	var wave: ArenaWaveScript = waves[wave_index]
	var enemy_parent: Node = _resolve_enemy_parent()

	if wave != null:
		for entry: ArenaWaveSpawnScript in wave.spawns:
			if entry == null or not entry.is_valid():
				continue
			var markers: Array[Marker3D] = _resolve_markers_for_entry(entry)
			for i: int in range(entry.count):
				var spawned: Node = entry.enemy_scene.instantiate()
				if spawned == null:
					continue
				enemy_parent.add_child(spawned)
				if spawned is Node3D:
					var spawn_xf: Transform3D = global_transform
					if not markers.is_empty():
						var marker: Marker3D = markers[i % markers.size()]
						spawn_xf = marker.global_transform
						@warning_ignore("integer_division")
						var slot: int = i / markers.size()
						if slot > 0:
							var side: float = 1.0 if (slot % 2) == 1 else -1.0
							@warning_ignore("integer_division")
							var step: int = (slot + 1) / 2
							spawn_xf.origin += marker.global_basis.x * (side * float(step) * 1.1)
					(spawned as Node3D).global_transform = spawn_xf
				if _entering_body != null and spawned.has_method(&"set_target"):
					spawned.call(&"set_target", _entering_body)
				_track_enemy(spawned, wave_index)
				_current_wave_total += 1
				_current_wave_alive += 1

	Events.wave_started.emit(resolved_arena_id(), wave_index + 1)
	_evaluate_wave_progress()


func _track_enemy(enemy: Node, wave_index: int) -> void:
	var enemy_id: int = enemy.get_instance_id()
	_tracked_enemies[enemy_id] = wave_index

	# TODO(damage-contract): Once contract `damage` merges from the health/weakpoints task,
	# bind strictly to the contract's `Damageable` child component and remove the stand-in
	# `Events.enemy_killed`-only fallback if redundant.
	var damageable_node: Node = _find_damageable(enemy)
	if damageable_node != null:
		_connect_died_signal(damageable_node, enemy_id)

	enemy.tree_exiting.connect(func() -> void:
		if not _tearing_down:
			_mark_enemy_dead(enemy_id)
	)


func _find_damageable(enemy: Node) -> Node:
	var named: Node = enemy.get_node_or_null("Damageable")
	if named != null and named.has_signal(&"died"):
		return named
	for child: Node in enemy.get_children():
		if child.has_signal(&"died"):
			return child
	if enemy.has_signal(&"died"):
		return enemy
	return null


func _connect_died_signal(node: Node, enemy_id: int) -> void:
	var arg_count: int = -1
	for sig_info: Dictionary in node.get_signal_list():
		if StringName(sig_info.get("name", &"")) == &"died":
			arg_count = (sig_info.get("args", []) as Array).size()
			break
	match arg_count:
		0:
			node.connect(&"died", func() -> void: _mark_enemy_dead(enemy_id))
		1:
			node.connect(&"died", func(_arg0: Variant) -> void: _mark_enemy_dead(enemy_id))
		2:
			node.connect(&"died", func(_arg0: Variant, _arg1: Variant) -> void: _mark_enemy_dead(enemy_id))
		_:
			pass


func _mark_enemy_dead(enemy_id: int) -> void:
	if _state != State.ACTIVE:
		return
	if not _tracked_enemies.has(enemy_id):
		return
	var wave_index: int = _tracked_enemies[enemy_id]
	_tracked_enemies.erase(enemy_id)
	if wave_index == _current_wave_index:
		_current_wave_alive = maxi(0, _current_wave_alive - 1)
	_evaluate_wave_progress()


func _evaluate_wave_progress() -> void:
	if _state != State.ACTIVE:
		return
	var has_next_wave: bool = _current_wave_index + 1 < waves.size()
	if has_next_wave:
		var current_wave: ArenaWaveScript = waves[_current_wave_index]
		var ratio: float = current_wave.resolved_advance_ratio() if current_wave != null \
				else clampf(Tune.data.arena_wave_advance_ratio, 0.0, 1.0)
		var at_threshold: bool = _current_wave_total == 0 \
				or float(_current_wave_alive) <= float(_current_wave_total) * ratio + THRESHOLD_EPSILON
		if at_threshold:
			_start_wave(_current_wave_index + 1)
			return
	elif _tracked_enemies.is_empty():
		_clear_arena()


func _clear_arena() -> void:
	if _state != State.ACTIVE:
		return
	_state = State.CLEARED
	for door: ArenaDoorScript in _doors:
		door.unlock()
	Events.arena_cleared.emit(resolved_arena_id())


func _capture_checkpoint(entering_body: Node3D) -> ArenaCheckpointScript:
	var checkpoint := ArenaCheckpointScript.new()
	checkpoint.arena_id = resolved_arena_id()
	var marker: Node = get_node_or_null(checkpoint_spawn_path)
	if marker is Marker3D:
		checkpoint.spawn_transform = (marker as Marker3D).global_transform
	elif entering_body != null:
		checkpoint.spawn_transform = entering_body.global_transform
	else:
		checkpoint.spawn_transform = global_transform
	checkpoint.player_health = _last_player_health
	checkpoint.player_max_health = _last_player_max_health
	checkpoint.weapon_mode = _last_weapon_mode
	checkpoint.ammo_in_mag.assign(_last_ammo_in_mag)
	checkpoint.ammo_reserve.assign(_last_ammo_reserve)
	checkpoint.saved_at_msec = Time.get_ticks_msec()
	return checkpoint


func _is_player_body(body: Node3D) -> bool:
	if body == null:
		return false
	return body is PlayerScript or body.is_in_group(trigger_group)


func _on_trigger_body_entered(body: Node3D) -> void:
	if _state != State.IDLE:
		return
	if _is_player_body(body):
		start_arena(body)


func _on_events_enemy_killed(enemy: Node, _by_weakpoint: bool) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	_mark_enemy_dead(enemy.get_instance_id())


func _on_player_health_changed(health: float, max_health: float) -> void:
	_last_player_health = health
	_last_player_max_health = max_health


func _on_weapon_mode_changed(mode: StringName) -> void:
	_last_weapon_mode = mode


func _on_ammo_changed(mode: StringName, in_mag: int, reserve: int) -> void:
	_last_ammo_in_mag[mode] = in_mag
	_last_ammo_reserve[mode] = reserve
