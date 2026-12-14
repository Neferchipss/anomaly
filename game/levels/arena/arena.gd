class_name Arena
extends Node3D
## Enemy-agnostic combat arena controller: trigger lock-in, data-driven waves, and clear unlock.
## Drop into a level with child `TriggerVolume` (Area3D), `Doors` (ArenaDoor children),
## `SpawnPoints` (Marker3D children), and optional `CheckpointSpawn` (Marker3D).

const ArenaCheckpointScript := preload("res://levels/arena/arena_checkpoint.gd")
const ArenaDoorScript := preload("res://levels/arena/arena_door.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const ParryableAttackScript := preload("res://combat/parryable_attack.gd")
const PickupScript := preload("res://pickups/pickup.gd")
const PlayerScript := preload("res://player/player.gd")
const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")

## Seconds the first wave waits for the prewarm at most.
const PREWARM_MAX_WAIT_S := 1.0
const PREWARM_DEPTH := -200.0
const THRESHOLD_EPSILON := 0.0001

## The fight also starts for a player who never touches the trigger box (#2295): this far past the entrance door...
const ENTRY_DEPTH_M := 1.2
## ...for this long (a moment, so clipping through does not count)...
const ENTRY_HOLD_S := 0.25
## ...within the arena: this far round its markers, trigger and doors sideways, and this far under and over them.
const ENTRY_SIDE_PAD_M := 6.0
const ENTRY_BELOW_M := 3.0
const ENTRY_ABOVE_M := 30.0
## Two chutes never open in the same instant: building an enemy costs most of a frame, so each
## chute spawn starts this far apart from the others (3 physics ticks, #2165).
const CHUTE_GAP_S := 0.05
const ENEMY_PROJECTILE_GROUP := &"enemy_projectile"
const PARRYABLE_ATTACK_GROUP := &"parryable_attack"
const PICKUP_GROUP := &"pickup"
const PICKUP_CONTAINER_NAMES: Array[StringName] = [&"Pickups", &"PickupSpots"]

## Safety net (#2260). An enemy this long outside the playable area is brought back, whatever it is doing.
const OUTSIDE_LIMIT_S := 2.0
## The playable area is the box round the spawn markers, trigger and doors, grown by this much sideways...
const OUTSIDE_PAD_M := 6.0
## ...or by this much when the arena has no trigger and no doors: its spawn points alone say nothing about its size.
const OUTSIDE_PAD_OPEN_M := 60.0
## An enemy this near the player sideways is in the fight, whatever the box says.
const BESIDE_PLAYER_M := 12.0
## ...and by this much below and above (flyers and roof pouncers stay inside).
const OUTSIDE_PAD_DOWN_M := 12.0
const OUTSIDE_PAD_UP_M := 40.0
## Brought back this many times and out again: it dies and counts as killed.
const OUTSIDE_MAX_RETURNS := 2
## Last enemies: nothing hit or killed for this long means they cannot be reached; they are moved near the player.
const HOLD_LIMIT_S := 20.0
const NEAR_PLAYER_RADII_M: Array[float] = [10.0, 8.0, 12.0, 6.0]
const NEAR_PLAYER_ANGLES := 16
## An enemy the player can see can be shot: it is moved only after this many times the hold limit.
const HOLD_SEEN_FACTOR := 2.25
## The outside check runs this often.
const CONTAINMENT_STEP_S := 0.25
## Further than this sideways from any walkable floor = past a wall (walkers, flyers).
const OFF_FLOOR_WALKER_M := 4.0
const OFF_FLOOR_FLYER_M := 9.0
## Under the walkable floor by this much = beneath the arena, where no shot reaches.
const UNDER_FLOOR_M := 0.6

enum State { IDLE, ACTIVE, CLEARED }


## A chute spawn waiting out its stagger delay and the chute tell. Counts as alive meanwhile.
class PendingSpawn:
	var scene: PackedScene = null
	var chute: Node = null
	var marker: Marker3D = null
	var slot: int = 0
	var delay_s: float = 0.0
	var wave_index: int = 0
	var threat: int = 0
	var started: bool = false
	var cancelled: bool = false


## A non-chute spawn waiting for its frame (at most `Tune.data.arena_spawns_per_frame` per frame). Counts as alive meanwhile.
class QueuedSpawn:
	var scene: PackedScene = null
	var marker: Marker3D = null
	var slot: int = 0
	var wave_index: int = 0
	var threat: int = 0


class PickupSnapshot:
	var parent: Node = null
	var node_name: StringName = &""
	var local_transform: Transform3D = Transform3D.IDENTITY
	var scene_path: String = ""
	var script_props: Dictionary[StringName, Variant] = {}
	var template: Node = null
	var current_id: int = 0


## Emitted once when the player triggers the arena and the entry checkpoint snapshot is saved.
signal checkpoint_saved(checkpoint: Resource)
## Emitted when a running arena resets on `Events.player_respawned` before Wave 1 restarts.
signal arena_reset()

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
## Optional container holding arena pickups. When empty, auto-discovers child or sibling `Pickups` / `PickupSpots`.
@export var pickups_container_path: NodePath = NodePath("")
## Optional explicit pickup paths in addition to any discovered pickup container.
@export var pickup_paths: Array[NodePath] = []
## Group name recognised as the player on trigger entry (in addition to `Player` instances).
@export var trigger_group: StringName = &"player"

## Snapshot captured when the arena starts; exposed for the death/restart system.
var entry_checkpoint: ArenaCheckpointScript = null

var _state: State = State.IDLE
var _trigger: Area3D = null
var _doors: Array[ArenaDoorScript] = []
var _spawn_points: Array[Marker3D] = []
var _spawn_points_by_name: Dictionary[StringName, Marker3D] = {}
var _pickup_containers: Array[Node] = []
var _explicit_pickups: Array[Node3D] = []
var _entry_pickups: Array[PickupSnapshot] = []
var _current_wave_index: int = -1
var _current_wave_total: int = 0
var _current_wave_alive: int = 0
## Threat the current wave brought in (`EnemyBase.threat_of` over its spawns).
var _current_wave_threat: int = 0
## Maps spawned enemy `instance_id` -> `wave_index` so every kill is counted once and scoped to its wave.
var _tracked_enemies: Dictionary[int, int] = {}
## Spawned enemy `instance_id` -> threat weight, for every living enemy of any wave.
var _tracked_threat: Dictionary[int, int] = {}
var _entering_body: Node3D = null
var _tearing_down: bool = false
var _outside_s: Dictionary[int, float] = {}
var _returns: Dictionary[int, int] = {}
var _health_seen: Dictionary[int, float] = {}
var _no_progress_s: float = 0.0
var _containment_left: float = 0.0
## Seconds with no hit or kill before the last enemies are moved near the player (tests shorten it).
var last_enemy_hold_limit_s: float = HOLD_LIMIT_S
var _entry_frames: Array[Transform3D] = []
var _entry_zone: AABB = AABB()
var _entry_low: float = 0.0
var _entry_high: float = 0.0
var _entry_ready: bool = false
var _entry_held_s: float = 0.0
var _bounds_cache: AABB = AABB()
var _bounds_ready: bool = false
var _resetting: bool = false
var _wave_start_pending: bool = false
var _pending_spawns: Array[PendingSpawn] = []
var _spawn_queue: Array[QueuedSpawn] = []
var _prewarm_started: bool = false
var _prewarm_done: bool = false
## Prewarm and the per-frame spawn spread only matter with a renderer. Headless runs (tests that
## assume a wave is in at once) skip both unless a test sets this.
var prewarm_in_headless: bool = false
## Off: no prewarm at all (a test that does not look at it).
var prewarm_enabled: bool = true

var _last_player_health: float = 0.0
var _last_player_max_health: float = 0.0
var _last_weapon_mode: StringName = &""
var _last_ammo_in_mag: Dictionary[StringName, int] = {}
var _last_ammo_reserve: Dictionary[StringName, int] = {}


func _ready() -> void:
	add_to_group(&"arena_checkpoint_source")
	_last_player_health = Tune.data.player_max_health
	_last_player_max_health = Tune.data.player_max_health
	refresh_references()
	_connect_bus()
	_prewarm_enemies.call_deferred()


func _exit_tree() -> void:
	_tearing_down = true
	_disconnect_bus()
	_clear_pickup_snapshots()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_clear_pickup_snapshots()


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
	_bounds_ready = false
	_entry_ready = false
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

	_refresh_pickup_references()
	if _state == State.IDLE:
		set_physics_process(true)


## Whether a player with their feet at `pos` is inside the arena: past every entrance door (one that starts
## open) and within the arena's own footprint. False for an arena with no trigger or no entrance door.
func is_inside_for_entry(pos: Vector3) -> bool:
	if not _entry_ready:
		_build_entry_zone()
	if _entry_frames.is_empty() or pos.y < _entry_low or pos.y > _entry_high:
		return false
	for frame: Transform3D in _entry_frames:
		if (frame.affine_inverse() * pos).z < ENTRY_DEPTH_M:
			return false
	var local: Vector3 = _entry_frames[0].affine_inverse() * pos
	return local.x >= _entry_zone.position.x and local.x <= _entry_zone.end.x and local.z <= _entry_zone.end.z


## Starts the arena encounter (idempotent: ignored if already active or cleared).
func start_arena(entering_body: Node3D = null) -> void:
	if _state != State.IDLE:
		return
	_state = State.ACTIVE
	_entering_body = entering_body
	entry_checkpoint = _capture_checkpoint(entering_body)
	_snapshot_entry_pickups()
	checkpoint_saved.emit(entry_checkpoint)

	for door: ArenaDoorScript in _doors:
		door.lock()

	Events.arena_started.emit(resolved_arena_id())

	if waves.is_empty():
		_clear_arena()
		return
	await _wait_for_prewarm()
	if _state != State.ACTIVE or _tearing_down or _current_wave_index >= 0:
		return
	_start_wave(0)


## Resets an active arena to its arena-entry state and restarts Wave 1.
## Ignored if the arena has not started yet or is already cleared.
func reset_arena() -> void:
	if _state != State.ACTIVE or _tearing_down or _resetting:
		return
	_resetting = true
	_wave_start_pending = false
	_cancel_pending_spawns()
	_clear_active_enemies()
	_clear_enemy_projectiles()
	_current_wave_index = -1
	_current_wave_total = 0
	_current_wave_alive = 0
	_current_wave_threat = 0
	_restore_entry_doors()
	_restore_entry_pickups()
	Breakable.restore_arena(get_tree(), resolved_arena_id())
	_resetting = false

	arena_reset.emit()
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


## Loading a save (#1952): an arena the save had already cleared starts cleared, its doors open at once and
## nothing spawning. Emits `Events.arena_cleared` like a fight that ends, so what keys off a cleared arena
## (exits, shutters, grapple seals, shortcuts) matches; awards pay once per save, so nothing pays twice.
## Does nothing once the arena has started.
func restore_cleared() -> void:
	if _state != State.IDLE:
		return
	_state = State.CLEARED
	for door: ArenaDoorScript in _doors:
		door.unlock(true)
	Events.arena_cleared.emit(resolved_arena_id())


## 1-based index of the current wave, or `0` before the arena starts.
func get_current_wave() -> int:
	return _current_wave_index + 1


func get_wave_count() -> int:
	return waves.size()


func get_alive_enemy_count() -> int:
	return _tracked_enemies.size() + _pending_spawns.size() + _spawn_queue.size()


## Chute spawns still waiting out their stagger delay or tell (not yet in the scene).
func get_pending_spawn_count() -> int:
	return _pending_spawns.size()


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
	if not Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.connect(_on_player_respawned)


func _disconnect_bus() -> void:
	if Events.enemy_killed.is_connected(_on_events_enemy_killed):
		Events.enemy_killed.disconnect(_on_events_enemy_killed)
	if Events.player_health_changed.is_connected(_on_player_health_changed):
		Events.player_health_changed.disconnect(_on_player_health_changed)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)
	if Events.ammo_changed.is_connected(_on_ammo_changed):
		Events.ammo_changed.disconnect(_on_ammo_changed)
	if Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.disconnect(_on_player_respawned)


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
	_current_wave_threat = 0

	var wave: ArenaWaveScript = waves[wave_index]
	var stagger_s: float = maxf(Tune.data.arena_spawn_stagger_s, 0.0)
	var chute_counts: Dictionary[int, int] = {}

	if wave != null:
		for entry: ArenaWaveSpawnScript in wave.spawns:
			if entry == null or not entry.is_valid():
				continue
			var markers: Array[Marker3D] = _order_markers_by_view(_resolve_markers_for_entry(entry))
			var threat: int = EnemyBase.threat_of(entry.enemy_scene.resource_path)
			_current_wave_threat += threat * entry.count
			for i: int in range(entry.count):
				var marker: Marker3D = markers[i % markers.size()] if not markers.is_empty() else null
				var slot: int = 0
				if not markers.is_empty():
					@warning_ignore("integer_division")
					slot = i / markers.size()
				var chute: Node = _chute_for_marker(marker)
				if chute != null:
					var chute_id: int = chute.get_instance_id()
					var n: int = chute_counts.get(chute_id, 0)
					chute_counts[chute_id] = n + 1
					var pending := PendingSpawn.new()
					pending.scene = entry.enemy_scene
					pending.chute = chute
					pending.marker = marker
					pending.slot = slot
					pending.delay_s = _free_delay(float(n) * stagger_s + maxf(entry.start_delay_s, 0.0))
					pending.wave_index = wave_index
					pending.threat = threat
					_pending_spawns.append(pending)
					_current_wave_total += 1
					_current_wave_alive += 1
					continue
				var queued := QueuedSpawn.new()
				queued.scene = entry.enemy_scene
				queued.marker = marker
				queued.slot = slot
				queued.wave_index = wave_index
				queued.threat = threat
				_spawn_queue.append(queued)
				_current_wave_total += 1
				_current_wave_alive += 1

	# The first batch lands now (the wave counts as started at its first spawn); the rest follow per frame.
	_drain_spawn_queue()
	set_physics_process(true)
	Events.wave_started.emit(resolved_arena_id(), wave_index + 1)
	_evaluate_wave_progress()


## `delay_s`, moved later until no waiting chute spawn is within `CHUTE_GAP_S` of it.
func _free_delay(delay_s: float) -> float:
	for pending: PendingSpawn in _pending_spawns:
		if absf(pending.delay_s - delay_s) < CHUTE_GAP_S - THRESHOLD_EPSILON:
			return _free_delay(pending.delay_s + CHUTE_GAP_S)
	return delay_s


## Instantiates up to `Tune.data.arena_spawns_per_frame` queued enemies, in queue order.
func _drain_spawn_queue() -> void:
	var budget: int = maxi(1, Tune.data.arena_spawns_per_frame)
	if DisplayServer.get_name() == "headless" and not prewarm_in_headless:
		budget = _spawn_queue.size()
	var enemy_parent: Node = _resolve_enemy_parent()
	while budget > 0 and not _spawn_queue.is_empty():
		budget -= 1
		var queued: QueuedSpawn = _spawn_queue.pop_front()
		var spawned: Node = queued.scene.instantiate()
		if spawned == null:
			_current_wave_total = maxi(0, _current_wave_total - 1)
			_current_wave_alive = maxi(0, _current_wave_alive - 1)
			_current_wave_threat = maxi(0, _current_wave_threat - queued.threat)
			continue
		enemy_parent.add_child(spawned)
		if spawned is Node3D:
			var spawn_xf: Transform3D = global_transform
			if queued.marker != null and is_instance_valid(queued.marker):
				spawn_xf = _slot_transform(queued.marker, queued.slot)
			(spawned as Node3D).global_transform = spawn_xf
		_arm_spawned_enemy(spawned, queued.wave_index)


## Loads each distinct enemy scene of this arena once, out of sight, so the first real spawn is cheap
## and its shaders are compiled. Runs once per arena, never again after a restart.
func _prewarm_enemies() -> void:
	if _prewarm_started:
		return
	_prewarm_started = true
	if not prewarm_enabled:
		_prewarm_done = true
		return
	if not is_inside_tree() or (DisplayServer.get_name() == "headless" and not prewarm_in_headless):
		_prewarm_done = true
		return
	var scenes: Array[PackedScene] = []
	for wave: ArenaWaveScript in waves:
		if wave == null:
			continue
		for entry: ArenaWaveSpawnScript in wave.spawns:
			if entry != null and entry.is_valid() and not scenes.has(entry.enemy_scene):
				scenes.append(entry.enemy_scene)
	var holder := Node3D.new()
	holder.name = "PrewarmHolder"
	holder.position = Vector3(0.0, PREWARM_DEPTH, 0.0)
	add_child(holder)
	for scene: PackedScene in scenes:
		var inst: Node = scene.instantiate()
		if inst == null:
			continue
		inst.set_meta(&"prewarm", true)
		# Disabled: no AI, no attack tokens, no audio, no kills. It only draws.
		inst.process_mode = Node.PROCESS_MODE_DISABLED
		holder.add_child(inst)
		if inst.is_in_group(&"enemy"):
			inst.remove_from_group(&"enemy")
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(holder):
		holder.queue_free()
	_prewarm_done = true


## Holds the first wave until the prewarm is done, for at most `PREWARM_MAX_WAIT_S`.
func _wait_for_prewarm() -> void:
	var waited: float = 0.0
	while not _prewarm_done and waited < PREWARM_MAX_WAIT_S and is_inside_tree():
		await get_tree().process_frame
		waited += get_process_delta_time()


func _slot_transform(marker: Marker3D, slot: int) -> Transform3D:
	var xf: Transform3D = SpawnChuteScript.upright(marker.global_transform)
	if slot > 0:
		var side: float = 1.0 if (slot % 2) == 1 else -1.0
		@warning_ignore("integer_division")
		var step: int = (slot + 1) / 2
		xf.origin += marker.global_basis.x * (side * float(step) * 1.1)
	return xf


func _arm_spawned_enemy(spawned: Node, wave_index: int) -> void:
	if _entering_body != null and is_instance_valid(_entering_body) and spawned.has_method(&"set_target"):
		spawned.call(&"set_target", _entering_body)
	if spawned is EnemyBase:
		(spawned as EnemyBase).recovery_spots = _ground_gates()
	_track_enemy(spawned, wave_index)


## Where a stuck enemy may come back: this arena's spawn markers, at the spot the chutes put enemies down.
func _ground_gates() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for node: Node in find_children("*", "Marker3D", true, false):
		if node is SpawnChuteScript:
			spots.append((node as SpawnChuteScript).get_spawn_transform().origin)
	return spots


## The living enemies of this fight that are in the scene.
func get_alive_enemies() -> Array[Node3D]:
	var alive: Array[Node3D] = []
	for id: int in _tracked_enemies:
		var node: Node3D = instance_from_id(id) as Node3D
		if node != null and node.is_inside_tree():
			alive.append(node)
	return alive


## The SpawnChute that is `marker` or its parent, if any.
func _chute_for_marker(marker: Marker3D) -> Node:
	if marker == null:
		return null
	if marker is SpawnChuteScript:
		return marker
	var parent_node: Node = marker.get_parent()
	if parent_node is SpawnChuteScript:
		return parent_node
	return null


## Out-of-view markers first (original order); markers inside the camera frustum after them,
## farthest from the camera first. Without a camera the order is unchanged.
func _order_markers_by_view(markers: Array[Marker3D]) -> Array[Marker3D]:
	if markers.size() < 2 or not is_inside_tree():
		return markers
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return markers
	var hidden: Array[Marker3D] = []
	var seen: Array[Marker3D] = []
	for marker: Marker3D in markers:
		if cam.is_position_in_frustum(marker.global_position):
			seen.append(marker)
		else:
			hidden.append(marker)
	var cam_pos: Vector3 = cam.global_position
	seen.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
		return a.global_position.distance_squared_to(cam_pos) > b.global_position.distance_squared_to(cam_pos))
	var ordered: Array[Marker3D] = []
	ordered.append_array(hidden)
	ordered.append_array(seen)
	return ordered


## One frame per entrance door (z points into the arena) and the footprint measured in the first one, so a
## turned arena keeps its own shape.
func _build_entry_zone() -> void:
	_entry_ready = true
	_entry_frames.clear()
	if _trigger == null:
		return
	var points: Array[Vector3] = _playable_points()
	for door: Variant in _doors:
		if not is_instance_valid(door) or (door as ArenaDoorScript).start_locked:
			continue
		var inward: Vector3 = (door as ArenaDoorScript).global_basis.z
		inward.y = 0.0
		inward = inward.normalized()
		if (_trigger.global_position - (door as ArenaDoorScript).global_position).dot(inward) < 0.0:
			inward = -inward
		_entry_frames.append(Transform3D(Basis(Vector3.UP.cross(inward), Vector3.UP, inward), (door as ArenaDoorScript).global_position))
	if _entry_frames.is_empty():
		return
	var to_local: Transform3D = _entry_frames[0].affine_inverse()
	var zone := AABB(to_local * points[0], Vector3.ZERO)
	_entry_low = points[0].y
	_entry_high = points[0].y
	for p: Vector3 in points:
		zone = zone.expand(to_local * p)
		_entry_low = minf(_entry_low, p.y)
		_entry_high = maxf(_entry_high, p.y)
	_entry_zone = zone.grow(ENTRY_SIDE_PAD_M)
	_entry_low -= ENTRY_BELOW_M
	_entry_high += ENTRY_ABOVE_M


func _watch_entry(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(trigger_group) as Node3D
	if player == null or not is_inside_for_entry(player.global_position):
		_entry_held_s = 0.0
		return
	_entry_held_s += delta
	if _entry_held_s >= ENTRY_HOLD_S:
		_entry_held_s = 0.0
		start_arena.call_deferred(player)


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		_watch_entry(delta)
		return
	if _state == State.ACTIVE and not _resetting:
		_tick_containment(delta)
	if not _spawn_queue.is_empty() and _state == State.ACTIVE and not _resetting:
		_drain_spawn_queue()
		if _spawn_queue.is_empty():
			_evaluate_wave_progress()
	for pending: PendingSpawn in _pending_spawns.duplicate():
		if pending.started or pending.cancelled:
			continue
		pending.delay_s -= delta
		if pending.delay_s <= 0.0:
			pending.started = true
			_run_chute_spawn(pending)
	if _pending_spawns.is_empty() and _spawn_queue.is_empty() and _state != State.ACTIVE:
		set_physics_process(false)


## Plays the chute tell (`SpawnChute.spawn`), then adds and tracks the enemy.
func _run_chute_spawn(pending: PendingSpawn) -> void:
	var chute: SpawnChuteScript = pending.chute as SpawnChuteScript
	var node: Node3D = await chute.spawn(pending.scene, _resolve_enemy_parent())
	if pending.cancelled or _tearing_down or chute.is_leaving_tree or not _pending_spawns.has(pending):
		if node != null and is_instance_valid(node):
			node.queue_free()
		return
	_pending_spawns.erase(pending)
	if node == null:
		# The chute could not spawn: stop counting it as alive.
		if pending.wave_index == _current_wave_index:
			_current_wave_total = maxi(0, _current_wave_total - 1)
			_current_wave_alive = maxi(0, _current_wave_alive - 1)
			_current_wave_threat = maxi(0, _current_wave_threat - pending.threat)
		_evaluate_wave_progress()
		return
	if pending.slot > 0:
		node.global_position += _slot_transform(pending.marker, pending.slot).origin - pending.marker.global_position
	_arm_spawned_enemy(node, pending.wave_index)
	_evaluate_wave_progress()


func _cancel_pending_spawns() -> void:
	var cancelled: Array[PendingSpawn] = _pending_spawns.duplicate()
	_pending_spawns.clear()
	_spawn_queue.clear()
	var chutes: Dictionary[int, Node] = {}
	for pending: PendingSpawn in cancelled:
		pending.cancelled = true
		if pending.chute != null and is_instance_valid(pending.chute):
			chutes[pending.chute.get_instance_id()] = pending.chute
	for chute: Node in chutes.values():
		(chute as SpawnChuteScript).cancel_pending()
	set_physics_process(_state == State.ACTIVE)


func _track_enemy(enemy: Node, wave_index: int) -> void:
	var enemy_id: int = enemy.get_instance_id()
	_tracked_enemies[enemy_id] = wave_index
	_tracked_threat[enemy_id] = EnemyBase.threat_of(enemy.scene_file_path)

	# Real enemies carry a `Damageable` child whose `died` signal marks them dead. Stand-in
	# enemies (`ArenaStandinEnemy`) have no Damageable, so the `tree_exiting` hook below is still
	# needed as their fallback; it is not redundant.
	var damageable_node: Node = _find_damageable(enemy)
	if damageable_node != null:
		_connect_died_signal(damageable_node, enemy_id)

	enemy.tree_exiting.connect(func() -> void:
		if not _tearing_down and not _resetting:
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
	if _state != State.ACTIVE or _resetting:
		return
	if not _tracked_enemies.has(enemy_id):
		return
	var wave_index: int = _tracked_enemies[enemy_id]
	_tracked_enemies.erase(enemy_id)
	_tracked_threat.erase(enemy_id)
	if wave_index == _current_wave_index:
		_current_wave_alive = maxi(0, _current_wave_alive - 1)
	_evaluate_wave_progress()


func _start_next_wave_deferred(wave_index: int) -> void:
	_wave_start_pending = false
	if _state != State.ACTIVE or _tearing_down or _resetting:
		return
	if wave_index != _current_wave_index + 1 or wave_index >= waves.size():
		return
	_start_wave(wave_index)


func _evaluate_wave_progress() -> void:
	if _state != State.ACTIVE:
		return
	var has_next_wave: bool = _current_wave_index + 1 < waves.size()
	if has_next_wave:
		var current_wave: ArenaWaveScript = waves[_current_wave_index]
		var ratio: float = current_wave.resolved_advance_ratio() if current_wave != null \
				else clampf(Tune.data.arena_wave_advance_ratio, 0.0, 1.0)
		var at_threshold: bool = _current_wave_threat == 0 \
				or float(_live_threat()) <= float(_current_wave_threat) * ratio + THRESHOLD_EPSILON
		if at_threshold:
			# Kills arrive inside physics callbacks; add enemies outside the flush.
			if not _wave_start_pending:
				_wave_start_pending = true
				_start_next_wave_deferred.call_deferred(_current_wave_index + 1)
			return
	elif _pending_spawns.is_empty() and _spawn_queue.is_empty():
		if _tracked_enemies.is_empty():
			_clear_arena()
		elif _tracked_enemies.size() <= Tune.data.arena_hunt_remaining:
			_start_hunt()


## Threat of every living enemy of this fight, whichever wave brought it, spawned or still coming.
func _live_threat() -> int:
	var threat: int = 0
	for value: int in _tracked_threat.values():
		threat += value
	for pending: PendingSpawn in _pending_spawns:
		threat += pending.threat
	for queued: QueuedSpawn in _spawn_queue:
		threat += queued.threat
	return threat


## The last enemies of the last wave come to the player (`EnemyBase.hunting`).
func _start_hunt() -> void:
	for enemy: Node3D in get_alive_enemies():
		if enemy is EnemyBase:
			(enemy as EnemyBase).hunting = true


## The playable area: the box round every spawn marker, the trigger, the doors and the checkpoint.
func _playable_bounds() -> AABB:
	if _bounds_ready:
		return _bounds_cache
	var points: Array[Vector3] = _playable_points()
	if points.is_empty():
		_bounds_cache = AABB(global_position - Vector3(60, 20, 60), Vector3(120, 80, 120))
	else:
		var box_all := AABB(points[0], Vector3.ZERO)
		for p: Vector3 in points:
			box_all = box_all.expand(p)
		var pad: float = OUTSIDE_PAD_OPEN_M if _trigger == null and _doors.is_empty() else OUTSIDE_PAD_M
		_bounds_cache = AABB(box_all.position - Vector3(pad, OUTSIDE_PAD_DOWN_M, pad),
				box_all.size + Vector3(pad * 2.0, OUTSIDE_PAD_DOWN_M + OUTSIDE_PAD_UP_M, pad * 2.0))
	_bounds_ready = true
	return _bounds_cache


## Every spawn marker, the trigger's corners and the doors.
func _playable_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker: Marker3D in _spawn_points:
		points.append(marker.global_position)
	for node: Node in find_children("*", "Marker3D", true, false):
		if node is SpawnChuteScript:
			points.append((node as SpawnChuteScript).get_spawn_transform().origin)
	if _trigger != null:
		for shape: Node in _trigger.find_children("*", "CollisionShape3D", true, false):
			var box := (shape as CollisionShape3D).shape as BoxShape3D
			if box != null:
				var xf: Transform3D = (shape as Node3D).global_transform
				for c: Vector3 in [Vector3(1, 1, 1), Vector3(-1, -1, -1), Vector3(1, -1, 1), Vector3(-1, 1, -1)]:
					points.append(xf * (box.size * 0.5 * c))
	for door: Variant in _doors:
		if is_instance_valid(door):
			points.append((door as ArenaDoorScript).global_position)
	return points


## Outside the box, past a wall (too far from any walkable floor) or under the floor.
func is_outside_playable_area(pos: Vector3, flyer: bool = false) -> bool:
	var box: AABB = _playable_bounds()
	if not box.has_point(pos):
		var in_height: bool = pos.y >= box.position.y and pos.y <= box.end.y
		if not in_height or not _is_beside_player(pos):
			return true
	var map: RID = get_world_3d().navigation_map
	if not EnemyBase.nav_map_has_regions(map):
		return false
	var from: Vector3 = pos
	if flyer:
		# High up, the nearest floor can be a roof or a wall top: measure from the arena's own ground instead.
		from.y = _playable_bounds().position.y + OUTSIDE_PAD_DOWN_M
	var floor_at: Vector3 = NavigationServer3D.map_get_closest_point(map, from)
	var aside: float = _flat_gap(pos, floor_at)
	if aside < 1.0 and floor_at.y - pos.y > UNDER_FLOOR_M:
		# In an alley beside a roof the nearest floor can be the roof above: lost only with no walkable floor below either.
		var low: Vector3 = NavigationServer3D.map_get_closest_point(map, Vector3(pos.x, box.position.y, pos.z))
		return low.y - pos.y > UNDER_FLOOR_M or _flat_gap(pos, low) > OFF_FLOOR_WALKER_M
	return aside > (OFF_FLOOR_FLYER_M if flyer else OFF_FLOOR_WALKER_M)


func _is_beside_player(pos: Vector3) -> bool:
	return _entering_body != null and is_instance_valid(_entering_body) \
			and _flat_gap(pos, _entering_body.global_position) <= BESIDE_PLAYER_M


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Four times a second while the fight is on: (1) an enemy outside the playable area for `OUTSIDE_LIMIT_S`, doing whatever it
## is doing, is brought back through a hatch with a clear way to the player; out again after `OUTSIDE_MAX_RETURNS`
## returns it dies and counts as killed. (2) The last enemies never hold the door (`_check_last_enemies`).
func _tick_containment(frame_s: float) -> void:
	_containment_left += frame_s
	if _containment_left < CONTAINMENT_STEP_S:
		return
	var delta: float = _containment_left
	_containment_left = 0.0
	var made_progress: bool = false
	for id: int in _tracked_enemies.keys():
		var enemy: Node3D = instance_from_id(id) as Node3D
		if enemy == null or not enemy.is_inside_tree():
			continue
		if enemy is EnemyBase:
			if (enemy as EnemyBase).is_dead:
				continue
			var health: float = (enemy as EnemyBase).get_damageable().health
			if _health_seen.has(id) and health < _health_seen[id] - 0.01:
				made_progress = true
			_health_seen[id] = health
			if (enemy as EnemyBase).is_recovering():
				_outside_s.erase(id)
				continue
		var flyer: bool = enemy is EnemyBase and not (enemy as EnemyBase).apply_gravity
		if not is_outside_playable_area(enemy.global_position, flyer):
			_outside_s.erase(id)
			continue
		var out_s: float = _outside_s.get(id, 0.0) + delta
		_outside_s[id] = out_s
		if out_s >= OUTSIDE_LIMIT_S:
			_outside_s.erase(id)
			_contain(enemy, id)
	if made_progress:
		_no_progress_s = 0.0
	_check_last_enemies(delta)


## One return through a hatch, or (second failure) the end.
func _contain(enemy: Node3D, id: int) -> void:
	var done: int = _returns.get(id, 0)
	print("[arena] containment %s: %s left the playable area at %s (return %d)" % [resolved_arena_id(), enemy.name, enemy.global_position, done + 1])
	if done < OUTSIDE_MAX_RETURNS and enemy is EnemyBase:
		var base := enemy as EnemyBase
		if base.recovery_spots.is_empty():
			base.recovery_spots = _ground_gates()
		if base.force_recover():
			_returns[id] = done + 1
			return
	_kill_contained(enemy, id)


func _kill_contained(enemy: Node3D, id: int) -> void:
	if enemy is EnemyBase:
		(enemy as EnemyBase).apply_damage(1.0e9, null)
		if (enemy as EnemyBase).is_dead:
			_mark_enemy_dead(id)
			return
	_mark_enemy_dead(id)
	enemy.queue_free()


## A wave's last enemies (any wave: the next one waits for them): when none has been hit or killed for `HOLD_LIMIT_S`
## and the player cannot see them, or for longer even if seen, they cannot be reached. They are moved, one by one with the normal recovery warning, to a spot near the player with a clear view.
func _check_last_enemies(delta: float) -> void:
	if not _pending_spawns.is_empty() or not _spawn_queue.is_empty() \
			or _tracked_enemies.is_empty() or _tracked_enemies.size() > Tune.data.arena_hunt_remaining + 1:
		_no_progress_s = 0.0
		return
	_no_progress_s += delta
	if _no_progress_s < last_enemy_hold_limit_s:
		return
	var player: Node3D = _entering_body if _entering_body != null and is_instance_valid(_entering_body) else null
	if player == null:
		player = get_tree().get_first_node_in_group(trigger_group) as Node3D
	if player == null:
		return
	var any_seen: bool = false
	for enemy: Node3D in get_alive_enemies():
		if enemy is EnemyBase and not (enemy as EnemyBase).is_recovering():
			if _no_progress_s < last_enemy_hold_limit_s * HOLD_SEEN_FACTOR and _is_in_sight(player, enemy as EnemyBase):
				any_seen = true
				continue
			var spot: Vector3 = _spot_near_player(player.global_position, enemy)
			(enemy as EnemyBase).force_recover(spot)
	if not any_seen:
		_no_progress_s = 0.0


func _is_in_sight(player: Node3D, enemy: EnemyBase) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.5, enemy.get_hit_center(), 1)
	var skip: Array[RID] = []
	for body: Node3D in [player, enemy]:
		if body is CollisionObject3D:
			skip.append((body as CollisionObject3D).get_rid())
	ray.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## A walkable spot 6-12 m from the player that the player can see; INF when there is none (the enemy then takes a hatch).
func _spot_near_player(player_at: Vector3, enemy: Node3D) -> Vector3:
	var map: RID = get_world_3d().navigation_map
	if not NavigationServer3D.map_is_active(map) or NavigationServer3D.map_get_regions(map).is_empty():
		return Vector3.INF
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eye: Vector3 = player_at + Vector3.UP * 1.5
	var start: float = float(enemy.get_instance_id() % NEAR_PLAYER_ANGLES)
	for radius: float in NEAR_PLAYER_RADII_M:
		for i: int in NEAR_PLAYER_ANGLES:
			var angle: float = (start + float(i)) / float(NEAR_PLAYER_ANGLES) * TAU
			var want: Vector3 = player_at + Vector3(cos(angle), 0.0, sin(angle)) * radius
			var spot: Vector3 = NavigationServer3D.map_get_closest_point(map, want)
			if Vector2(spot.x - want.x, spot.z - want.z).length() > 1.0 or absf(spot.y - player_at.y) > 2.5:
				continue
			if is_outside_playable_area(spot):
				continue
			var ray := PhysicsRayQueryParameters3D.create(eye, spot + Vector3.UP * 1.2, 1)
			if space.intersect_ray(ray).is_empty():
				return spot
	return Vector3.INF


func _clear_arena() -> void:
	if _state != State.ACTIVE:
		return
	_state = State.CLEARED
	_clear_pickup_snapshots()
	for door: ArenaDoorScript in _doors:
		door.unlock()
	Events.arena_cleared.emit(resolved_arena_id())


func _clear_active_enemies() -> void:
	var to_remove: Array[Node] = []
	var seen: Dictionary[int, bool] = {}

	for enemy_id: int in _tracked_enemies.keys():
		var obj: Object = instance_from_id(enemy_id)
		if obj is Node:
			var node: Node = obj as Node
			if is_instance_valid(node) and not seen.has(enemy_id):
				seen[enemy_id] = true
				to_remove.append(node)
	_tracked_enemies.clear()
	_outside_s.clear()
	_returns.clear()
	_health_seen.clear()
	_no_progress_s = 0.0
	_containment_left = 0.0
	_tracked_threat.clear()

	var enemy_parent: Node = _resolve_enemy_parent()
	if enemy_parent != self and is_instance_valid(enemy_parent):
		for child: Node in enemy_parent.get_children():
			var cid: int = child.get_instance_id()
			if not seen.has(cid):
				seen[cid] = true
				to_remove.append(child)

	for node: Node in to_remove:
		if not is_instance_valid(node):
			continue
		var parent_node: Node = node.get_parent()
		if parent_node != null:
			parent_node.remove_child(node)
		if not node.is_queued_for_deletion():
			node.queue_free()


func _clear_enemy_projectiles() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var to_remove: Array[Node] = []
	var seen: Dictionary[int, bool] = {}

	for node: Node in tree.get_nodes_in_group(ENEMY_PROJECTILE_GROUP):
		if is_instance_valid(node):
			var nid: int = node.get_instance_id()
			if not seen.has(nid):
				seen[nid] = true
				to_remove.append(node)

	for attack: Node in tree.get_nodes_in_group(PARRYABLE_ATTACK_GROUP):
		if not is_instance_valid(attack):
			continue
		if int(attack.get(&"kind")) != ParryableAttackScript.Kind.PROJECTILE:
			continue
		var host: Node = attack.get_parent()
		if host != null and is_instance_valid(host) and host != tree.root and host != self \
				and not host.is_ancestor_of(self):
			var hid: int = host.get_instance_id()
			if not seen.has(hid):
				seen[hid] = true
				to_remove.append(host)

	for proj: Node in to_remove:
		if not is_instance_valid(proj):
			continue
		var parent_node: Node = proj.get_parent()
		if parent_node != null:
			parent_node.remove_child(proj)
		if not proj.is_queued_for_deletion():
			proj.queue_free()


func _restore_entry_doors() -> void:
	for door: ArenaDoorScript in _doors:
		if is_instance_valid(door):
			door.lock(true)


func _refresh_pickup_references() -> void:
	_pickup_containers.clear()
	_explicit_pickups.clear()

	if not pickups_container_path.is_empty():
		var container: Node = get_node_or_null(pickups_container_path)
		if container != null and not _pickup_containers.has(container):
			_pickup_containers.append(container)
	else:
		for container_name: StringName in PICKUP_CONTAINER_NAMES:
			var child_container: Node = get_node_or_null(NodePath(String(container_name)))
			if child_container != null and not _pickup_containers.has(child_container):
				_pickup_containers.append(child_container)
		if _pickup_containers.is_empty():
			var parent_node: Node = get_parent()
			var tree: SceneTree = get_tree()
			var scene_root: Node = tree.root if tree != null else null
			if parent_node != null and parent_node != scene_root:
				for container_name: StringName in PICKUP_CONTAINER_NAMES:
					var sibling: Node = parent_node.get_node_or_null(NodePath(String(container_name)))
					if sibling != null and not _pickup_containers.has(sibling):
						_pickup_containers.append(sibling)

	for pickup_path: NodePath in pickup_paths:
		var node: Node = get_node_or_null(pickup_path)
		if _is_pickup_node(node) and node is Node3D and not _explicit_pickups.has(node):
			_explicit_pickups.append(node as Node3D)


func _is_pickup_node(node: Node) -> bool:
	if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	return node is PickupScript or node.is_in_group(PICKUP_GROUP)


func _gather_current_pickups() -> Array[Node3D]:
	var found: Array[Node3D] = []
	var seen: Dictionary[int, bool] = {}

	for pickup: Node3D in _explicit_pickups:
		if _is_pickup_node(pickup):
			var pid: int = pickup.get_instance_id()
			if not seen.has(pid):
				seen[pid] = true
				found.append(pickup)

	for container: Node in _pickup_containers:
		if is_instance_valid(container):
			_collect_pickups_under(container, found, seen)

	for child: Node in get_children():
		if _is_pickup_node(child) and child is Node3D:
			var cid: int = child.get_instance_id()
			if not seen.has(cid):
				seen[cid] = true
				found.append(child as Node3D)

	return found


func _collect_pickups_under(root: Node, out: Array[Node3D], seen: Dictionary[int, bool]) -> void:
	for child: Node in root.get_children():
		if _is_pickup_node(child) and child is Node3D:
			var cid: int = child.get_instance_id()
			if not seen.has(cid):
				seen[cid] = true
				out.append(child as Node3D)
			continue
		_collect_pickups_under(child, out, seen)


func _snapshot_entry_pickups() -> void:
	_clear_pickup_snapshots()
	_refresh_pickup_references()
	for pickup: Node3D in _gather_current_pickups():
		var snap := PickupSnapshot.new()
		snap.parent = pickup.get_parent()
		snap.node_name = pickup.name
		snap.local_transform = pickup.transform
		snap.scene_path = pickup.scene_file_path
		snap.current_id = pickup.get_instance_id()
		if not snap.scene_path.is_empty():
			snap.script_props = _capture_pickup_script_props(pickup)
		else:
			snap.template = pickup.duplicate()
		_entry_pickups.append(snap)


func _restore_entry_pickups() -> void:
	var surviving_ids: Dictionary[int, bool] = {}
	for snap: PickupSnapshot in _entry_pickups:
		var live_node: Node = _resolve_snapshot_node(snap)
		if live_node != null and not live_node.is_queued_for_deletion() \
				and live_node.get_parent() == snap.parent:
			surviving_ids[live_node.get_instance_id()] = true

	for pickup: Node3D in _gather_current_pickups():
		if not is_instance_valid(pickup):
			continue
		if surviving_ids.has(pickup.get_instance_id()):
			continue
		var p: Node = pickup.get_parent()
		if p != null:
			p.remove_child(pickup)
		if not pickup.is_queued_for_deletion():
			pickup.queue_free()

	var tree: SceneTree = get_tree()
	for snap: PickupSnapshot in _entry_pickups:
		if snap.parent == null or not is_instance_valid(snap.parent):
			continue
		var live_node: Node = _resolve_snapshot_node(snap)
		var alive: bool = live_node != null \
				and not live_node.is_queued_for_deletion() \
				and live_node.get_parent() == snap.parent
		if alive:
			if live_node is Node3D:
				(live_node as Node3D).transform = snap.local_transform
			continue

		if live_node != null and live_node.get_parent() == snap.parent:
			snap.parent.remove_child(live_node)

		var restored: Node = _instantiate_pickup_from_snapshot(snap)
		if restored == null:
			continue
		restored.name = snap.node_name
		if restored is Node3D:
			(restored as Node3D).transform = snap.local_transform
		# Delay Area3D monitoring by one physics tick so a player teleported away on the
		# same respawn tick cannot accidentally re-collect a pickup restored at their death spot.
		var rearm_area: Area3D = null
		if restored is Area3D and (restored as Area3D).monitoring and tree != null:
			rearm_area = restored as Area3D
			rearm_area.monitoring = false
		snap.parent.add_child(restored)
		snap.current_id = restored.get_instance_id()
		if rearm_area != null:
			var restored_id: int = snap.current_id
			tree.physics_frame.connect(func() -> void:
				var obj: Object = instance_from_id(restored_id)
				if obj is Area3D:
					var area: Area3D = obj as Area3D
					if is_instance_valid(area) and area.is_inside_tree() and not area.is_queued_for_deletion():
						area.monitoring = true
			, CONNECT_ONE_SHOT)


func _resolve_snapshot_node(snap: PickupSnapshot) -> Node:
	if snap.current_id == 0:
		return null
	var obj: Object = instance_from_id(snap.current_id)
	if obj is Node and is_instance_valid(obj):
		return obj as Node
	return null


func _instantiate_pickup_from_snapshot(snap: PickupSnapshot) -> Node:
	if not snap.scene_path.is_empty():
		var packed: Resource = load(snap.scene_path)
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			if inst != null:
				for prop_name: StringName in snap.script_props:
					inst.set(prop_name, snap.script_props[prop_name])
				return inst
	if is_instance_valid(snap.template):
		return snap.template.duplicate()
	return null


func _capture_pickup_script_props(node: Node) -> Dictionary[StringName, Variant]:
	var props: Dictionary[StringName, Variant] = {}
	for info: Dictionary in node.get_property_list():
		var usage: int = int(info.get("usage", 0))
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0 \
				and (usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP | PROPERTY_USAGE_CATEGORY)) == 0:
			var prop_name: StringName = StringName(info["name"])
			props[prop_name] = node.get(prop_name)
	return props


func _clear_pickup_snapshots() -> void:
	for snap: PickupSnapshot in _entry_pickups:
		if is_instance_valid(snap.template):
			snap.template.free()
		snap.template = null
	_entry_pickups.clear()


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
		# body_entered fires inside the physics flush, where add_child on the
		# enemy parent fails with "Parent node is busy". Start next idle frame.
		start_arena.call_deferred(body)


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


func _on_player_respawned() -> void:
	if _state != State.ACTIVE:
		return
	reset_arena()
