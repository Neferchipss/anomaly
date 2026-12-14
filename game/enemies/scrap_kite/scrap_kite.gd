class_name ScrapKite
extends EnemyBase
## Scrap Kite (council D-001, Level 2's air threat): a junk carrion bird that circles 6-12 m up and
## 6-12 m out, stops dead, spreads its wings flat for ~0.9 s with a winch ratchet and a cyan harpoon
## head, then throws a slow harpoon at where the player stands. Parry the harpoon and it flies back
## into the amber lift core, which kills the Kite. Shoot the core out and the Kite crashes, hurting
## enemies (never the player) within 3 m of where it lands; killing it any other way just drops it.

const VisualScript := preload("res://enemies/scrap_kite/scrap_kite_visual.gd")
const HarpoonScene := preload("res://enemies/scrap_kite/kite_harpoon.tscn")
const BurstScript := preload("res://enemies/jackal_pouncer/pouncer_burst.gd")

const GROUP_SCRAP_KITE := &"scrap_kite"
## Enemies the crash can hurt. The player is never in these groups.
const ENEMY_GROUPS: Array[StringName] = [&"enemy", &"enemies"]
const RADIAL_GAIN := 1.2
const CLIMB_GAIN := 1.5
const CLIMB_MAX_MPS := 3.0
const TURN_SPEED_RAD := 3.0
## Player eye height: the camera only sees 34 degrees above a level aim, so a Kite throwing from
## `alt` must be at least 1.8 x (alt - EYE) away to be on screen (`kb/references/scrap-kite.md`).
const EYE_HEIGHT_M := 1.7
const SCREEN_RATIO := 1.8
const SCREEN_SLACK_M := 0.3
const RETRY_S := 0.25
const CEILING_CHECK_S := 0.3
const CEILING_RAY_M := 40.0
const FALL_TIMEOUT_S := 6.0
## A falling Kite lands only on contact whose normal points at least this far up (#1582).
const FLOOR_CONTACT_MIN_NORMAL_Y := 0.5
## How far outside the orbit band a throw may still start.
const THROW_RANGE_SLACK_M := 1.0
const KNOCKBACK_DECAY_MPS2 := 14.0
## Blocked-orbit recovery (#698): a Kite farther than this from where it wants to be, and moving
## that has not moved more than `BLOCKED_MOVE_M` for `kite_blocked_time_s`, counts as blocked.
const BLOCKED_ERROR_M := 1.0
const BLOCKED_MOVE_M := 1.0
const GOAL_ARRIVE_M := 1.5
const MAX_ORBIT_REPICKS := 3
## Angle (from where the Kite is now) and band fraction of each re-pick; the 4th block falls back.
const REPICK_ANGLES_DEG: Array[float] = [110.0, 220.0, 160.0]
const REPICK_ALTITUDE_FRACTIONS: Array[float] = [0.9, 0.1, 0.5]
const FALLBACK_LIFT_M := 3.0
## The crash ray starts this far above the impact point, so the floor under the wreck never blocks it.
const CRASH_RAY_LIFT_M := 0.3
## Bodies the crash ray may step past (enemies, loose debris) before it gives up and calls it clear.
const CRASH_RAY_MAX_STEPS := 8

enum State {
	ORBIT,
	STOP,
	WINDUP,
	RECOVERY,
	CRASH,
}

signal tell_started(duration_s: float)
signal harpoon_thrown(harpoon: Node3D)
signal harpoon_parried(by: Node)
signal core_destroyed(source: Node)
signal crashed(landing_point: Vector3, hurt_enemies: bool)

## Optional explicit target node; if empty, the player is looked up.
@export var target_path: NodePath = NodePath("")
## Stops autonomous movement and attacks (staged proof shots and tests).
@export var ai_enabled: bool = true
## Seconds a Kite may be blocked from where it wants to be before it picks a new orbit point (#698).
@export_range(0.5, 10.0, 0.1) var kite_blocked_time_s: float = 2.5

## The harpoon currently in the air, if any.
var harpoon: Node3D

var _state: State = State.ORBIT
var _state_left: float = 0.0
var _state_time: float = 0.0
var _cooldown_left: float = 0.0
var _retry_left: float = 0.0
var _orbit_sign: float = 1.0
var _orbit_radius: float = 10.0
var _base_altitude: float = 9.0
var _bob_clock: float = 0.0
var _ceiling_y: float = INF
var _ceiling_check_left: float = 0.0
var _target: Node3D
var _fall_velocity: Vector3 = Vector3.ZERO
var _fall_time: float = 0.0
var _crash_hurts_enemies: bool = false
var _killer: Node
var _shadow: MeshInstance3D
var _last_wanted_altitude: float = 9.0
var _blocked_for: float = 0.0
var _blocked_anchor: Vector3 = Vector3.INF
var _blocked_picks: int = 0
var _goal_active: bool = false
var _goal: Vector3 = Vector3.ZERO
var _goal_is_fallback: bool = false
var _goal_radius: float = 10.0
var _goal_altitude: float = 9.0

@onready var _visual: VisualScript = %VisualRoot as VisualScript


func _ready() -> void:
	var tune := Tune.data
	max_health = tune.kite_health
	super._ready()
	add_to_group(GROUP_SCRAP_KITE)
	body_meshes = _visual.get_body_meshes()
	# Spread altitude, radius and direction across several Kites so they don't stack.
	var index: int = get_tree().get_nodes_in_group(GROUP_SCRAP_KITE).size() - 1
	var fraction: float = [0.5, 0.15, 0.85][index % 3]
	_orbit_sign = 1.0 if index % 2 == 0 else -1.0
	_base_altitude = lerpf(tune.kite_altitude_min_m + tune.kite_bob_m, tune.kite_altitude_max_m - tune.kite_bob_m, fraction)
	_orbit_radius = lerpf(_min_throw_radius(), tune.kite_orbit_max_m, [0.45, 0.15, 0.8][index % 3])
	_bob_clock = 0.7 * float(index)
	_cooldown_left = tune.kite_first_attack_delay_s + 0.8 * float(index % 3)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = _find_player()


func _exit_tree() -> void:
	super._exit_tree()
	if _shadow != null and is_instance_valid(_shadow):
		_shadow.queue_free()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _visual == null:
		return
	if is_dead:
		_visual.update_pose(delta, 0.0)
		return
	# Fly or glide by how fast it really moves (the animation follows the game, never the reverse).
	_visual.update_pose(delta, velocity.length() / maxf(0.1, Tune.data.kite_drift_speed))


func set_target(node: Node3D) -> void:
	_target = node


func get_state() -> State:
	return _state


## Height of the Kite above the player's feet (the floor the orbit is measured from).
func get_altitude_m() -> float:
	return global_position.y - _floor_y()


## The point the Kite is flying to after a block, or its own position when it is orbiting freely.
func get_orbit_goal() -> Vector3:
	return _goal if _goal_active else global_position


## True while the Kite flies to the clear spot above its spawn after three failed re-picks.
func is_goal_fallback() -> bool:
	return _goal_active and _goal_is_fallback


## Consecutive blocked re-picks made so far (0 once a goal is reached or the Kite moves freely).
func get_blocked_picks() -> int:
	return _blocked_picks


func get_visual() -> VisualScript:
	return _visual


## Starts the harpoon attack right now if a ranged token is free (also used by tests and proofs).
func start_harpoon() -> bool:
	if is_dead or is_staggered() or _state != State.ORBIT or not is_instance_valid(_target):
		return false
	if not request_attack_token(AttackTokenPoolScript.AttackKind.RANGED):
		return false
	var duration: float = Tune.data.kite_stop_s + Tune.data.kite_windup_s
	_enter(State.STOP, Tune.data.kite_stop_s)
	_visual.set_pose(VisualScript.Pose.SPREAD)
	tell_started.emit(duration)
	return true


func _override_damage_for(_amount: float, _is_weakpoint: bool) -> float:
	# Once the fall has started the Kite is already as good as dead; nothing more to take.
	return 0.0 if _state == State.CRASH else -1.0


## True while the fall from a lethal hit is under way: the death lands with the Kite.
func is_death_pending() -> bool:
	return not is_dead and _state == State.CRASH


## A lethal hit starts the fall instead of killing outright; death completes on landing.
func _should_defer_death_on_hit(amount: float, _source: Node, is_weakpoint: bool) -> bool:
	if is_dead or _state == State.CRASH or amount <= 0.0 or damageable == null:
		return false
	return damageable.damage_for(amount, is_weakpoint) >= health - 0.001


func _on_damaged(_amount: float, source: Node, is_weakpoint: bool) -> void:
	if _state != State.CRASH and health <= 0.0:
		_start_crash(source, is_weakpoint)
	elif _visual != null:
		_visual.play_hit_react()


func apply_stagger(duration_s: float = -1.0, extra_wp_mult: float = -1.0) -> void:
	if is_dead or _state == State.CRASH:
		return
	_cancel_attack()
	_enter(State.ORBIT, 0.0)
	super.apply_stagger(duration_s, extra_wp_mult)


func apply_knockback(impulse: Vector3, source: Node = null) -> void:
	if _state == State.CRASH:
		return
	super.apply_knockback(impulse, source)


func _integrate_motion(delta: float) -> void:
	if _state == State.CRASH:
		_tick_crash(delta)
		return
	var ai_velocity := Vector3.ZERO if is_staggered() else _compute_ai_velocity(delta)
	knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, KNOCKBACK_DECAY_MPS2 * delta)
	velocity = ai_velocity + knockback_velocity
	move_and_slide()


func _compute_ai_velocity(delta: float) -> Vector3:
	if not is_instance_valid(_target):
		_target = _find_player()
	if not ai_enabled or not is_instance_valid(_target):
		return Vector3.ZERO
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	_retry_left = maxf(0.0, _retry_left - delta)
	_bob_clock += delta
	_state_time += delta
	match _state:
		State.ORBIT:
			_update_blocked(delta)
			return _tick_orbit(delta)
		State.STOP, State.WINDUP:
			_face(_target.global_position, delta)
			_state_left -= delta
			# The throw clip's tell (stop + wind-up) is seeked to how far the tell has run.
			var stop_s: float = Tune.data.kite_stop_s
			var windup: float = maxf(0.001, Tune.data.kite_windup_s)
			var tell_done: float = _state_time if _state == State.STOP else stop_s + windup - _state_left
			_visual.set_tell_progress(tell_done / maxf(0.001, stop_s + windup))
			_tick_cue(stop_s + windup - tell_done)
			if _state_left <= 0.0:
				if _state == State.STOP:
					_enter(State.WINDUP, Tune.data.kite_windup_s)
				else:
					_throw()
			# Stop dead: brake hard so the core is an easy target while it winds up.
			return Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, Tune.data.kite_accel_mps2 * 3.0 * delta)
		State.RECOVERY:
			_state_left -= delta
			if _state_left <= 0.0:
				_finish_recovery()
			return Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, Tune.data.kite_accel_mps2 * delta)
	return Vector3.ZERO


## Lights the cyan once contact (throw plus flight) is `enemy_tell_committed_s` away. A long throw
## lights up later, on the harpoon itself (`kite_harpoon.gd`).
func _tick_cue(until_throw_s: float) -> void:
	if is_parry_tell_active():
		return
	var gap: float = _visual.get_muzzle().distance_to(_target.global_position + Vector3.UP * 1.2)
	var flight_s: float = gap / maxf(0.1, Tune.data.kite_harpoon_speed)
	if until_throw_s + flight_s <= Tune.data.enemy_tell_committed_s:
		_visual.set_harpoon_lit(true)
		start_parry_tell(INF)


func _tick_orbit(delta: float) -> Vector3:
	var tune := Tune.data
	var rel := global_position - _target.global_position
	rel.y = 0.0
	var dist: float = rel.length()
	var radial: Vector3 = rel / dist if dist > 0.01 else Vector3.BACK
	_face(_target.global_position, delta)

	if (
		_cooldown_left <= 0.0
		and _retry_left <= 0.0
		and dist >= tune.kite_orbit_min_m - THROW_RANGE_SLACK_M
		and dist <= tune.kite_orbit_max_m + THROW_RANGE_SLACK_M
	):
		if start_harpoon():
			return Vector3.ZERO
		_retry_left = RETRY_S

	if is_on_wall():
		_orbit_sign = -_orbit_sign
	var drift: float = tune.kite_drift_speed
	if _goal_active:
		return _goal_velocity(delta)
	var desired: Vector3 = radial.rotated(Vector3.UP, PI * 0.5 * _orbit_sign) * drift
	desired += radial * clampf((_orbit_radius - dist) * RADIAL_GAIN, -drift, drift)
	# Hard edges of the band: push back in whatever the orbit says.
	if dist < tune.kite_orbit_min_m:
		desired += radial * drift
	elif dist > tune.kite_orbit_max_m:
		desired -= radial * drift
	desired = desired.limit_length(drift * 1.5)
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(desired, tune.kite_accel_mps2 * delta)

	_last_wanted_altitude = _wanted_altitude(dist, delta)
	var wanted: float = _last_wanted_altitude + sin(_bob_clock * TAU / maxf(0.1, tune.kite_bob_period_s)) * tune.kite_bob_m
	var climb: float = clampf((wanted - get_altitude_m()) * CLIMB_GAIN, -CLIMB_MAX_MPS, CLIMB_MAX_MPS)
	return Vector3(flat.x, climb, flat.z)


## Where this Kite wants to be: its goal after a block, else the orbit ring at its current angle.
func _desired_point() -> Vector3:
	if _goal_active:
		return _goal
	var rel := global_position - _target.global_position
	rel.y = 0.0
	var radial: Vector3 = rel.normalized() if rel.length() > 0.01 else Vector3.BACK
	var point: Vector3 = _target.global_position + radial * _orbit_radius
	point.y = _floor_y() + _last_wanted_altitude
	return point


## No-progress rule (#698): blocked from its desired point for `kite_blocked_time_s` means pick a
## new orbit point (three times), then fall back to a clear spot above the spawn.
func _update_blocked(delta: float) -> void:
	var to_desired: Vector3 = _desired_point() - global_position
	var error: float = to_desired.length()
	if _goal_active and error <= GOAL_ARRIVE_M:
		_goal_active = false
		_goal_is_fallback = false
		_blocked_picks = 0
		_orbit_radius = _goal_radius
		_base_altitude = _goal_altitude
		_blocked_for = 0.0
		return
	# Blocked = away from the desired point and not getting anywhere: it has stayed within
	# BLOCKED_MOVE_M of where the timer started (so a Kite chasing a fast player never counts).
	if not is_finite(_blocked_anchor.x):
		_blocked_anchor = global_position
	var moved: bool = global_position.distance_to(_blocked_anchor) > BLOCKED_MOVE_M
	if error <= BLOCKED_ERROR_M or moved:
		_blocked_for = 0.0
		_blocked_anchor = global_position
		if not _goal_active:
			_blocked_picks = 0
		return
	_blocked_for += delta
	if _blocked_for >= kite_blocked_time_s - 0.0001:
		_blocked_for = 0.0
		_blocked_anchor = global_position
		_repick_orbit_point()


func _repick_orbit_point() -> void:
	var tune := Tune.data
	if _blocked_picks >= MAX_ORBIT_REPICKS:
		_goal = _fallback_point()
		_goal_is_fallback = true
		_goal_active = true
		_goal_radius = _min_throw_radius()
		_goal_altitude = clampf(_goal.y - _floor_y(), tune.kite_altitude_min_m, tune.kite_altitude_max_m)
		return
	var rel := global_position - _target.global_position
	rel.y = 0.0
	var radial: Vector3 = rel.normalized() if rel.length() > 0.01 else Vector3.BACK
	var angle: float = deg_to_rad(REPICK_ANGLES_DEG[_blocked_picks]) * _orbit_sign
	var fraction: float = REPICK_ALTITUDE_FRACTIONS[_blocked_picks]
	_goal_radius = lerpf(_min_throw_radius(), tune.kite_orbit_max_m, 0.5 if _blocked_picks != 1 else 0.2)
	_goal_altitude = lerpf(tune.kite_altitude_min_m + tune.kite_bob_m, tune.kite_altitude_max_m - tune.kite_bob_m, fraction)
	_goal = _target.global_position + radial.rotated(Vector3.UP, angle) * _goal_radius
	_goal.y = _floor_y() + _goal_altitude
	_goal_is_fallback = false
	_goal_active = true
	_blocked_picks += 1


## A spot straight above the spawn point, as high as the ceiling leaves room for.
func _fallback_point() -> Vector3:
	# spawn_position is captured on the first physics tick, after the spawner has placed the Kite.
	var spawn: Vector3 = spawn_position
	var top: float = spawn.y + FALLBACK_LIFT_M
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(spawn, spawn + Vector3.UP * FALLBACK_LIFT_M * 2.0)
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		top = minf(top, (hit.position as Vector3).y - Tune.data.kite_ceiling_margin_m)
	return Vector3(spawn.x, maxf(top, spawn.y), spawn.z)


func _goal_velocity(delta: float) -> Vector3:
	var tune := Tune.data
	var to_goal: Vector3 = _goal - global_position
	var flat_goal := Vector3(to_goal.x, 0.0, to_goal.z)
	var desired := Vector3.ZERO
	if flat_goal.length() > 0.2:
		desired = flat_goal.normalized() * tune.kite_drift_speed * 1.5
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(desired, tune.kite_accel_mps2 * delta)
	var climb: float = clampf(to_goal.y * CLIMB_GAIN, -CLIMB_MAX_MPS, CLIMB_MAX_MPS)
	return Vector3(flat.x, climb, flat.z)


## The height this Kite wants over the floor right now: its own band height, lowered while it wants
## to throw so it stays inside the camera's view, and always under any ceiling.
func _wanted_altitude(dist: float, delta: float) -> float:
	var tune := Tune.data
	var altitude: float = _base_altitude
	if _cooldown_left <= 0.0:
		var visible_cap: float = EYE_HEIGHT_M + dist / SCREEN_RATIO - SCREEN_SLACK_M
		altitude = minf(altitude, maxf(visible_cap, tune.kite_altitude_min_m))
	_ceiling_check_left -= delta
	if _ceiling_check_left <= 0.0:
		_ceiling_check_left = CEILING_CHECK_S
		_ceiling_y = _find_ceiling_y()
	if is_finite(_ceiling_y):
		altitude = minf(altitude, _ceiling_y - _floor_y() - tune.kite_ceiling_margin_m)
	return altitude


## Height of the first static ceiling over this spot, or INF in an open arena.
func _find_ceiling_y() -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# Start at the Kite itself (or the player's floor, if higher): a slab below the Kite is not a ceiling.
	var from := Vector3(global_position.x, maxf(_floor_y() + 0.5, global_position.y), global_position.z)
	var excluded: Array[RID] = [get_rid()]
	for _i: int in 4:
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * CEILING_RAY_M)
		query.exclude = excluded
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return INF
		var collider: Object = hit.collider
		if collider is CharacterBody3D:
			excluded.append((collider as CharacterBody3D).get_rid())
			from = hit.position
			continue
		return (hit.position as Vector3).y
	return INF


func _throw() -> void:
	var tune := Tune.data
	stop_parry_tell()
	_visual.set_harpoon_lit(false)
	_visual.set_harpoon_visible(false)
	_visual.set_pose(VisualScript.Pose.DROOP)
	var shot: Node3D = HarpoonScene.instantiate()
	(shot.get_node(^"Attack") as ParryableAttack).damage = tune.kite_harpoon_damage
	get_parent().add_child(shot)
	shot.call(&"fire", self, _visual.get_muzzle(), _target, tune.kite_harpoon_speed)
	var attack: ParryableAttack = shot.get_node(^"Attack") as ParryableAttack
	attack.parried.connect(_on_harpoon_parried)
	harpoon = shot
	_cooldown_left = tune.kite_attack_cooldown_s
	_enter(State.RECOVERY, tune.kite_recovery_s)
	harpoon_thrown.emit(shot)


func _finish_recovery() -> void:
	release_attack_token()
	_visual.set_pose(VisualScript.Pose.DRIFT)
	_visual.set_harpoon_visible(true)
	_visual.set_draw_back(0.0)
	_enter(State.ORBIT, 0.0)


func _on_harpoon_parried(by: Node) -> void:
	harpoon_parried.emit(by)


func _start_crash(source: Node, by_core: bool) -> void:
	_cancel_attack()
	_killer = source
	_crash_hurts_enemies = by_core
	# Fall straight down, keeping a little of the drift so it is predictable.
	_fall_velocity = Vector3(velocity.x * 0.25, 0.0, velocity.z * 0.25)
	_fall_time = 0.0
	_enter(State.CRASH, 0.0)
	if by_core:
		_visual.burst_core()
		_visual.set_pose(VisualScript.Pose.CRASH)
		core_destroyed.emit(source)
	else:
		_visual.set_pose(VisualScript.Pose.TUMBLE)
	_show_shadow()


func _tick_crash(delta: float) -> void:
	_fall_time += delta
	_fall_velocity.y -= Tune.data.kite_fall_gravity_mps2 * delta
	velocity = _fall_velocity
	move_and_slide()
	if is_on_floor() or _hit_floor_like() or _fall_time >= FALL_TIMEOUT_S:
		_land()
		return
	_update_shadow()


## True when this frame's slide touched something floor-like (normal pointing up); a wall or a
## ledge side does not count, so a falling Kite slides down it to the floor (#1582).
func _hit_floor_like() -> bool:
	for i: int in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y > FLOOR_CONTACT_MIN_NORMAL_Y:
			return true
	return false


func _land() -> void:
	var tune := Tune.data
	var impact: Vector3 = global_position
	_hide_shadow()
	var hurts: bool = _crash_hurts_enemies
	var wreck: SceneTreeTimer = get_tree().create_timer(tune.kite_wreck_s)
	_ensure_damageable()
	if damageable != null and damageable.has_method(&"force_kill"):
		damageable.call(&"force_kill", _killer, hurts)
	else:
		_die(_killer, hurts)
	if hurts:
		_spawn_burst(impact + Vector3.DOWN * 0.6, tune.kite_crash_radius_m)
		_crash_damage(impact + Vector3.DOWN * 0.6, impact + Vector3.UP * CRASH_RAY_LIFT_M)
	else:
		_spawn_burst(impact + Vector3.DOWN * 0.6, 1.0)
	wreck.timeout.connect(_free_wreck)
	crashed.emit(impact, hurts)


func _free_wreck() -> void:
	if is_instance_valid(self) and is_inside_tree():
		queue_free()


## Damages every enemy within the crash radius that the blast can reach from `ray_from` (just above
## the impact, so the floor the Kite lands on never blocks it). The player is never in an enemy group.
func _crash_damage(origin: Vector3, ray_from: Vector3 = origin) -> void:
	var tune := Tune.data
	var caught: Array[Node] = []
	for group: StringName in ENEMY_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			if node != self and node is Node3D and not caught.has(node) and not node.is_in_group(&"player"):
				caught.append(node)
	for node: Node in caught:
		var center: Vector3 = (node as Node3D).global_position + Vector3.UP
		if node is EnemyBase:
			center = (node as EnemyBase).get_hit_center()
		if center.distance_to(origin) > tune.kite_crash_radius_m or not node.has_method(&"apply_damage"):
			continue
		if _crash_blocked(ray_from, center):
			continue
		if node is EnemyBase:
			var away: Vector3 = (center - origin)
			away.y = maxf(away.y, 0.5)
			(node as EnemyBase).apply_knockback(away.normalized() * tune.kite_crash_force, self)
		_announce_indirect_hit(node, center, origin, tune.kite_crash_damage)
		node.call(&"apply_damage", tune.kite_crash_damage, self)


## Shows the damage number (#1571): `hit_landed` with what `amount` actually deals to `node`, sent
## before the damage lands, as `rage_burst.gd` `_hit` does. Not a weakpoint hit, so no Rage.
static func _announce_indirect_hit(node: Node, at: Vector3, from: Vector3, amount: float) -> void:
	var dealt: float = amount
	if node.has_method(&"damage_for"):
		dealt = float(node.call(&"damage_for", amount))
	if dealt > 0.0:
		var normal: Vector3 = from.direction_to(at) if not from.is_equal_approx(at) else Vector3.UP
		Events.hit_landed.emit(node, at, normal, dealt, false, false)


## True when level geometry (a StaticBody3D, CSG shape or GridMap) sits between the two points.
## Characters and loose rigid bodies never shield an enemy, so the ray steps past them (#1633).
func _crash_blocked(from: Vector3, to: Vector3) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var exclude: Array[RID] = [get_rid()]
	for _i: int in CRASH_RAY_MAX_STEPS:
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return false
		var collider: Object = hit.get("collider")
		# enemy weakpoint plates are StaticBody3D too, but an enemy never shields another
		if not collider is EnemyWeakpointHurtbox \
				and (collider is StaticBody3D or collider is CSGShape3D or collider is GridMap):
			return true
		exclude.append(hit["rid"] as RID)
	return false


func _spawn_burst(at: Vector3, radius: float) -> void:
	var burst: BurstScript = BurstScript.new()
	burst.radius_m = radius
	get_parent().add_child(burst)
	burst.global_position = at


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	_cancel_attack()


## Drops the tell, the ratchet and the ranged token.
func _cancel_attack() -> void:
	stop_parry_tell()
	if _visual != null:
		_visual.set_harpoon_lit(false)
		_visual.set_harpoon_visible(true)
		_visual.set_draw_back(0.0)
		if _state != State.CRASH:
			_visual.set_pose(VisualScript.Pose.DRIFT)
	if _state == State.STOP or _state == State.WINDUP:
		_cooldown_left = Tune.data.kite_attack_cooldown_s
	release_attack_token()


## Flat ink disc on the floor under the falling Kite, so the player can see where it will land.
func _show_shadow() -> void:
	if _shadow == null:
		_shadow = MeshInstance3D.new()
		_shadow.name = "CrashShadow"
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.02
		disc.radial_segments = 20
		disc.rings = 1
		_shadow.mesh = disc
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("#141012")
		_shadow.material_override = mat
		_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shadow.top_level = true
		add_child(_shadow)
	_shadow.visible = true
	_update_shadow()


func _update_shadow() -> void:
	if _shadow == null or not _shadow.visible:
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 60.0)
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	var floor_point: Vector3 = hit.position if not hit.is_empty() else Vector3(global_position.x, _floor_y(), global_position.z)
	_shadow.global_position = floor_point + Vector3.UP * 0.03
	var height: float = maxf(global_position.y - floor_point.y, 0.0)
	var scale_xz: float = clampf(1.0 - height / 14.0, 0.25, 1.0) * 1.1
	_shadow.scale = Vector3(scale_xz, 1.0, scale_xz)


func _hide_shadow() -> void:
	if _shadow != null:
		_shadow.visible = false


func _min_throw_radius() -> float:
	var tune := Tune.data
	var needed: float = SCREEN_RATIO * (tune.kite_altitude_min_m - EYE_HEIGHT_M) + SCREEN_SLACK_M
	return clampf(needed, tune.kite_orbit_min_m, tune.kite_orbit_max_m)


func _floor_y() -> float:
	return _target.global_position.y if is_instance_valid(_target) else 0.0


func _enter(state: State, duration: float) -> void:
	_state = state
	_state_left = duration
	_state_time = 0.0
	_blocked_for = 0.0
	_blocked_anchor = Vector3.INF


func _face(point: Vector3, delta: float) -> void:
	var dir: Vector3 = point - global_position
	if Vector2(dir.x, dir.z).length_squared() < 0.001:
		return
	var diff: float = wrapf(atan2(-dir.x, -dir.z) - rotation.y, -PI, PI)
	var step: float = TURN_SPEED_RAD * delta
	rotation.y = wrapf(rotation.y + clampf(diff, -step, step), -PI, PI)


func _find_player() -> Node3D:
	var by_group := get_tree().get_first_node_in_group(&"player") as Node3D
	if by_group != null:
		return by_group
	var scene: Node = get_tree().current_scene
	return scene.find_child("Player", true, false) as Node3D if scene != null else null


func _on_stagger_ended() -> void:
	if not is_dead and _state != State.CRASH:
		_enter(State.ORBIT, 0.0)
