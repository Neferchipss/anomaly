class_name EnemyBase
extends CharacterBody3D
## Shared foundation every D-001 enemy inherits from (Jackal Claw, Jackal Pouncer, Brute,
## Scrap Kite, Herald).
##
## Takes all damage through contract `damage` (`EnemyDamageable` direct child + `Hurtbox` /
## `EnemyWeakpoint` children), so hitscan shots pass through the movement capsule onto the
## exact part hit and `Events.hit_landed` / `Events.enemy_killed` are each emitted once.
## Also provides stagger (`apply_stagger(duration_s, extra_wp_mult)`), shared electric cyan
## (`#36f0ff`) parry tells, D-001 attack-token coordination, `Events.explosion` radial
## knockback, and clean death cleanup.

const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
const EnemyDamageableScript := preload("res://enemies/base/enemy_damageable.gd")
const EnemyWeakpointScript := preload("res://enemies/base/enemy_weakpoint.gd")
const ParryTellScript := preload("res://enemies/base/parry_tell.gd")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
const EnemyAudioLoopPoolScript := preload("res://enemies/base/enemy_audio_loop_pool.gd")
const EnemyPresenceAudioScript := preload("res://enemies/base/enemy_presence_audio.gd")

const ENEMY_GROUP := &"enemy"
const WEAKPOINT_AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const STAGGER_HALO_BONE := Color(0.9373, 0.9020, 0.8235, 1.0) # #efe6d2
const INK_DARK := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012
const BODY_FLASH_COLOR := Color(1.0, 0.96, 0.88, 1.0)
const STAGGER_RECOIL_PITCH_RAD := 0.28
const GROUP_PLAYER := &"player"
## Groups of enemies that fly or hold position by design: only the fall check applies to them.
const STUCK_EXEMPT_GROUPS: Array[StringName] = [&"scrap_kite", &"herald"]
const STUCK_MOVE_EPSILON_M := 1.0
const STUCK_MIN_TARGET_DIST_M := 6.0
const RECOVERY_COOLDOWN_S := 10.0
## How far over a gate's floor a flyer is put: its body reaches 1.15 m below its origin (#2260).
const FLYER_LIFT_M := 1.3
const RECOVERY_CHUTE_SEARCH_M := 4.0
## A recovery spot must be this far from the player, so nobody pops in on top of them.
const RECOVERY_MIN_PLAYER_DIST_M := 9.0
## A spot this close to where the enemy got stuck would only jam it again.
const RECOVERY_SAME_SPOT_M := 4.0
## Hunting: how far out (share of the hunt distance) it walks to, how far it may step around the player at once,
## and how far to each side of the player's view two hunters aim so they do not stack.
const HUNT_GOAL_FRACTION := 0.7
const HUNT_ARC_RAD := 0.9
const HUNT_SIDE_RAD := 0.35
const HUNT_ACCEL_MPS2 := 25.0
const HUNT_REFRESH_S := 0.2

signal damaged(amount: float, source: Node, is_weakpoint: bool)
signal health_changed(current: float, maximum: float)
signal weakpoint_hit(weakpoint_id: StringName, amount: float, source: Node)
signal stagger_started(duration_s: float, extra_wp_mult: float)
signal stagger_ended()
signal died(source: Node, by_weakpoint: bool)
signal knockback_applied(impulse: Vector3, source: Node)
## Emitted after a fallen or stuck enemy was carried back to its spawn spot (health unchanged).
signal recovered_to_spawn(position: Vector3)

@export_group("Health & Damage")
## Max health (`0.0` falls back to `Tune.data.enemy_default_health`).
@export_range(0.0, 10000.0, 1.0) var max_health: float = 0.0
## Multiplier for non-weakpoint body hits (1.0 normal; 0.25 while Herald-cabled per D-001).
@export_range(0.0, 2.0, 0.05) var body_damage_scale: float = 1.0
## Automatically calls `queue_free()` after `Tune.data.enemy_death_cleanup_delay_s` on death.
@export var auto_cleanup_on_death: bool = true

@export_group("Physics & Knockback")
## Fraction of explosion knockback resisted (`0.0` = full knockback on fodder, higher on heavy Brute).
@export_range(0.0, 1.0, 0.05) var knockback_resistance: float = 0.0
## Vertical offset from feet (`global_position`) to the enemy's torso/hit center.
@export_range(0.1, 6.0, 0.05) var hit_center_height_m: float = 1.1
## Height above feet for the overhead comic stagger halo.
@export_range(0.5, 8.0, 0.05) var stagger_indicator_height_m: float = 2.35
## Enables gravity and floor friction integration (disable for flying enemies like Scrap Kite).
@export var apply_gravity: bool = true

@export_group("Visuals")
## Optional visual rig root tilted backward during stagger and scaled on death.
@export var visual_root_path: NodePath
## Optional body meshes flashed briefly on non-weakpoint hits.
@export var body_meshes: Array[MeshInstance3D] = []
## Tilts `_visual_root` backward during stagger (disable when the subclass rig animates stagger itself).
@export var apply_stagger_root_tilt: bool = true

@export_group("Audio")
## Positional presence-loop cue ID looked up in `EnemyPresenceAudio` (empty = no looping cue).
@export var presence_cue_id: StringName = &""
## Optional per-enemy volume trim (dB) added to `Tune.data.enemy_audio_loop_volume_db`.
@export_range(-18.0, 6.0, 0.5) var presence_volume_offset_db: float = 0.0

## Direct child `Damageable` (contract `damage`) that owns this enemy's health and `enemy_killed`.
var damageable: DamageableScript
var is_dead: bool = false
var knockback_velocity: Vector3 = Vector3.ZERO

var health: float:
	get:
		if damageable != null and is_instance_valid(damageable):
			return damageable.health
		return _cached_health
	set(value):
		_cached_health = value
		if damageable != null and is_instance_valid(damageable):
			damageable.health = value

var _cached_health: float = 0.0
var _visual_root: Node3D
var _visual_rest_rotation: Vector3 = Vector3.ZERO
var _visual_rest_scale: Vector3 = Vector3.ONE
var _weakpoints: Array[EnemyWeakpointScript] = []
var _hurtboxes: Array[HurtboxScript] = []
var _parry_tells: Array[ParryTellScript] = []
var _token_pool: AttackTokenPoolScript
var _presence_audio: EnemyPresenceAudioScript

var _stagger_left: float = 0.0
var _stagger_weakpoint_mult: float = 1.0
var _staggered: bool = false
var _body_flash_left: float = 0.0
var _body_flash_material: StandardMaterial3D
var _saved_body_overlays: Dictionary = {} # MeshInstance3D -> Material

var _death_cleanup_left: float = -1.0
var _death_cleanup_total: float = 0.0

var _stagger_indicator: Node3D
var _stagger_spin_rad: float = 0.0

## World position where this enemy was spawned (captured on its first physics tick, after the
## spawner has placed it). Fell-out and stuck enemies are carried back here.
var spawn_position: Vector3 = Vector3.ZERO
var _spawn_position_known: bool = false
var _stuck_anchor: Vector3 = Vector3.ZERO
var _stuck_time_s: float = 0.0
var _recovery_cooldown_left: float = 0.0
var _recovery_tell_left: float = -1.0
## World spots a stuck enemy may come back at: the arena's spawn gates (`Arena` fills it). Empty: only `spawn_position`.
var recovery_spots: Array[Vector3] = []
var _recovery_goal: Vector3 = Vector3.ZERO
## Where this enemy got stuck so far. It is never put back next to one of these.
var _jammed_at: Array[Vector3] = []
## Set by the `Arena` on the last enemies of its last wave: they walk up to the player and into view.
## Only movement changes; attacks still need their token.
var hunting: bool = false
var _hunt_arrived: bool = false
var _hunt_sight: bool = false
var _hunt_waypoint: Vector3 = Vector3.ZERO
var _hunt_refresh_left: float = 0.0
var _hunt_velocity: Vector3 = Vector3.ZERO


# ---- Shared hot-path caches (#799) -------------------------------------------------------
# Packmate lists, "does this nav map have regions" and the Player node are looked up by many
# enemies every physics tick. These statics answer from a cache so a 14-enemy fight does not
# allocate arrays or search the tree per enemy per tick.
const GROUP_CACHE_REFRESH_FRAMES := 15 # 0.25 s at 60 physics ticks/s
const PLAYER_SEARCH_RETRY_FRAMES := 60

## Counters the hot-path test reads (how often the slow paths actually ran).
static var group_scan_count: int = 0
static var nav_region_query_count: int = 0
static var player_find_child_count: int = 0

static var _group_cache: Dictionary = {} # StringName -> Array
static var _group_cache_frame: Dictionary = {} # StringName -> int
static var _group_cache_epoch: Dictionary = {} # StringName -> int
static var _group_epoch: int = 0
static var _nav_has_regions: Dictionary = {} # RID -> bool
static var _nav_signal_hooked: bool = false
static var _player_cache: Node3D = null
static var _player_search_frame: int = -1000000


## Cached members of `group` (shared array: do not modify it). Rebuilt when membership was
## flagged changed (`invalidate_group_cache`) or every 0.25 s. Callers still skip dead or
## detached entries.
static func get_group_cached(tree: SceneTree, group: StringName) -> Array:
	var frame: int = Engine.get_physics_frames()
	var cached: Variant = _group_cache.get(group, null)
	if cached != null \
			and int(_group_cache_epoch.get(group, -1)) == _group_epoch \
			and frame - int(_group_cache_frame.get(group, -1000000)) < GROUP_CACHE_REFRESH_FRAMES:
		return cached
	group_scan_count += 1
	var fresh: Array = tree.get_nodes_in_group(group)
	_group_cache[group] = fresh
	_group_cache_frame[group] = frame
	_group_cache_epoch[group] = _group_epoch
	return fresh


## Drops every cached lookup (scene change, tests).
static func reset_hot_path_caches() -> void:
	_group_cache.clear()
	_group_cache_frame.clear()
	_group_cache_epoch.clear()
	_nav_has_regions.clear()
	_player_cache = null
	_player_search_frame = -1000000


## Call when a node joins or leaves a cached group so the next lookup rebuilds.
static func invalidate_group_cache() -> void:
	_group_epoch += 1


## True when `nav_map` has at least one region. Cached per map; refreshed when the map syncs.
static func nav_map_has_regions(nav_map: RID) -> bool:
	if not nav_map.is_valid():
		return false
	if not _nav_signal_hooked:
		_nav_signal_hooked = true
		NavigationServer3D.map_changed.connect(_on_nav_map_changed)
	if _nav_has_regions.has(nav_map):
		return _nav_has_regions[nav_map]
	nav_region_query_count += 1
	var has_regions: bool = not NavigationServer3D.map_get_regions(nav_map).is_empty()
	_nav_has_regions[nav_map] = has_regions
	return has_regions


static func _on_nav_map_changed(map: RID) -> void:
	_nav_has_regions.erase(map)


## The Player node, cached once found. The by-name tree search is a rate-limited fallback and
## never runs again after it (or the `player` group) has succeeded.
static func find_player_cached(tree: SceneTree) -> Node3D:
	if tree == null:
		return null
	if is_instance_valid(_player_cache) and _player_cache.is_inside_tree():
		return _player_cache
	_player_cache = null
	var by_group: Node3D = tree.get_first_node_in_group(&"player") as Node3D
	if by_group != null:
		_player_cache = by_group
		return by_group
	var frame: int = Engine.get_physics_frames()
	if frame - _player_search_frame < PLAYER_SEARCH_RETRY_FRAMES:
		return null
	_player_search_frame = frame
	var current_scene: Node = tree.current_scene
	if current_scene != null:
		player_find_child_count += 1
		var found: Node = current_scene.find_child("Player", true, false)
		if found is Node3D:
			_player_cache = found as Node3D
			return _player_cache
	return null


func _enter_tree() -> void:
	invalidate_group_cache()
	# Runs top-down before children's `_ready()`, so descendant `Hurtbox`es always find `Damageable`.
	_ensure_damageable()


func _ready() -> void:
	if not is_in_group(ENEMY_GROUP):
		add_to_group(ENEMY_GROUP)
	_ensure_damageable()
	_bind_damageable()
	_resolve_visual_root()
	_discover_components()
	_ensure_presence_audio()
	reset_health()
	_connect_events()


func _exit_tree() -> void:
	invalidate_group_cache()
	_disconnect_events()
	release_attack_token()
	stop_parry_tell()
	stop_presence_audio()
	_restore_body_overlays()


func _physics_process(delta: float) -> void:
	if is_dead:
		_tick_death_cleanup(delta)
		return

	if not _spawn_position_known:
		set_spawn_position(global_position)
	if _tick_spawn_recovery(delta):
		return

	if _stagger_left > 0.0:
		_stagger_left = maxf(_stagger_left - delta, 0.0)
		_tick_stagger_visual(delta)
		if _stagger_left <= 0.0:
			end_stagger()

	if _body_flash_left > 0.0:
		_body_flash_left = maxf(_body_flash_left - delta, 0.0)
		if _body_flash_left <= 0.0:
			_restore_body_overlays()

	_integrate_motion(delta)


## Sets the spawn spot used by the fell-out / stuck safety net (spawners may call this explicitly).
func set_spawn_position(pos: Vector3) -> void:
	spawn_position = pos
	_spawn_position_known = true
	_stuck_anchor = global_position
	_stuck_time_s = 0.0


func is_recovering() -> bool:
	return _recovery_tell_left >= 0.0


## Carries the enemy to the nearest gate with a clear way to the player (`_pick_recovery_spot`) with the chute's dust + clang tell, keeping health.
## Returns false when it is on cooldown (at most one recovery per 10 s) or already recovering.
func recover_to_spawn() -> bool:
	if is_dead or is_recovering() or _recovery_cooldown_left > 0.0 or not _spawn_position_known:
		return false
	_recovery_cooldown_left = RECOVERY_COOLDOWN_S
	_recovery_tell_left = maxf(Tune.data.spawn_chute_tell_s, 0.0)
	_recovery_goal = _pick_recovery_spot()
	stop_parry_tell()
	release_attack_token()
	velocity = Vector3.ZERO
	knockback_velocity = Vector3.ZERO
	var chute: Node = _find_spawn_chute()
	if chute != null:
		chute.call(&"trigger_tell_preview", true)
	return true


## The arena's safety net: carries the enemy away now, ignoring the 10 s cooldown, to `goal` (a spot near the player)
## or, with no goal, to the gate `_pick_recovery_spot` picks. Same dust + clang tell as every recovery.
func force_recover(goal: Vector3 = Vector3.INF) -> bool:
	if is_recovering():
		return true
	_recovery_cooldown_left = 0.0
	if not recover_to_spawn():
		return false
	if goal != Vector3.INF:
		_recovery_goal = goal
	return true


## Whether the no-progress check applies (flyers and the Herald only get the fall check).
func _uses_stuck_check() -> bool:
	if not apply_gravity:
		return false
	for g: StringName in STUCK_EXEMPT_GROUPS:
		if is_in_group(g):
			return false
	return true


## Subclass hook: return true while the enemy is busy for its own reasons (spawning, mid-attack, cooldown).
func _is_recovery_exempt() -> bool:
	return false


func _get_recovery_target() -> Node3D:
	if has_method(&"get_target"):
		var t: Variant = call(&"get_target")
		if t is Node3D and is_instance_valid(t):
			return t as Node3D
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(GROUP_PLAYER) as Node3D


## Returns true while a recovery is in progress (the caller then skips normal motion this tick).
## (Not `_tick_recovery`: `JackalClaw` already uses that name for its post-swipe state.)
func _tick_spawn_recovery(delta: float) -> bool:
	if _recovery_cooldown_left > 0.0:
		_recovery_cooldown_left = maxf(_recovery_cooldown_left - delta, 0.0)
	if _recovery_tell_left >= 0.0:
		_recovery_tell_left -= delta
		velocity = Vector3.ZERO
		if _recovery_tell_left <= 0.0:
			_recovery_tell_left = -1.0
			global_position = _recovery_goal + (Vector3.ZERO if apply_gravity else Vector3.UP * FLYER_LIFT_M)
			velocity = Vector3.ZERO
			knockback_velocity = Vector3.ZERO
			_stuck_anchor = global_position
			_stuck_time_s = 0.0
			recovered_to_spawn.emit(_recovery_goal)
		return true

	if global_position.y < spawn_position.y - Tune.data.enemy_fall_limit_m:
		recover_to_spawn()
		return is_recovering()

	if not _uses_stuck_check():
		return false
	var target: Node3D = _get_recovery_target()
	var busy: bool = is_staggered() or _is_recovery_exempt() or is_parry_tell_active() \
			or has_attack_token() or target == null
	if busy or target.global_position.distance_to(global_position) <= _stuck_min_target_dist_m():
		_stuck_anchor = global_position
		_stuck_time_s = 0.0
		return false
	if global_position.distance_to(_stuck_anchor) >= STUCK_MOVE_EPSILON_M:
		_stuck_anchor = global_position
		_stuck_time_s = 0.0
		return false
	_stuck_time_s += delta
	if _stuck_time_s >= Tune.data.enemy_stuck_time_s:
		_stuck_time_s = 0.0
		if _waits_below(target):
			return false
		_jammed_at.append(global_position)
		recover_to_spawn()
		return is_recovering()
	return false


## Within this distance of the player, standing still is normal behaviour (the Brute holds its firing range).
func _stuck_min_target_dist_m() -> float:
	if is_in_group(&"brute"):
		return Tune.data.brute_hold_max_m + 4.0
	return STUCK_MIN_TARGET_DIST_M


## True when the enemy already stands as close as the navmesh lets it come (the player is up on a ledge): it waits.
func _waits_below(target: Node3D) -> bool:
	var map: RID = get_world_3d().navigation_map
	if not nav_map_has_regions(map):
		return false
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, global_position, target.global_position, true)
	return path.size() > 0 and path[path.size() - 1].distance_to(global_position) < STUCK_MOVE_EPSILON_M \
			and NavigationServer3D.map_get_closest_point(map, global_position).distance_to(global_position) < 0.6


## The gate nearest the player that is not where this enemy jammed, has room and a clear first stretch, and leads all
## the way to the player. Without one, the enemy's own spawn spot.
func _pick_recovery_spot() -> Vector3:
	var target: Node3D = _get_recovery_target()
	if target == null or recovery_spots.is_empty() or not is_inside_tree():
		return spawn_position
	var map: RID = get_world_3d().navigation_map
	if not nav_map_has_regions(map):
		return spawn_position
	var goal: Vector3 = NavigationServer3D.map_get_closest_point(map, target.global_position)
	var best: Vector3 = spawn_position
	var best_length: float = INF
	for spot: Vector3 in recovery_spots:
		if _jammed_at.any(func(at: Vector3) -> bool: return at.distance_to(spot) < RECOVERY_SAME_SPOT_M) \
				or spot.distance_to(target.global_position) < RECOVERY_MIN_PLAYER_DIST_M:
			continue
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, spot, goal, true)
		if path.size() < 2 or path[path.size() - 1].distance_to(goal) > 1.5 or path[0].distance_to(spot) > 1.5:
			continue
		var length: float = 0.0
		for i: int in path.size() - 1:
			length += path[i].distance_to(path[i + 1])
		if length < best_length and _way_out_is_clear(spot, path):
			best_length = length
			best = spot
	return best


## Sweeps a body-sized ball along the first `WAY_OUT_M` of `path`.
func _way_out_is_clear(spot: Vector3, path: PackedVector3Array) -> bool:
	const WAY_OUT_M := 5.0
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var from: Vector3 = spot
	var walked: float = 0.0
	for point: Vector3 in path:
		if walked >= WAY_OUT_M:
			break
		if point.distance_to(from) < 0.05:
			continue
		query.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP)
		query.motion = point - from
		if get_world_3d().direct_space_state.cast_motion(query)[0] < 0.98:
			return false
		walked += point.distance_to(from)
		from = point
	return true


func _find_spawn_chute() -> Node:
	if not is_inside_tree():
		return null
	var best: Node = null
	var best_d: float = RECOVERY_CHUTE_SEARCH_M
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n != self and n is Marker3D and n.has_method(&"trigger_tell_preview"):
			var d: float = (n as Marker3D).global_position.distance_to(_recovery_goal)
			if d <= best_d:
				best_d = d
				best = n
		stack.append_array(n.get_children())
	return best


## Effective maximum health, falling back to `Tune.data.enemy_default_health` when `max_health <= 0`.
func get_effective_max_health() -> float:
	return max_health if max_health > 0.0 else Tune.data.enemy_default_health


## Returns the direct child `Damageable` component (contract `damage`).
func get_damageable() -> DamageableScript:
	_ensure_damageable()
	return damageable


## Restores health to full and clears death state.
func reset_health() -> void:
	var was_dead: bool = is_dead
	is_dead = false
	_death_cleanup_left = -1.0
	var effective_max: float = get_effective_max_health()
	_ensure_damageable()
	if damageable != null and is_instance_valid(damageable):
		damageable.max_health = effective_max
	_cached_health = effective_max
	if was_dead and _presence_audio != null and is_instance_valid(_presence_audio):
		_presence_audio.start_loop()
	health_changed.emit(health, effective_max)


func is_alive() -> bool:
	return not is_dead and health > 0.0


## World-space torso center used for explosion vectors, default hit points, and frustum checks.
func get_hit_center() -> Vector3:
	return global_position + Vector3(0.0, hit_center_height_m, 0.0)


## Point tested against the camera frustum by `AttackTokenPool`.
func get_attack_visibility_point() -> Vector3:
	return get_hit_center()


## Current weakpoint multiplier, including the extra stagger bonus while staggered.
func get_weakpoint_multiplier() -> float:
	var base_mult: float = Tune.data.weakpoint_multiplier
	if is_staggered():
		return base_mult * _stagger_weakpoint_mult
	return base_mult


## Computes how much damage a hit of raw `amount` would deal right now without applying it.
func damage_for(amount: float, is_weakpoint: bool = false) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	if damageable != null and is_instance_valid(damageable):
		return damageable.damage_for(amount, is_weakpoint)
	var mult: float = get_weakpoint_multiplier() if is_weakpoint else maxf(body_damage_scale, 0.0)
	return clampf(amount * mult, 0.0, health)


## Direct damage with no shot behind it (blasts, melee). `amount` is before multipliers; returns the
## damage dealt. Emits no `hit_landed`, so it never fills Rage by itself.
func apply_damage(amount: float, source: Node = null, is_weakpoint: bool = false) -> float:
	_ensure_damageable()
	return damageable.apply_damage(amount, source, is_weakpoint)


## Enters or refreshes stagger state for `duration_s` seconds with an extra weakpoint multiplier
## (`extra_wp_mult`, stacked on top of `Tune.data.weakpoint_multiplier`).
## Immediately cancels active parry tells and releases any held attack token.
func apply_stagger(duration_s: float = -1.0, extra_wp_mult: float = -1.0) -> void:
	if is_dead:
		return
	var dur: float = duration_s if duration_s > 0.0 else Tune.data.enemy_stagger_default_s
	var mult: float = extra_wp_mult if extra_wp_mult > 0.0 else Tune.data.enemy_stagger_weakpoint_mult
	var was_staggered: bool = is_staggered()
	_staggered = true
	_stagger_left = maxf(_stagger_left, dur) if was_staggered else dur
	_stagger_weakpoint_mult = maxf(_stagger_weakpoint_mult, mult) if was_staggered else mult

	stop_parry_tell()
	release_attack_token()
	_set_stagger_visual(true)
	_on_stagger_started(_stagger_left, _stagger_weakpoint_mult)
	stagger_started.emit(_stagger_left, _stagger_weakpoint_mult)


func is_staggered() -> bool:
	return _stagger_left > 0.0 and not is_dead


func get_stagger_remaining_s() -> float:
	return _stagger_left if is_staggered() else 0.0


func get_stagger_weakpoint_mult() -> float:
	return _stagger_weakpoint_mult if is_staggered() else 1.0


## Ends stagger immediately and restores normal posture and weakpoint glow.
func end_stagger() -> void:
	var was_active: bool = _staggered or _stagger_left > 0.0 or _stagger_weakpoint_mult > 1.0
	_staggered = false
	_stagger_left = 0.0
	_stagger_weakpoint_mult = 1.0
	_set_stagger_visual(false)
	if was_active:
		_on_stagger_ended()
		stagger_ended.emit()


## Adds a knockback impulse to this enemy immediately.
func apply_knockback(impulse: Vector3, source: Node = null) -> void:
	if is_dead or impulse.length_squared() <= 0.0:
		return
	knockback_velocity += impulse
	velocity += impulse
	knockback_applied.emit(impulse, source)


## Flashes all registered weakpoints hot amber `#ffb21f`.
func trigger_weakpoint_flash(duration_s: float = -1.0) -> void:
	for wp: EnemyWeakpointScript in _weakpoints:
		if is_instance_valid(wp):
			wp.trigger_hit_flash(duration_s)


func register_hurtbox(hb: HurtboxScript) -> void:
	if hb == null:
		return
	if not _hurtboxes.has(hb):
		_hurtboxes.append(hb)
	_ensure_damageable()
	if damageable != null and is_instance_valid(damageable):
		if hb.damageable == null:
			hb.damageable = damageable
		damageable.has_hurtboxes = true
	if hb.has_method(&"bind_enemy"):
		hb.call(&"bind_enemy", self)


func get_hurtboxes() -> Array[HurtboxScript]:
	return _hurtboxes


func register_weakpoint(wp: EnemyWeakpointScript) -> void:
	if wp == null:
		return
	if not _weakpoints.has(wp):
		_weakpoints.append(wp)
	wp.bind_enemy(self)
	var inner_hb: HurtboxScript = wp.get_hurtbox()
	if inner_hb != null:
		register_hurtbox(inner_hb)


func get_weakpoints() -> Array[EnemyWeakpointScript]:
	return _weakpoints


func register_parry_tell(tell: ParryTellScript) -> void:
	if tell != null and not _parry_tells.has(tell):
		_parry_tells.append(tell)


func get_parry_tells() -> Array[ParryTellScript]:
	return _parry_tells


## Starts the shared cyan `#36f0ff` parry tell (blocked while dead or staggered).
func start_parry_tell(duration_s: float = -1.0, tell_index: int = 0) -> void:
	if is_dead or is_staggered() or _parry_tells.is_empty():
		return
	var idx: int = clampi(tell_index, 0, _parry_tells.size() - 1)
	var tell: ParryTellScript = _parry_tells[idx]
	if is_instance_valid(tell):
		tell.start_tell(duration_s)


## Stops every active parry tell on this enemy.
func stop_parry_tell() -> void:
	for tell: ParryTellScript in _parry_tells:
		if is_instance_valid(tell):
			tell.stop_tell()


func is_parry_tell_active() -> bool:
	for tell: ParryTellScript in _parry_tells:
		if is_instance_valid(tell) and tell.is_active():
			return true
	return false


func set_attack_token_pool(pool: AttackTokenPoolScript) -> void:
	if _token_pool != null and is_instance_valid(_token_pool) and _token_pool != pool:
		_token_pool.release_token(self)
	_token_pool = pool


func get_attack_token_pool() -> AttackTokenPoolScript:
	if _token_pool != null and is_instance_valid(_token_pool):
		return _token_pool
	_token_pool = AttackTokenPoolScript.get_for_node(self)
	return _token_pool


func request_attack_token(kind: AttackTokenPoolScript.AttackKind, camera_override: Camera3D = null) -> bool:
	if is_dead or is_staggered():
		return false
	var pool: AttackTokenPoolScript = get_attack_token_pool()
	if pool == null:
		return false
	return pool.request_token(self, kind, camera_override)


func release_attack_token() -> void:
	if _token_pool != null and is_instance_valid(_token_pool):
		_token_pool.release_token(self)


func has_attack_token(kind_filter: int = -1) -> bool:
	if _token_pool == null or not is_instance_valid(_token_pool):
		return false
	return _token_pool.has_token(self, kind_filter)


func register_presence_audio(audio: EnemyPresenceAudioScript) -> void:
	if audio == null:
		return
	_presence_audio = audio
	audio.bind_enemy(self)


func get_presence_audio() -> EnemyPresenceAudioScript:
	return _presence_audio


func is_presence_audio_playing() -> bool:
	return _presence_audio != null and is_instance_valid(_presence_audio) and _presence_audio.is_loop_active()


func stop_presence_audio() -> void:
	if _presence_audio != null and is_instance_valid(_presence_audio):
		_presence_audio.stop_immediately()


func set_audio_loop_pool(pool: EnemyAudioLoopPoolScript) -> void:
	if _presence_audio != null and is_instance_valid(_presence_audio):
		_presence_audio.set_pool(pool)


func get_audio_loop_pool() -> EnemyAudioLoopPoolScript:
	if _presence_audio != null and is_instance_valid(_presence_audio):
		return _presence_audio.get_pool()
	return EnemyAudioLoopPoolScript.get_for_node(self)


## How much a living enemy of the scene at `scene_path` counts toward holding the next wave.
static func threat_of(scene_path: String) -> int:
	match scene_path.get_file().get_basename():
		"jackal_claw":
			return Tune.data.threat_weight_claw
		"jackal_pouncer":
			return Tune.data.threat_weight_pouncer
		"scrap_kite":
			return Tune.data.threat_weight_kite
		"herald":
			return Tune.data.threat_weight_herald
		"brute":
			return Tune.data.threat_weight_brute
	return 1


## The movement of a hunting enemy: `ai_vel` (the normal AI's wish) unless it has not yet come within
## `arena_hunt_distance_m` of the player and into view. An attack in progress is never overridden.
func _apply_hunt(ai_vel: Vector3, delta: float) -> Vector3:
	var target: Node3D = _get_recovery_target()
	if target == null or is_staggered() or get(&"ai_enabled") == false or not _can_hunt_move():
		_hunt_velocity = Vector3(ai_vel.x, 0.0, ai_vel.z)
		return ai_vel
	# Flyers (the Scrap Kite) come down to their lowest orbit.
	if has_method(&"get_altitude_m"):
		var drop: float = Tune.data.kite_altitude_min_m - float(call(&"get_altitude_m"))
		ai_vel.y = clampf(drop * 1.5, -3.0, 3.0)

	var from_target: Vector3 = global_position - target.global_position
	from_target.y = 0.0
	var dist: float = from_target.length()
	var reach: float = Tune.data.arena_hunt_distance_m
	var camera: Camera3D = target.get_node_or_null(^"Camera") as Camera3D
	_hunt_refresh_left -= delta
	var refresh: bool = _hunt_refresh_left <= 0.0
	if refresh:
		_hunt_refresh_left = HUNT_REFRESH_S
		_hunt_sight = _seen_from(target)
	if dist > reach or not _hunt_sight:
		_hunt_arrived = false
	elif dist <= reach - 0.5 and (camera == null or camera.is_position_in_frustum(get_hit_center())):
		_hunt_arrived = true

	if _hunt_arrived:
		# Here and seen: the normal AI takes over, but does not back out of reach again.
		var flat := Vector3(ai_vel.x, 0.0, ai_vel.z)
		var out: Vector3 = from_target.normalized()
		if dist > reach - 2.0 and flat.dot(out) > 0.0:
			flat -= out * flat.dot(out)
		_hunt_velocity = flat
		return Vector3(flat.x, ai_vel.y, flat.z)

	var look: Vector3 = -(camera if camera != null else target).global_basis.z
	var side: float = HUNT_SIDE_RAD if get_instance_id() % 2 == 0 else -HUNT_SIDE_RAD
	var bearing: float = atan2(look.x, look.z) + side
	if dist < reach + 4.0:
		# Close by: walk around the player to the front rather than through them.
		var current: float = atan2(from_target.x, from_target.z)
		bearing = current + clampf(wrapf(bearing - current, -PI, PI), -HUNT_ARC_RAD, HUNT_ARC_RAD)
	var goal: Vector3 = target.global_position + Vector3(sin(bearing), 0.0, cos(bearing)) * reach * HUNT_GOAL_FRACTION
	if refresh:
		_hunt_waypoint = _next_waypoint(goal)
	var step: Vector3 = _hunt_waypoint - global_position
	step.y = 0.0
	if step.length() < 0.6:
		step = goal - global_position
		step.y = 0.0
	_hunt_velocity = _hunt_velocity.move_toward(step.normalized() * _hunt_speed(), HUNT_ACCEL_MPS2 * delta)
	return Vector3(_hunt_velocity.x, ai_vel.y, _hunt_velocity.z)


## Whether the hunt may steer: not during an attack or its recovery. Every enemy's first `State`
## is its moving one (Claw CHASE, Pouncer and Kite ORBIT, Brute WALK, Herald HOLD).
func _can_hunt_move() -> bool:
	if has_attack_token() or is_parry_tell_active() or is_recovering():
		return false
	return not has_method(&"get_state") or int(call(&"get_state")) == 0


func _hunt_speed() -> float:
	match scene_file_path.get_file().get_basename():
		"brute":
			return Tune.data.brute_walk_speed
		"herald":
			return Tune.data.herald_walk_speed
		"scrap_kite":
			return Tune.data.kite_drift_speed
		"jackal_pouncer":
			return Tune.data.pouncer_run_speed
	return Tune.data.jackal_claw_run_speed


## True when nothing solid stands between the player's eyes and this enemy.
func _seen_from(target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		target.global_position + Vector3(0.0, 1.6, 0.0), get_hit_center(), 1)
	var exclude: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		exclude.append((target as CollisionObject3D).get_rid())
	query.exclude = exclude
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider is CharacterBody3D


## The next point on the way to `goal`: along the navmesh where the level has one, else `goal` itself.
func _next_waypoint(goal: Vector3) -> Vector3:
	var map: RID = get_world_3d().navigation_map
	if not nav_map_has_regions(map):
		return goal
	for point: Vector3 in NavigationServer3D.map_get_path(map, global_position, goal, true):
		if Vector2(point.x - global_position.x, point.z - global_position.z).length() > 0.6:
			return point
	return goal


## Subclasses override this to supply desired AI movement velocity while alive and not staggered.
func _compute_ai_velocity(_delta: float) -> Vector3:
	return Vector3.ZERO


## Optional subclass hook to override `damage_for()` (return `< 0.0` to use standard multipliers).
func _override_damage_for(_amount: float, _is_weakpoint: bool) -> float:
	return -1.0


## Optional subclass hook to defer `died` / `Events.enemy_killed` on a lethal hit (e.g. Pouncer corkscrew).
func _should_defer_death_on_hit(_amount: float, _source: Node, _is_weakpoint: bool) -> bool:
	return false


## Optional subclass hook invoked whenever `damageable` reports damage.
func _on_damaged(_amount: float, _source: Node, _is_weakpoint: bool) -> void:
	pass


## Optional subclass hook invoked when stagger starts or refreshes.
func _on_stagger_started(_duration_s: float, _extra_wp_mult: float) -> void:
	pass


## Optional subclass hook invoked when stagger ends.
func _on_stagger_ended() -> void:
	pass


## Optional subclass hook invoked during death cleanup before `died` emits.
func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	pass


func _notify_weakpoint_hit(wp_id: StringName, amount: float, source: Node) -> void:
	weakpoint_hit.emit(wp_id, amount, source)


func _integrate_motion(delta: float) -> void:
	var ai_vel: Vector3 = Vector3.ZERO if is_staggered() else _compute_ai_velocity(delta)
	if hunting:
		ai_vel = _apply_hunt(ai_vel, delta)
	if apply_gravity:
		if not is_on_floor():
			knockback_velocity.y -= Tune.data.enemy_knockback_gravity_mps2 * delta
		elif knockback_velocity.y < 0.0:
			knockback_velocity.y = 0.0

	var horiz_kb := Vector3(knockback_velocity.x, 0.0, knockback_velocity.z)
	var friction: float = Tune.data.enemy_knockback_friction_mps2 * (1.0 if is_on_floor() or not apply_gravity else 0.25)
	horiz_kb = horiz_kb.move_toward(Vector3.ZERO, friction * delta)
	knockback_velocity.x = horiz_kb.x
	knockback_velocity.z = horiz_kb.z

	velocity = Vector3(ai_vel.x + knockback_velocity.x, ai_vel.y + knockback_velocity.y, ai_vel.z + knockback_velocity.z)
	move_and_slide()
	if is_on_floor() and knockback_velocity.y < 0.0:
		knockback_velocity.y = 0.0


func _die(source: Node, by_weakpoint: bool) -> void:
	if is_dead:
		return
	is_dead = true
	_cached_health = 0.0
	if is_in_group(ENEMY_GROUP):
		remove_from_group(ENEMY_GROUP)

	release_attack_token()
	stop_parry_tell()
	stop_presence_audio()
	_staggered = false
	_stagger_left = 0.0
	_stagger_weakpoint_mult = 1.0
	_set_stagger_visual(false)
	_restore_body_overlays()
	_disconnect_events()
	_disable_collision()

	_on_died(source, by_weakpoint)
	died.emit(source, by_weakpoint)

	if auto_cleanup_on_death:
		var delay_s: float = maxf(Tune.data.enemy_death_cleanup_delay_s, 0.0)
		if delay_s <= 0.0:
			queue_free()
		else:
			_death_cleanup_total = delay_s
			_death_cleanup_left = delay_s


func _tick_death_cleanup(delta: float) -> void:
	if _death_cleanup_left < 0.0:
		return
	_death_cleanup_left = maxf(_death_cleanup_left - delta, 0.0)
	if _visual_root != null and _death_cleanup_total > 0.0:
		var hold_s: float = minf(maxf(Tune.data.enemy_death_hold_s, 0.0), _death_cleanup_total)
		var squash_total: float = _death_cleanup_total - hold_s
		var elapsed: float = _death_cleanup_total - _death_cleanup_left
		var t: float = 1.0
		if squash_total > 0.0 and elapsed > hold_s:
			t = clampf(1.0 - (elapsed - hold_s) / squash_total, 0.0, 1.0)
		_visual_root.scale = _visual_rest_scale * Vector3(1.0, maxf(t, 0.08), 1.0)
	if _death_cleanup_left <= 0.0:
		_death_cleanup_left = -1.0
		queue_free()


func _disable_collision() -> void:
	collision_layer = 0
	collision_mask = 0
	for child: Node in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true
	for wp: EnemyWeakpointScript in _weakpoints:
		if is_instance_valid(wp):
			wp.disable_collision()
	for hb: HurtboxScript in _hurtboxes:
		if not is_instance_valid(hb):
			continue
		if hb.has_method(&"disable_collision"):
			hb.call(&"disable_collision")
		else:
			var hb_obj: Object = hb
			if hb_obj is Area3D:
				var area: Area3D = hb_obj as Area3D
				area.set_deferred(&"monitoring", false)
				area.set_deferred(&"monitorable", false)
				area.monitoring = false
				area.monitorable = false
			hb.collision_layer = 0
			hb.collision_mask = 0
			for child: Node in hb.get_children():
				if child is CollisionShape3D:
					(child as CollisionShape3D).disabled = true


func _ensure_damageable() -> void:
	if damageable != null and is_instance_valid(damageable):
		return
	damageable = DamageableScript.find_on(self)
	if damageable == null:
		var created := EnemyDamageableScript.new()
		created.name = "Damageable"
		add_child(created)
		damageable = created


func _bind_damageable() -> void:
	if damageable == null or not is_instance_valid(damageable):
		return
	if not damageable.damaged.is_connected(_on_damageable_damaged):
		damageable.damaged.connect(_on_damageable_damaged)
	if not damageable.died.is_connected(_on_damageable_died):
		damageable.died.connect(_on_damageable_died)


func _resolve_visual_root() -> void:
	if not visual_root_path.is_empty():
		_visual_root = get_node_or_null(visual_root_path) as Node3D
	elif has_node("Visual"):
		_visual_root = get_node("Visual") as Node3D
	elif has_node("VisualRoot"):
		_visual_root = get_node("VisualRoot") as Node3D
	if _visual_root != null:
		_visual_rest_rotation = _visual_root.rotation
		_visual_rest_scale = _visual_root.scale


func _discover_components() -> void:
	_collect_components_recursive(self)


func _collect_components_recursive(node: Node) -> void:
	for child: Node in node.get_children():
		if child is EnemyWeakpointScript:
			register_weakpoint(child as EnemyWeakpointScript)
		elif child is HurtboxScript:
			register_hurtbox(child as HurtboxScript)
		elif child is ParryTellScript:
			register_parry_tell(child as ParryTellScript)
		elif child is EnemyPresenceAudioScript:
			register_presence_audio(child as EnemyPresenceAudioScript)
		_collect_components_recursive(child)


func _ensure_presence_audio() -> void:
	if _presence_audio != null and is_instance_valid(_presence_audio):
		return
	if presence_cue_id.is_empty():
		return
	var audio := EnemyPresenceAudioScript.new()
	audio.name = "PresenceAudio"
	audio.position = Vector3(0.0, hit_center_height_m, 0.0)
	audio.cue_id = presence_cue_id
	audio.volume_offset_db = presence_volume_offset_db
	add_child(audio)
	register_presence_audio(audio)


func _connect_events() -> void:
	if not Events.explosion.is_connected(_on_explosion):
		Events.explosion.connect(_on_explosion)


func _disconnect_events() -> void:
	if Events.explosion.is_connected(_on_explosion):
		Events.explosion.disconnect(_on_explosion)


func _trigger_body_flash() -> void:
	if body_meshes.is_empty():
		return
	if _body_flash_material == null:
		_body_flash_material = StandardMaterial3D.new()
		_body_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_body_flash_material.albedo_color = BODY_FLASH_COLOR
		_body_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_body_flash_material.albedo_color.a = 0.55
	for mesh: MeshInstance3D in body_meshes:
		if is_instance_valid(mesh) and not _saved_body_overlays.has(mesh):
			_saved_body_overlays[mesh] = mesh.material_overlay
			mesh.material_overlay = _body_flash_material
	_body_flash_left = Tune.data.enemy_body_flash_s


func _restore_body_overlays() -> void:
	for mesh: Variant in _saved_body_overlays.keys():
		if mesh is MeshInstance3D and is_instance_valid(mesh):
			(mesh as MeshInstance3D).material_overlay = _saved_body_overlays[mesh] as Material
	_saved_body_overlays.clear()


func _set_stagger_visual(active: bool) -> void:
	for wp: EnemyWeakpointScript in _weakpoints:
		if is_instance_valid(wp):
			wp.set_stagger_boost(active)

	if _visual_root != null and apply_stagger_root_tilt:
		if active:
			_visual_root.rotation = _visual_rest_rotation + Vector3(STAGGER_RECOIL_PITCH_RAD, 0.0, 0.0)
		else:
			_visual_root.rotation = _visual_rest_rotation

	if active:
		_ensure_stagger_indicator()
	if _stagger_indicator != null:
		_stagger_indicator.visible = active


func _tick_stagger_visual(delta: float) -> void:
	if _stagger_indicator == null or not _stagger_indicator.visible:
		return
	_stagger_spin_rad += delta * 2.8
	_stagger_indicator.rotation.y = _stagger_spin_rad


func _ensure_stagger_indicator() -> void:
	if _stagger_indicator != null:
		return
	_stagger_indicator = Node3D.new()
	_stagger_indicator.name = "StaggerIndicator"
	_stagger_indicator.position = Vector3(0.0, stagger_indicator_height_m, 0.0)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.34
	ring_mesh.outer_radius = 0.44
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 10

	# Bone-white, not amber: the weakpoint must be the only amber on a staggered enemy.
	var amber_mat := StandardMaterial3D.new()
	amber_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber_mat.albedo_color = STAGGER_HALO_BONE

	var ink_mat := StandardMaterial3D.new()
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_mat.albedo_color = INK_DARK
	ink_mat.cull_mode = BaseMaterial3D.CULL_FRONT

	var ring := MeshInstance3D.new()
	ring.name = "StaggerRing"
	ring.mesh = ring_mesh
	ring.material_override = amber_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stagger_indicator.add_child(ring)

	var ring_ink := MeshInstance3D.new()
	ring_ink.name = "StaggerRingInk"
	var ink_torus := TorusMesh.new()
	ink_torus.inner_radius = 0.31
	ink_torus.outer_radius = 0.47
	ink_torus.rings = 20
	ink_torus.ring_segments = 10
	ring_ink.mesh = ink_torus
	ring_ink.material_override = ink_mat
	ring_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stagger_indicator.add_child(ring_ink)

	# Three chunky comic diamond stars orbiting the stagger halo with dark ink hulls.
	var star_mesh := PrismMesh.new()
	star_mesh.size = Vector3(0.075, 0.09, 0.06)
	var star_ink_mesh := PrismMesh.new()
	star_ink_mesh.size = Vector3(0.12, 0.14, 0.105)
	for i: int in 3:
		var angle: float = (TAU / 3.0) * float(i)
		var star_pivot := Node3D.new()
		star_pivot.name = "StaggerStar%d" % i
		star_pivot.position = Vector3(cos(angle) * 0.48, 0.08, sin(angle) * 0.48)
		star_pivot.rotation = Vector3(0.0, -angle, 0.35)
		var star := MeshInstance3D.new()
		star.mesh = star_mesh
		star.material_override = amber_mat
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_pivot.add_child(star)
		var star_ink := MeshInstance3D.new()
		star_ink.mesh = star_ink_mesh
		star_ink.material_override = ink_mat
		star_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_pivot.add_child(star_ink)
		_stagger_indicator.add_child(star_pivot)

	add_child(_stagger_indicator)


func _on_explosion(origin: Vector3, radius: float, force: float, source: Node) -> void:
	if is_dead or radius <= 0.0 or force <= 0.0 or knockback_resistance >= Tune.data.enemy_heavy_knockback_resistance:
		return
	var offset: Vector3 = get_hit_center() - origin
	var dist: float = offset.length()
	if dist > radius:
		return
	if not BlastSight.has_clear_line(origin, self, get_hit_center()):
		return

	var dir: Vector3 = (offset / dist) if dist > 0.001 else Vector3.UP
	dir.y = maxf(dir.y, Tune.data.enemy_explosion_upward_bias)
	dir = dir.normalized()

	var t: float = clampf(dist / radius, 0.0, 1.0)
	var falloff: float = lerpf(1.0, Tune.data.enemy_knockback_min_falloff, t)
	var resistance_scale: float = clampf(1.0 - knockback_resistance, 0.0, 1.0)
	var impulse: Vector3 = dir * (force * falloff * resistance_scale)
	apply_knockback(impulse, source)


func _on_damageable_damaged(amount: float, source: Node, is_weakpoint: bool) -> void:
	if is_dead:
		return
	_cached_health = damageable.health if (damageable != null and is_instance_valid(damageable)) else 0.0
	if is_weakpoint:
		trigger_weakpoint_flash()
	else:
		_trigger_body_flash()
	_on_damaged(amount, source, is_weakpoint)
	damaged.emit(amount, source, is_weakpoint)
	health_changed.emit(health, get_effective_max_health())


func _on_damageable_died(source: Node, by_weakpoint: bool) -> void:
	# `Damageable` already emits `Events.enemy_killed(parent, by_weakpoint)` once per contract `damage`.
	_die(source, by_weakpoint)
