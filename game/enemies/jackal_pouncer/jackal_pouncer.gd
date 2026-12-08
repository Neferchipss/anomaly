class_name JackalPouncer
extends EnemyBase
## Jackal Pouncer (fodder B, council D-001): circles at 8-12 m, crouches with a rising whistle and
## cyan tell, then leaps at where the player is. The two back pressure bottles are the weakpoint;
## hit one while it crouches or flies and it corkscrews away and explodes, hurting enemies only.

const VisualScript := preload("res://enemies/jackal_pouncer/jackal_pouncer_visual.gd")
const BurstScript := preload("res://enemies/jackal_pouncer/pouncer_burst.gd")
const WhistleScript := preload("res://enemies/jackal_pouncer/pouncer_whistle.gd")
const MeleeTokenPoolScript := preload("res://enemies/base/melee_token_pool.gd")
const ParryableAttackScript := preload("res://combat/parryable_attack.gd")

const GROUP_JACKAL_POUNCER := &"jackal_pouncer"
## `JackalClaw` predates `EnemyBase` and sits in its own group; blasts must reach both.
const ENEMY_GROUPS: Array[StringName] = [&"enemy", &"enemies"]
const RADIAL_GAIN := 2.0
## How far outside the orbit band a leap may still start.
const LEAP_RANGE_SLACK_M := 1.0
const LAND_CHECK_DELAY_S := 0.2

enum State {
	ORBIT,
	CROUCH,
	LEAP,
	RECOVERY,
	CORKSCREW,
}

signal tell_started(duration_s: float)
signal leap_started(landing_point: Vector3)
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
	stagger_ended.connect(_on_stagger_ended)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = _find_player()


func _exit_tree() -> void:
	MeleeTokenPoolScript.release_token(self)
	super._exit_tree()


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
	start_parry_tell(INF)
	_visual.set_crouch(true)
	_whistle.play_rising(duration)
	tell_started.emit(duration)
	return true


func damage_for(amount: float, is_weakpoint: bool = false) -> float:
	if _state == State.CORKSCREW:
		return 0.0
	return super.damage_for(amount, is_weakpoint)


func apply_damage(
	amount: float,
	source: Node = null,
	is_weakpoint: bool = false,
	hit_point: Vector3 = Vector3.INF,
	hit_normal: Vector3 = Vector3.UP,
	is_rage_shot: bool = false,
	emit_hit_event: bool = true,
) -> float:
	if not (is_weakpoint and amount > 0.0 and is_bottle_volatile()):
		return super.apply_damage(amount, source, is_weakpoint, hit_point, hit_normal, is_rage_shot, emit_hit_event)
	# A volatile bottle is lethal whatever the damage; the death itself waits for the explosion.
	var dealt: float = health
	var point: Vector3 = hit_point if hit_point.is_finite() else get_hit_center()
	if emit_hit_event:
		Events.hit_landed.emit(self, point, hit_normal, dealt, true, is_rage_shot)
	health = 0.0
	_burst_source = source
	_start_corkscrew()
	trigger_weakpoint_flash()
	damaged.emit(dealt, source, true)
	health_changed.emit(health, get_effective_max_health())
	return dealt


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
	velocity = _leap_velocity
	move_and_slide()
	_leap_velocity.y -= half_fall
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
	var desired: Vector3 = radial.rotated(Vector3.UP, PI * 0.5 * _orbit_sign) * tune.pouncer_orbit_speed
	desired += radial * clampf((_orbit_radius - dist) * RADIAL_GAIN, -tune.pouncer_run_speed, tune.pouncer_run_speed)
	desired += _separation() * tune.pouncer_orbit_speed
	desired = desired.limit_length(tune.pouncer_run_speed)
	desired = _follow_navmesh(desired)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	return flat.move_toward(desired, tune.pouncer_accel_mps2 * delta)


func _separation() -> Vector3:
	var radius: float = Tune.data.pouncer_separation_radius_m
	var push := Vector3.ZERO
	for node: Node in get_tree().get_nodes_in_group(GROUP_JACKAL_POUNCER):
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
	if not nav_map.is_valid() or NavigationServer3D.map_get_regions(nav_map).is_empty():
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
	var landing: Vector3 = _target.global_position
	_leap_velocity = (landing - global_position) / flight
	_leap_velocity.y += 0.5 * tune.pouncer_leap_gravity_mps2 * flight
	knockback_velocity = Vector3.ZERO
	_leap_has_hit = false
	parryable = true
	if leap_attack != null:
		leap_attack.damage = tune.pouncer_leap_damage
		leap_attack.arm()
	_enter(State.LEAP, flight)
	_visual.set_crouch(false)
	_visual.set_leaping(true)
	leap_started.emit(landing)


func _try_leap_hit() -> void:
	if _leap_has_hit or not is_instance_valid(_target) or not _target.has_method(&"apply_damage"):
		return
	var to_target: Vector3 = _target.global_position - global_position
	if Vector2(to_target.x, to_target.z).length() > Tune.data.pouncer_hit_reach_m or absf(to_target.y) > 2.0:
		return
	_leap_has_hit = true
	if leap_attack != null:
		leap_attack.damage = Tune.data.pouncer_leap_damage
		leap_attack.strike(_target)
	else:
		_target.call(&"apply_damage", Tune.data.pouncer_leap_damage, self)
		leap_struck.emit(true)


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
	_die(_burst_source, true, true)

	var burst: BurstScript = BurstScript.new()
	burst.radius_m = tune.pouncer_explosion_radius_m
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
		if center.distance_to(origin) <= tune.pouncer_explosion_radius_m and node.has_method(&"apply_damage"):
			node.call(&"apply_damage", tune.pouncer_explosion_damage, self)
	exploded.emit(origin)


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
	MeleeTokenPoolScript.release_token(self)


## D-001 caps melee attackers at 2. Claws count in `MeleeTokenPool`, `EnemyBase` enemies in
## `AttackTokenPool`, so a Pouncer needs a slot in both until the two pools are merged.
func _claim_token() -> bool:
	if not request_attack_token(AttackTokenPool.AttackKind.MELEE):
		return false
	if not MeleeTokenPoolScript.request_token(self):
		release_attack_token()
		return false
	return true


func _die(source: Node, by_weakpoint: bool, emit_global_kill: bool) -> void:
	if is_dead:
		return
	_cancel_attack()
	super._die(source, by_weakpoint, emit_global_kill)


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
	var by_group := get_tree().get_first_node_in_group(&"player") as Node3D
	if by_group != null:
		return by_group
	var scene: Node = get_tree().current_scene
	return scene.find_child("Player", true, false) as Node3D if scene != null else null


func _on_stagger_ended() -> void:
	_enter(State.RECOVERY, 0.0)


func _on_leap_parried(by: Node) -> void:
	knockback_velocity = Vector3(-_leap_velocity.x * 0.25, 2.0, -_leap_velocity.z * 0.25)
	parried.emit(by, Tune.data.parry_stagger_s)


func _on_leap_landed(_hit_target: Node) -> void:
	leap_struck.emit(true)
