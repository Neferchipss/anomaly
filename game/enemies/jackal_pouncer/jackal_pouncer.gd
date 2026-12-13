class_name JackalPouncer
extends EnemyBase
## Jackal Pouncer (fodder B, council D-001): circles at 8-12 m, crouches with a rising whistle and
## cyan tell, then leaps at where the player is. The two back pressure bottles are the weakpoint;
## hit one while it crouches or flies and it corkscrews away and explodes, hurting enemies only.

const VisualScript := preload("res://enemies/jackal_pouncer/jackal_pouncer_visual.gd")
const BurstScript := preload("res://enemies/jackal_pouncer/pouncer_burst.gd")
const WhistleScript := preload("res://enemies/jackal_pouncer/pouncer_whistle.gd")
const ParryableAttackScript := preload("res://combat/parryable_attack.gd")

const GROUP_JACKAL_POUNCER := &"jackal_pouncer"
## Check both `enemy` (shared `EnemyBase`) and `enemies` for friendly-fire blast reach.
const ENEMY_GROUPS: Array[StringName] = [&"enemy", &"enemies"]
const RADIAL_GAIN := 2.0
## How far outside the orbit band a leap may still start.
const LEAP_RANGE_SLACK_M := 1.0
const LAND_CHECK_DELAY_S := 0.2
## The leap is checked for walls along a line this high above the Pouncer and the target (#1658).
const MELEE_LINE_HEIGHT_M := 1.0

enum State {
	ORBIT,
	CROUCH,
	LEAP,
	RECOVERY,
	CORKSCREW,
}

signal tell_started(duration_s: float)
signal leap_started(landing_point: Vector3)
## The thwip and parry chime cue, `chime_lead_s` before the predicted contact; the parry window is armed too.
signal parry_chime(contact_in_s: float)
signal leap_struck(hit_target: bool)
signal landed()
signal parried(parrier: Node, stagger_s: float)
signal bottle_burst(weakpoint_id: StringName)
signal exploded(origin: Vector3)

## Optional explicit target node; if empty, the player is looked up.
@export var target_path: NodePath = NodePath("")
## Stops autonomous movement and attacks (staged proof shots and tests).
@export var ai_enabled: bool = true

## True while the leap is in the air; paired with `leap_attack` (contract `parryable`, #148).
var parryable: bool = false
## Contract `parryable` melee attack node armed on crouch and struck on leap contact.
var leap_attack: ParryableAttackScript

var _state: State = State.ORBIT
var _state_left: float = 0.0
var _state_time: float = 0.0
var _cooldown_left: float = 0.0
var _orbit_sign: float = 1.0
var _orbit_radius: float = 10.0
var _leap_velocity: Vector3 = Vector3.ZERO
var _leap_has_hit: bool = false
var _leap_flat_dir: Vector3 = Vector3.FORWARD
var _leap_flight_s: float = 0.75
var _predicted_contact_s: float = 0.0
var _chime_at_s: float = 0.0
var _chime_sent: bool = true
## Largest sideways speed the air homing has added so far this leap (m/s); tests read it.
var _max_homing_mps: float = 0.0
var _burst_source: Node
var _target: Node3D

@onready var _visual: VisualScript = %VisualRoot as VisualScript
@onready var _nav_agent: NavigationAgent3D = %NavAgent
@onready var _whistle: WhistleScript = %Whistle as WhistleScript


func _ready() -> void:
	var tune := Tune.data
	max_health = tune.pouncer_health
	super._ready()
	add_to_group(GROUP_JACKAL_POUNCER)
	EnemyBase.invalidate_group_cache()
	body_meshes = _visual.get_body_meshes()
	# Spread direction and radius across a pack so they don't circle in a clump.
	var index: int = get_tree().get_nodes_in_group(GROUP_JACKAL_POUNCER).size() - 1
	_orbit_sign = 1.0 if index % 2 == 0 else -1.0
	_orbit_radius = lerpf(tune.pouncer_orbit_min_m, tune.pouncer_orbit_max_m, [0.5, 0.25, 0.75][index % 3])
	_cooldown_left = tune.pouncer_first_attack_delay_s + 0.5 * float(index % 3)
	leap_attack = ParryableAttackScript.new()
	leap_attack.name = "LeapAttack"
	leap_attack.kind = ParryableAttackScript.Kind.MELEE
	leap_attack.damage = tune.pouncer_leap_damage
	leap_attack.attacker = self
	leap_attack.parried.connect(_on_leap_parried)
	leap_attack.landed.connect(_on_leap_landed)
	add_child(leap_attack)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = _find_player()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _visual == null or is_dead:
		return
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	_visual.update_pose(delta, flat_speed / maxf(0.1, Tune.data.pouncer_run_speed))


func set_target(node: Node3D) -> void:
	_target = node


func get_state() -> State:
	return _state


func is_parryable() -> bool:
	return parryable and leap_attack != null and leap_attack.is_live() and not is_dead


## Interrupts the leap: `parry_stagger_s` (1.5 s) stagger with the extra weakpoint multiplier.
func try_parry(parrier: Node = null) -> bool:
	if not is_parryable():
		return false
	apply_stagger(Tune.data.parry_stagger_s, Tune.data.parry_weakpoint_mult)
	# Bounce off the parry and drop.
	knockback_velocity = Vector3(-_leap_velocity.x * 0.25, 2.0, -_leap_velocity.z * 0.25)
	parried.emit(parrier, Tune.data.parry_stagger_s)
	return true


## True while a bottle hit bursts the bottle instead of only dealing damage.
func is_bottle_volatile() -> bool:
	return not is_dead and (_state == State.CROUCH or _state == State.LEAP)


## Crouches right now if a melee token is free (also used by tests and proof scenes).
func start_crouch() -> bool:
	if is_dead or is_staggered() or _state == State.CORKSCREW:
		return false
	if not _claim_token():
		return false
	var duration: float = Tune.data.pouncer_tell_s
	_enter(State.CROUCH, duration)
	if leap_attack != null:
		leap_attack.damage = Tune.data.pouncer_leap_damage
		leap_attack.arm()
	_visual.set_crouch(true)
	_whistle.play_rising(duration)
	tell_started.emit(duration)
	return true


func _override_damage_for(amount: float, is_weakpoint: bool) -> float:
	if _state == State.CORKSCREW:
		return 0.0
	if is_weakpoint and amount > 0.0 and is_bottle_volatile():
		return health
	return -1.0


func _should_defer_death_on_hit(amount: float, _source: Node, is_weakpoint: bool) -> bool:
	return is_weakpoint and amount > 0.0 and is_bottle_volatile()


## True while a burst bottle corkscrews the Pouncer toward its blast: the death lands then.
func is_death_pending() -> bool:
	return not is_dead and _state == State.CORKSCREW


func _on_damaged(_amount: float, source: Node, is_weakpoint: bool) -> void:
	if is_weakpoint and is_bottle_volatile():
		_burst_source = source
		_start_corkscrew()


func apply_stagger(duration_s: float = -1.0, extra_wp_mult: float = -1.0) -> void:
	if is_dead or _state == State.CORKSCREW:
		return
	_cancel_attack()
	_enter(State.RECOVERY, 0.0)
	super.apply_stagger(duration_s, extra_wp_mult)


## A blast knocks a Pouncer out of its leap.
func apply_knockback(impulse: Vector3, source: Node = null) -> void:
	if _state == State.CORKSCREW:
		return
	if _state == State.LEAP and impulse.length_squared() > 0.0:
		knockback_velocity = _leap_velocity
		_cancel_attack()
		_enter(State.RECOVERY, Tune.data.pouncer_recovery_s)
	super.apply_knockback(impulse, source)


func _notify_weakpoint_hit(wp_id: StringName, amount: float, source: Node) -> void:
	super._notify_weakpoint_hit(wp_id, amount, source)
	if _state == State.CORKSCREW:
		_visual.burst_bottle(wp_id)
		bottle_burst.emit(wp_id)


func _integrate_motion(delta: float) -> void:
	if is_staggered() or (_state != State.LEAP and _state != State.CORKSCREW):
		super._integrate_motion(delta)
		return
	_state_time += delta
	if _state == State.CORKSCREW:
		velocity = _leap_velocity
		move_and_slide()
		_state_left -= delta
		if _state_left <= 0.0:
			_explode()
		return
	# Leap: our own ballistic arc, half the gravity either side of the move so it lands on the mark.
	var half_fall: float = Tune.data.pouncer_leap_gravity_mps2 * delta * 0.5
	_leap_velocity.y -= half_fall
	_steer_in_air()
	velocity = _leap_velocity
	move_and_slide()
	_leap_velocity.y -= half_fall
	if not _chime_sent and _state_time >= _chime_at_s:
		_send_chime()
	_try_leap_hit()
	var touched_down: bool = _state_time >= LAND_CHECK_DELAY_S and is_on_floor()
	if touched_down or _state_time >= Tune.data.pouncer_leap_s * 2.0:
		_land()


func _compute_ai_velocity(delta: float) -> Vector3:
	if not is_instance_valid(_target):
		_target = _find_player()
	if not ai_enabled or not is_instance_valid(_target):
		return Vector3.ZERO
	var tune := Tune.data
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	match _state:
		State.ORBIT:
			return _tick_orbit(delta)
		State.CROUCH:
			_face(_target.global_position, delta)
			_state_left -= delta
			_visual.set_crouch(true, 1.0 - clampf(_state_left / maxf(0.001, tune.pouncer_tell_s), 0.0, 1.0))
			# Cyan starts `enemy_tell_committed_s` before contact; the crouch before it is extra.
			if not is_parry_tell_active() \
					and _state_left + _contact_in_leap_s(_predicted_landing()) <= tune.enemy_tell_committed_s:
				start_parry_tell(INF)
			if _state_left <= 0.0:
				_start_leap()
		State.RECOVERY:
			_state_left -= delta
			if _state_left <= 0.0 and is_on_floor():
				_enter(State.ORBIT, 0.0)
	return Vector3.ZERO


func _tick_orbit(delta: float) -> Vector3:
	var tune := Tune.data
	var rel := global_position - _target.global_position
	rel.y = 0.0
	var dist: float = rel.length()
	var radial: Vector3 = rel / dist if dist > 0.01 else Vector3.BACK
	_face(_target.global_position, delta)

	if (
		_cooldown_left <= 0.0
		and is_on_floor()
		and dist >= tune.pouncer_orbit_min_m - LEAP_RANGE_SLACK_M
		and dist <= tune.pouncer_orbit_max_m + LEAP_RANGE_SLACK_M
		and start_crouch()
	):
		return Vector3.ZERO

	if is_on_wall():
		_orbit_sign = -_orbit_sign
	var desired: Vector3
	var pool: AttackTokenPool = get_attack_token_pool()
	if pool != null and dist > tune.pouncer_orbit_max_m + 1.0:
		# Still closing in (#699): head for this Pouncer's flank slot at its own orbit radius.
		var point: Vector3 = pool.get_approach_point(self, _target, AttackTokenPool.SlotRole.FLANK, _orbit_radius)
		var to_point: Vector3 = point - global_position
		to_point.y = 0.0
		desired = to_point.normalized() * tune.pouncer_run_speed if to_point.length_squared() > 0.01 else Vector3.ZERO
		desired += _separation() * tune.pouncer_orbit_speed
		desired = _follow_navmesh(desired.limit_length(tune.pouncer_run_speed))
		var approach_flat := Vector3(velocity.x, 0.0, velocity.z)
		return approach_flat.move_toward(desired, tune.pouncer_accel_mps2 * delta)
	desired = radial.rotated(Vector3.UP, PI * 0.5 * _orbit_sign) * tune.pouncer_orbit_speed
	desired += radial * clampf((_orbit_radius - dist) * RADIAL_GAIN, -tune.pouncer_run_speed, tune.pouncer_run_speed)
	desired += _separation() * tune.pouncer_orbit_speed
	desired = desired.limit_length(tune.pouncer_run_speed)
	desired = _follow_navmesh(desired)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	return flat.move_toward(desired, tune.pouncer_accel_mps2 * delta)


func _separation() -> Vector3:
	var radius: float = Tune.data.pouncer_separation_radius_m
	var push := Vector3.ZERO
	for node: Node in EnemyBase.get_group_cached(get_tree(), GROUP_JACKAL_POUNCER):
		var mate := node as JackalPouncer
		if mate == null or mate == self or mate.is_dead:
			continue
		var diff: Vector3 = global_position - mate.global_position
		diff.y = 0.0
		var d: float = diff.length()
		if d < radius and d > 0.001:
			push += diff / d * ((radius - d) / radius)
	return push


## Bends the wanted velocity around level geometry; unbaked arenas steer directly.
func _follow_navmesh(desired: Vector3) -> Vector3:
	var nav_map: RID = _nav_agent.get_navigation_map()
	if not EnemyBase.nav_map_has_regions(nav_map):
		return desired
	_nav_agent.target_position = global_position + desired * 0.5
	if _nav_agent.is_navigation_finished():
		return desired
	var step: Vector3 = _nav_agent.get_next_path_position() - global_position
	step.y = 0.0
	return step.normalized() * desired.length() if step.length_squared() > 0.001 else desired


func _start_leap() -> void:
	var tune := Tune.data
	var flight: float = maxf(0.05, tune.pouncer_leap_s)
	var landing: Vector3 = _predicted_landing()
	_leap_velocity = (landing - global_position) / flight
	_leap_velocity.y += 0.5 * tune.pouncer_leap_gravity_mps2 * flight
	knockback_velocity = Vector3.ZERO
	_leap_has_hit = false
	_leap_flight_s = flight
	var flat := Vector3(_leap_velocity.x, 0.0, _leap_velocity.z)
	_leap_flat_dir = flat.normalized() if flat.length_squared() > 0.0001 else -global_basis.z
	_max_homing_mps = 0.0
	_predicted_contact_s = _contact_in_leap_s(landing)
	_chime_at_s = maxf(0.0, _predicted_contact_s - tune.pouncer_chime_lead_s)
	_chime_sent = false
	parryable = true
	if leap_attack != null:
		leap_attack.damage = tune.pouncer_leap_damage
		leap_attack.arm()
	_enter(State.LEAP, flight)
	if not is_parry_tell_active():
		start_parry_tell(INF) # a crouch too short to have lit it
	_visual.set_crouch(false)
	_visual.set_leaping(true)
	leap_started.emit(landing)


## Where a leap would land now: on the player, leading a moving one part of the way along where they
## are headed during the flight.
func _predicted_landing() -> Vector3:
	var lead_s: float = Tune.data.pouncer_lead_factor * maxf(0.05, Tune.data.pouncer_leap_s)
	return _target.global_position + _target_flat_velocity() * lead_s


## Seconds into a leap to `landing` at which it reaches the player: the flat distance, less the hit
## reach, flown at the leap's flat speed.
func _contact_in_leap_s(landing: Vector3) -> float:
	var flight: float = maxf(0.05, Tune.data.pouncer_leap_s)
	var gap: float = Vector2(landing.x - global_position.x, landing.z - global_position.z).length()
	return clampf((gap - Tune.data.pouncer_hit_reach_m) / maxf(0.1, gap / flight), 0.0, flight)


## Flat velocity of the target, 0 for anything that isn't moving by itself.
func _target_flat_velocity() -> Vector3:
	if not is_instance_valid(_target):
		return Vector3.ZERO
	var v: Variant = _target.get(&"velocity")
	if v is Vector3:
		return Vector3((v as Vector3).x, 0.0, (v as Vector3).z)
	return Vector3.ZERO


## Early in the flight the leap bends sideways toward where the target is heading, at most
## `pouncer_homing_mps` (it never speeds up or slows down along the line of the leap).
func _steer_in_air() -> void:
	var tune := Tune.data
	var remaining: float = _leap_flight_s - _state_time
	if tune.pouncer_homing_mps <= 0.0 or _state_time > _leap_flight_s * tune.pouncer_homing_frac or remaining < 0.1:
		return
	if not is_instance_valid(_target):
		return
	var aim: Vector3 = _target.global_position + _target_flat_velocity() * (tune.pouncer_lead_factor * remaining)
	var needed: Vector3 = (aim - global_position) / remaining
	var side: Vector3 = _leap_flat_dir.cross(Vector3.UP)
	var base_side: float = _leap_velocity.dot(side)
	# The sideways part of `_leap_velocity` (relative to the take-off heading) is capped at the homing speed.
	var want: float = clampf(needed.dot(side), -tune.pouncer_homing_mps, tune.pouncer_homing_mps)
	_leap_velocity += side * (want - base_side)
	_max_homing_mps = maxf(_max_homing_mps, absf(_leap_velocity.dot(side)))


func _send_chime() -> void:
	_chime_sent = true
	if leap_attack != null:
		leap_attack.arm()
	parryable = true
	_whistle.play_chime()
	for tell in get_parry_tells():
		tell.start_crescendo()
	parry_chime.emit(_predicted_contact_s - _state_time)


## Seconds into the flight at which contact is predicted (0 outside a leap).
func get_predicted_contact_s() -> float:
	return _predicted_contact_s if _state == State.LEAP else 0.0


## Largest sideways homing speed used in the current/last leap (m/s).
func get_max_homing_mps() -> float:
	return _max_homing_mps


func _try_leap_hit() -> void:
	if _leap_has_hit or not is_instance_valid(_target) or not _target.has_method(&"apply_damage"):
		return
	var to_target: Vector3 = _target.global_position - global_position
	if Vector2(to_target.x, to_target.z).length() > Tune.data.pouncer_hit_reach_m or absf(to_target.y) > 2.0:
		return
	# Blocked: no hit yet, so the leap can still land on you once you are in the open.
	if _leap_blocked_by_wall():
		return
	_leap_has_hit = true
	if leap_attack != null:
		leap_attack.damage = Tune.data.pouncer_leap_damage
		leap_attack.strike(_target)
	else:
		_target.call(&"apply_damage", Tune.data.pouncer_leap_damage, self)
		leap_struck.emit(true)


## True when level geometry (a StaticBody3D, CSG or GridMap wall) sits between this Pouncer and the
## target, cast 1 m up at both ends. Characters, hurtboxes and other moving bodies never block (#1658).
func _leap_blocked_by_wall() -> bool:
	if not is_inside_tree() or not is_instance_valid(_target):
		return false
	var up := Vector3.UP * MELEE_LINE_HEIGHT_M
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	if _target is CollisionObject3D:
		exclude.append((_target as CollisionObject3D).get_rid())
	for _i: int in 8:
		var query := PhysicsRayQueryParameters3D.create(global_position + up, _target.global_position + up, 0xFFFFFFFF, exclude)
		var result: Dictionary = space.intersect_ray(query)
		if result.is_empty():
			return false
		var collider: Object = result.get("collider")
		if collider is StaticBody3D or collider is CSGShape3D or collider is GridMap:
			return true
		exclude.append(result.get("rid") as RID)
	return false


func _land() -> void:
	if not _leap_has_hit:
		leap_struck.emit(false)
	_cancel_attack()
	_enter(State.RECOVERY, Tune.data.pouncer_recovery_s)
	landed.emit()


func _start_corkscrew() -> void:
	var away := Vector3.BACK
	if is_instance_valid(_target):
		away = global_position - _target.global_position
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.001 else Vector3.BACK
	_cancel_attack()
	var speed: float = Tune.data.pouncer_corkscrew_speed
	_leap_velocity = away * speed + Vector3.UP * speed * 0.6
	_enter(State.CORKSCREW, Tune.data.pouncer_corkscrew_s)
	_visual.set_corkscrew()


func _explode() -> void:
	if is_dead:
		return
	var tune := Tune.data
	var origin: Vector3 = get_hit_center()
	_visual.visible = false
	_ensure_damageable()
	if damageable != null and damageable.has_method(&"force_kill"):
		damageable.call(&"force_kill", _burst_source, true)
	else:
		_die(_burst_source, true)

	var burst: BurstScript = BurstScript.new()
	burst.radius_m = tune.pouncer_explosion_radius_m
	burst.bottle_flight_s = 0.4
	get_parent().add_child(burst)
	burst.global_position = origin

	var caught: Array[Node] = []
	for group: StringName in ENEMY_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			if node != self and node is Node3D and not caught.has(node):
				caught.append(node)
	# Push first: enemies the blast kills stop listening.
	Events.explosion.emit(origin, tune.pouncer_explosion_radius_m, tune.pouncer_explosion_force, self)
	for node: Node in caught:
		var center: Vector3 = (node as Node3D).global_position + Vector3.UP
		if node is EnemyBase:
			center = (node as EnemyBase).get_hit_center()
		if center.distance_to(origin) <= tune.pouncer_explosion_radius_m and node.has_method(&"apply_damage") \
				and _blast_reaches(origin, node as Node3D, center):
			_announce_indirect_hit(node, center, origin, tune.pouncer_explosion_damage)
			node.call(&"apply_damage", tune.pouncer_explosion_damage, self)
	exploded.emit(origin)


## Shows the damage number (#1571): `hit_landed` with what `amount` actually deals to `node`, sent
## before the damage lands, as `rage_burst.gd` `_hit` does. Not a weakpoint hit, so no Rage.
static func _announce_indirect_hit(node: Node, at: Vector3, from: Vector3, amount: float) -> void:
	var dealt: float = amount
	if node.has_method(&"damage_for"):
		dealt = float(node.call(&"damage_for", amount))
	if dealt > 0.0:
		var normal: Vector3 = from.direction_to(at) if not from.is_equal_approx(at) else Vector3.UP
		Events.hit_landed.emit(node, at, normal, dealt, false, false)


## "No hits through walls" (DESIGN.md, Decided 2026-12-11; #1628): the blast reaches an enemy when a
## ray from the blast to its hit centre, or failing that to 0.25 m above its feet, meets no level
## geometry. Only `StaticBody3D`, `CSGShape3D` and `GridMap` block; enemies and everything else don't.
func _blast_reaches(origin: Vector3, node: Node3D, center: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return true
	if not _wall_between(space, origin, center):
		return true
	return not _wall_between(space, origin, node.global_position + Vector3.UP * 0.25)


func _wall_between(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var exclude: Array[RID] = []
	# Step past anything that isn't level geometry; a handful of bodies is the most a blast meets.
	for _i: int in 16:
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return false
		var collider: Object = hit.get("collider")
		# enemy weakpoint plates are StaticBody3D too, but an enemy never shields another
		if not collider is EnemyWeakpointHurtbox \
				and (collider is StaticBody3D or collider is CSGShape3D or collider is GridMap):
			return true
		exclude.append(hit.get("rid"))
	return false


## Drops the tell, the whistle, the parry window and the melee token.
func _cancel_attack() -> void:
	if _state == State.CROUCH or _state == State.LEAP:
		_cooldown_left = Tune.data.pouncer_attack_cooldown_s
	parryable = false
	if leap_attack != null:
		leap_attack.disarm()
	stop_parry_tell()
	_whistle.stop()
	_visual.set_crouch(false)
	_visual.set_leaping(false)
	release_attack_token()


## D-001 caps simultaneous melee attackers at 2 via the shared `AttackTokenPool`.
func _claim_token() -> bool:
	return request_attack_token(AttackTokenPoolScript.AttackKind.MELEE)


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	_cancel_attack()


func _enter(state: State, duration: float) -> void:
	_state = state
	_state_left = duration
	_state_time = 0.0


func _face(point: Vector3, delta: float) -> void:
	var dir: Vector3 = point - global_position
	if Vector2(dir.x, dir.z).length_squared() < 0.001:
		return
	var diff: float = wrapf(atan2(-dir.x, -dir.z) - rotation.y, -PI, PI)
	var step: float = Tune.data.pouncer_turn_speed_rad * delta
	rotation.y = wrapf(rotation.y + clampf(diff, -step, step), -PI, PI)


func _find_player() -> Node3D:
	return EnemyBase.find_player_cached(get_tree())


func _on_stagger_ended() -> void:
	if not is_dead and _state != State.CORKSCREW:
		_enter(State.RECOVERY, 0.0)


func _on_leap_parried(by: Node) -> void:
	knockback_velocity = Vector3(-_leap_velocity.x * 0.25, 2.0, -_leap_velocity.z * 0.25)
	parried.emit(by, Tune.data.parry_stagger_s)


func _on_leap_landed(_hit_target: Node) -> void:
	leap_struck.emit(true)
