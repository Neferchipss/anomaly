class_name Brute
extends "res://enemies/base/enemy_base.gd"
## Brute part 1 (D-001 heavy anchor): a ~900 HP centaur gunner that chases the player (#2253).
## It opens with a Charge and keeps charging; between charges it walks in while its gatling works: ~1 s white-hot spin-up
## (glow + rising whine, NOT cyan: it can't be parried), then a horizontal sweep of fire.
## The gatling uses the ranged attack token and never starts off-screen.
## The amber shoulder feed drum (x2.5 weakpoint) breaks for good after
## `Tune.data.brute_drum_break_damage` weakpoint damage: the gatling never fires again and the
## stump stays a x2.5 weakpoint. `drum_broken` is emitted so part 2 can hook the Charge onto it.
## Part 2 (#395, #2253): the Brute CHARGES from the start (lowered-head wind-up, then a straight
## run at where the player was; a wall or pier stops it with a 2 s stun, a miss skids after ~26 m).
## At half health it ENRAGES (roar, red hide, embers): shorter pauses, and every charge chains into a stomp.
## Up close it BACKHANDS with the barrel (cyan tell, parryable, front arc) or STOMPS (red ground
## ring, not parryable, knocks the player back). The amber rear tank detonates after
## `brute_tank_break_damage` weakpoint damage for a share of max health plus a long stagger, and
## stays a x2.5 weakpoint. Melee moves use the melee attack token and never start off-screen.
## The gatling sweep raycasts against world geometry, so cover blocks the damage.

const BruteVisualScript := preload("res://enemies/brute/brute_visual.gd")
const ParryableAttackScript := preload("res://combat/parryable_attack.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

const GROUP_ENEMIES := &"enemies"
const GROUP_BRUTE := &"brute"
const DRUM_ID := &"feed_drum"
const NAV_REFRESH_S := 0.15
## The opening Charge holds the gun back this long at most (a player he cannot run at still gets shot).
const OPENING_HOLD_S := 6.0
## Health fractions at which an armour plate comes off.
const ARMOUR_SHED_FRACTIONS: Array[float] = [0.75, 0.5, 0.25]
const ROAR_PITCH := 0.6
const ENRAGED_PRESENCE_PITCH := 1.35
## Walking slower than this share of his speed for this long means something has him (a ramp's side, a door
## jamb: the navmesh is baked for a thinner body): he steps round it for `DETOUR_S`.
const SNAG_SPEED_SHARE := 0.35
const SNAG_AFTER_S := 0.4
const DETOUR_S := 0.8
const DETOUR_ANGLE_RAD := 1.4
const MUZZLE_LOCAL := Vector3(0.9, 2.45, -2.5)
const TANK_ID := &"rear_tank"
## Physics layer of level geometry that blocks gatling tracers.
const COVER_MASK := 1
const CHEST_HEIGHT_M := 0.9
## The drawn tracer tilts toward the target by at most this much, up or down.
const TRACER_MAX_PITCH_DEG := 60.0
const RECOVER_S := 0.7
## Final slice of a tell during which the Brute stops turning (so a sidestep works).
const TELL_LOCK_S := 0.15

enum State {
	WALK,
	SPINUP,
	SWEEP,
	CHARGE_WINDUP,
	CHARGE,
	BACKHAND_TELL,
	STOMP_TELL,
	RECOVER,
	STAGGERED,
	DEAD,
	ROAR,
}

## Spin-up began (the white-hot tell). Always precedes `gatling_sweep_started`.
signal gatling_spinup_started(duration_s: float)
signal gatling_sweep_started(duration_s: float)
signal gatling_sweep_ended()
## One tracer tick: `sweep_yaw` is the world yaw (radians) of the line of fire.
signal gatling_fired(sweep_yaw: float, hit_target: bool)
## The feed drum broke for good (part 2 hooks the Charge onto this).
signal drum_broken()
## The charge wind-up began (lowered head, scraping feet; not cyan).
signal charge_windup_started(duration_s: float)
signal charge_started(direction: Vector3)
## The charge ended: `hit_wall` true when it was stopped by geometry (the Brute is stunned).
signal charge_ended(hit_wall: bool, distance_m: float)
## A dodged charge (no wall, no player hit) became a skid: the rear tank is exposed for `duration_s`.
signal charge_skid_started(duration_s: float)
signal backhand_tell_started(duration_s: float)
## The backhand swing arrived; `hit_target` is false when it was parried or whiffed.
signal backhand_swung()
signal backhand_parried(parrier: Node, stagger_s: float)
signal stomp_tell_started(duration_s: float)
signal stomp_landed(hit_target: bool)
## The rear tank blew: `damage` was dealt to the Brute itself.
signal tank_detonated(damage: float)
## Half health: he roars once and fights faster from now on.
signal enraged()

@export var target_path: NodePath = NodePath("")
## Disables autonomous movement/attacking when false (staged inspection, tests).
@export var ai_enabled: bool = true

var _state: State = State.WALK
var _state_timer: float = 0.0
var _state_duration: float = 0.0
var _cooldown_left: float = 0.0
## How much the sweep slows at the centre of its arc (0 = constant speed).
const SWEEP_DWELL := 0.3

var _tick_left: float = 0.0
var _sweep_center_yaw: float = 0.0
var _sweep_dir: float = 1.0
var _sweep_offset: float = 0.0
var _aim_yaw: float = 0.0
var _drum_is_broken: bool = false
var _enraged: bool = false
var _chain_stomp: bool = false
var _opening_s: float = OPENING_HOLD_S
var _plates_shed: int = 0
var _snag_s: float = 0.0
var _detour_left: float = 0.0
var _detour_sign: float = 1.0
var _spawn_checked: bool = false
var _roar: AudioStreamPlayer3D
var _spinups_started: int = 0
var _sweeps_started: int = 0
var _shots_fired: int = 0
var _target: Node3D
var _ai_velocity: Vector3 = Vector3.ZERO
var _nav_refresh_left: float = 0.0
var _whine: AudioStreamPlayer3D
var _whine_pitch: float = 1.0
var _whine_takes := TakesScript.new()
var _melee_cooldown_left: float = 0.0
var _charge_cooldown_left: float = 0.0
var _charge_dir: Vector3 = Vector3.ZERO
var _charge_travelled: float = 0.0
var _charge_hit_player: bool = false
var _tank_is_detonated: bool = false
var _charges_started: int = 0
var _skidding: bool = false
var _backhand_attack: ParryableAttackScript
var _hit_checked: bool = false
## How long the player has stayed behind, how fast they go round him (smoothed, rad/s), and last tick's bearing.
var _rear_time: float = 0.0
var _rear_rate: float = 0.0
var _rear_last_offset: Vector3 = Vector3.ZERO
var _rear_answers: int = 0
var _stomp_range: float = 0.0

@onready var _nav_agent: NavigationAgent3D = %NavAgent
@onready var _visual: BruteVisualScript = %VisualRoot as BruteVisualScript
@onready var _drum_hitbox: Node = %DrumHitbox
@onready var _tank_hitbox: Node = %TankHitbox


func _ready() -> void:
	add_to_group(GROUP_ENEMIES)
	add_to_group(GROUP_BRUTE)
	if max_health <= 0.0:
		max_health = Tune.data.brute_max_health
	# Its own 1.4 s collapse instead of the base squash-and-free (#749): see `_on_died`.
	auto_cleanup_on_death = false
	# The rig has its own stagger clips (#1798), so no recoil tilt of the whole model on top.
	apply_stagger_root_tilt = false
	super._ready()
	if body_meshes.is_empty() and _visual != null:
		body_meshes.assign(_visual.get_body_meshes())
	if _drum_hitbox != null:
		_drum_hitbox.set(&"weakpoint_id", DRUM_ID)
		_drum_hitbox.set(&"break_health", Tune.data.brute_drum_break_damage)
		_drum_hitbox.set(&"stays_weakpoint_when_broken", true)
		_drum_hitbox.connect(&"weakpoint_broken", _on_drum_hitbox_broken)
	if _tank_hitbox != null:
		_tank_hitbox.set(&"weakpoint_id", TANK_ID)
		_tank_hitbox.set(&"break_health", Tune.data.brute_tank_break_damage)
		_tank_hitbox.set(&"stays_weakpoint_when_broken", true)
		_tank_hitbox.connect(&"weakpoint_broken", _on_tank_hitbox_broken)
	_setup_melee()
	_setup_roar()
	_whine = AudioStreamPlayer3D.new()
	_whine.name = "SpinupWhine"
	# the recorded spin-up (#876), stretched by pitch to last as long as the spin-up
	var whine_takes: Array = TakesScript.load_takes(&"sfx_enemy_brute_whine")
	if not whine_takes.is_empty():
		_whine.stream = whine_takes[0]
		_whine_pitch = clampf(_whine.stream.get_length() / maxf(Tune.data.brute_gatling_spinup_s, 0.1), 0.5, 2.0)
		_whine.pitch_scale = _whine_pitch
	_whine.bus = AudioBusesScript.BUS_SFX
	_whine.unit_size = 12.0
	_whine.max_distance = 60.0
	_whine.position = MUZZLE_LOCAL
	add_child(_whine)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = _find_player_target()


func _physics_process(delta: float) -> void:
	if not is_dead:
		if _cooldown_left > 0.0:
			_cooldown_left = maxf(0.0, _cooldown_left - delta)
		_melee_cooldown_left = maxf(0.0, _melee_cooldown_left - delta)
		_opening_s = maxf(0.0, _opening_s - delta)
		_charge_cooldown_left = maxf(0.0, _charge_cooldown_left - delta)
		if not is_instance_valid(_target):
			_target = _find_player_target()
	if not _spawn_checked and not is_dead:
		_spawn_checked = true
		_step_out_of_geometry()
	var before: Vector3 = global_position
	super._physics_process(delta)
	if not is_dead and _state == State.CHARGE:
		_after_charge_move(before)
	if _visual != null:
		var speed_ratio: float = 0.0
		if not is_dead:
			speed_ratio = Vector2(velocity.x, velocity.z).length() / maxf(0.1, _walk_speed())
		_visual.update_pose(delta, speed_ratio)


func get_effective_max_health() -> float:
	return max_health if max_health > 0.0 else Tune.data.brute_max_health


func set_target(node: Node3D) -> void:
	_target = node


func get_target() -> Node3D:
	return _target


func get_state() -> State:
	return _state


func is_drum_broken() -> bool:
	return _drum_is_broken


func is_enraged() -> bool:
	return _enraged


## True while the gatling is spooling up (white-hot tell). Never parryable.
func is_spinning_up() -> bool:
	return _state == State.SPINUP


func is_sweeping() -> bool:
	return _state == State.SWEEP


func get_spinups_started() -> int:
	return _spinups_started


func get_sweeps_started() -> int:
	return _sweeps_started


func get_shots_fired() -> int:
	return _shots_fired


func get_drum_hitbox() -> Node:
	return _drum_hitbox


func get_tank_hitbox() -> Node:
	return _tank_hitbox


func is_tank_detonated() -> bool:
	return _tank_is_detonated


## True during the 1.5 s skid after a dodged charge (the rear tank is exposed, no stun).
func is_skidding() -> bool:
	return _skidding


func get_charges_started() -> int:
	return _charges_started


## Stomps thrown because the player lingered behind him (tests, proofs).
func get_rear_answers_started() -> int:
	return _rear_answers


func is_charging() -> bool:
	return _state == State.CHARGE


func is_charge_winding_up() -> bool:
	return _state == State.CHARGE_WINDUP


func is_stomping() -> bool:
	return _state == State.STOMP_TELL


func is_backhanding() -> bool:
	return _state == State.BACKHAND_TELL


func get_backhand_attack() -> ParryableAttackScript:
	return _backhand_attack


## True only while the cyan backhand tell is live. The gatling, charge and stomp are never parryable.
func is_parryable() -> bool:
	return _state == State.BACKHAND_TELL and _backhand_attack != null and _backhand_attack.is_live() and not is_dead


## Direct parry hook (the player's parry normally goes through `ParryableAttack`).
func try_parry(parrier: Node = null) -> bool:
	if not is_parryable():
		return false
	_backhand_attack.disarm()
	var stagger_s: float = Tune.data.brute_backhand_parry_stagger_s
	apply_stagger(stagger_s, Tune.data.parry_weakpoint_mult)
	backhand_parried.emit(parrier, stagger_s)
	return true


## Starts a charge now (proof scenes, tests). Same gate as the AI: the melee token.
func start_charge_now() -> bool:
	if is_dead or is_staggered() or _state != State.WALK:
		return false
	return _try_begin_charge()


func start_backhand_now() -> bool:
	if is_dead or is_staggered() or _state != State.WALK:
		return false
	return _try_begin_backhand()


func start_stomp_now() -> bool:
	if is_dead or is_staggered() or _state != State.WALK:
		return false
	return _try_begin_stomp()


func get_visual() -> BruteVisualScript:
	return _visual


## World position of the gatling muzzle.
func get_muzzle_position() -> Vector3:
	return to_global(MUZZLE_LOCAL)


## Forces a spin-up now (proof scenes, tests). Respects the ranged token and a working drum.
func start_gatling_now() -> bool:
	if is_dead or is_staggered() or _drum_is_broken or _state != State.WALK:
		return false
	return _try_begin_gatling()


func _compute_ai_velocity(delta: float) -> Vector3:
	if not ai_enabled:
		_steer(Vector3.ZERO, delta)
		return _ai_velocity
	_tick_rear(delta)
	match _state:
		State.WALK:
			_tick_walk(delta)
		State.SPINUP:
			_tick_spinup(delta)
		State.SWEEP:
			_tick_sweep(delta)
		State.CHARGE_WINDUP:
			_tick_charge_windup(delta)
		State.CHARGE:
			_tick_charge(delta)
		State.BACKHAND_TELL:
			_tick_backhand(delta)
		State.STOMP_TELL:
			_tick_stomp(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.ROAR:
			_tick_roar(delta)
		State.STAGGERED:
			_steer(Vector3.ZERO, delta)
			# A x1.0 skid stagger ends without EnemyBase calling `_on_stagger_ended` (no mult to reset).
			if not is_staggered():
				_on_stagger_ended()
		_:
			_steer(Vector3.ZERO, delta)
	return _ai_velocity


func _on_damaged(_amount: float, _source: Node, is_weakpoint: bool) -> void:
	if _visual != null:
		_visual.trigger_hit_flash(is_weakpoint)
	if is_dead or health <= 0.0:
		return
	var left: float = health / maxf(1.0, get_effective_max_health())
	while _plates_shed < ARMOUR_SHED_FRACTIONS.size() and left <= ARMOUR_SHED_FRACTIONS[_plates_shed]:
		_plates_shed += 1
		if _visual != null:
			_visual.shed_armour()
	if not _enraged and left <= Tune.data.brute_enrage_health_fraction:
		_enrage()


## The one-time turn at half health. Mid-attack or mid-stun only the look and sound change; walking or
## recovering he stops and roars.
func _enrage() -> void:
	_enraged = true
	_opening_s = 0.0
	_charge_cooldown_left = minf(_charge_cooldown_left, 1.0)
	if _visual != null:
		_visual.enrage()
	if _roar != null:
		_roar.play()
	var audio: Node = get_node_or_null(^"BruteAudio")
	if audio != null and audio.has_method(&"get_player"):
		var presence := audio.call(&"get_player", &"presence") as AudioStreamPlayer3D
		if presence != null:
			presence.pitch_scale *= ENRAGED_PRESENCE_PITCH
	if _state == State.WALK or _state == State.RECOVER:
		_begin_timed(State.ROAR, Tune.data.brute_enrage_roar_s)
	enraged.emit()


func _tick_roar(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	_face_target(delta)
	var progress: float = _tick_progress(delta)
	if _visual != null:
		_visual.set_charge_windup(progress)
	if _state_timer <= 0.0:
		_state = State.WALK
		if _visual != null:
			_visual.clear_attack_pose()


func _setup_roar() -> void:
	_roar = AudioStreamPlayer3D.new()
	_roar.name = "Roar"
	# the recorded stomp bellow, pitched well down
	var takes: Array = TakesScript.load_takes(&"sfx_enemy_brute_stomp_tell")
	if not takes.is_empty():
		_roar.stream = takes[0]
	_roar.pitch_scale = ROAR_PITCH
	_roar.bus = AudioBusesScript.BUS_SFX
	_roar.volume_db = 6.0
	_roar.max_db = 6.0
	_roar.unit_size = Tune.data.brute_audio_unit_size_m * 1.5
	_roar.max_distance = Tune.data.brute_audio_max_distance_m
	_roar.position = Vector3(0.0, 2.5, 0.0)
	add_child(_roar)


## Pauses between attacks, shorter once enraged.
func _pause(seconds: float) -> float:
	return seconds * (Tune.data.brute_enrage_pause_mult if _enraged else 1.0)


func _walk_speed() -> float:
	return Tune.data.brute_walk_speed * (Tune.data.brute_enrage_speed_mult if _enraged else 1.0)


func _on_stagger_started(_duration_s: float, _extra_wp_mult: float) -> void:
	_abort_gatling()
	_cancel_melee()
	if _visual != null:
		_visual.play_stagger(_duration_s)
	_state = State.STAGGERED
	_ai_velocity = Vector3.ZERO


func _on_stagger_ended() -> void:
	_skidding = false
	if _visual != null:
		_visual.end_stagger()
	if not is_dead:
		_state = State.WALK


func _on_died(_source: Node, by_weakpoint: bool) -> void:
	_abort_gatling()
	_cancel_melee()
	_state = State.DEAD
	_ai_velocity = Vector3.ZERO
	var collapse_s: float = Tune.data.brute_death_collapse_s
	if _visual != null:
		_visual.play_death(by_weakpoint, collapse_s)
	# Game time, so pause and slow motion hold the body too. Collision is already off (`_die`).
	get_tree().create_timer(collapse_s, false, true).timeout.connect(queue_free)


func _on_drum_hitbox_broken(_weakpoint_id: StringName) -> void:
	if _drum_is_broken:
		return
	_drum_is_broken = true
	# A beat of its own before the first charge, so the player can react to the new phase.
	_charge_cooldown_left = _pause(Tune.data.brute_charge_cooldown_s)
	# The gatling is gone for good: cancel anything in progress and give the token back.
	if _state == State.SPINUP or _state == State.SWEEP:
		_abort_gatling()
		_state = State.WALK
	if _visual != null:
		_visual.break_drum()
	drum_broken.emit()


func _abort_gatling() -> void:
	if _state == State.SWEEP:
		gatling_sweep_ended.emit()
	release_attack_token()
	_cooldown_left = _pause(Tune.data.brute_gatling_cooldown_s)
	if _whine != null:
		_whine.stop()
	if _visual != null:
		_visual.cool_down()


func _try_begin_gatling() -> bool:
	if not request_attack_token(AttackTokenPoolScript.AttackKind.RANGED, _get_target_camera()):
		return false
	_state = State.SPINUP
	_state_duration = Tune.data.brute_gatling_spinup_s
	_state_timer = _state_duration
	_spinups_started += 1
	if _whine != null:
		_whine.pitch_scale = _whine_pitch * _whine_takes.pitch()
		_whine.play()
	gatling_spinup_started.emit(_state_duration)
	return true


func _tick_walk(delta: float) -> void:
	if not is_instance_valid(_target):
		_steer(Vector3.ZERO, delta)
		return
	var tune := Tune.data
	var to_target: Vector3 = _target.global_position - global_position
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = flat.length()
	var dir: Vector3 = flat.normalized() if dist > 0.01 else Vector3.ZERO

	if _chain_stomp:
		# Enraged: straight out of the charge into a stomp, ring tell and all.
		_chain_stomp = false
		if _try_begin_stomp(tune.brute_rear_stomp_range_m):
			_steer(Vector3.ZERO, delta)
			return
	if _melee_cooldown_left <= 0.0 and dist <= tune.brute_stomp_range_m:
		if _try_close_attack(dist):
			_steer(Vector3.ZERO, delta)
			return
	if _charge_cooldown_left <= 0.0 \
			and dist >= tune.brute_charge_min_m and dist <= tune.brute_charge_trigger_m \
			and _has_run_up():
		if _try_begin_charge():
			_steer(Vector3.ZERO, delta)
			return
	# The gun waits for a ready opening charge, unless cover between them leaves no run at the player.
	var opening: bool = _charges_started == 0 and _opening_s > 0.0 and _charge_cooldown_left <= 0.0 \
			and dist >= tune.brute_charge_min_m and (dist > tune.brute_charge_trigger_m or _has_run_up())
	if not _drum_is_broken and not opening and _cooldown_left <= 0.0 and dist <= tune.brute_gatling_range_m:
		if _try_begin_gatling():
			_steer(Vector3.ZERO, delta)
			return

	var desired := Vector3.ZERO
	if dist > tune.brute_stomp_range_m * 0.7:
		desired = _nav_dir(_target.global_position, delta, dir) * _walk_speed()
		desired = _round_snags(desired, delta)
	_steer(desired, delta)
	# Far off he faces where he walks (round a doorway); closer in he faces the player.
	var heading := Vector3(desired.x, 0.0, desired.z)
	var face_dir: Vector3 = heading.normalized() \
			if dist > tune.brute_charge_min_m and heading.length_squared() > 0.01 else dir
	if face_dir != Vector3.ZERO:
		_face(face_dir, delta, 1.0)


## A spawn marker tight against a wall or casing would leave his wide body inside it, and the physics would shove
## him into the floor for good (the Foundry's gantry markers): move to the nearest clear spot first.
func _step_out_of_geometry() -> void:
	if _spot_is_clear(global_position):
		return
	var ahead: Vector3 = _flat_to_target().normalized()
	if ahead == Vector3.ZERO:
		ahead = -global_basis.z
	for radius: float in [0.5, 1.0, 1.5, 2.0, 2.5, 3.0]:
		# Toward the player first, then round both sides.
		for turn: float in [0.0, 0.25, -0.25, 0.5, -0.5, 0.75, -0.75, 1.0]:
			var spot: Vector3 = global_position + ahead.rotated(Vector3.UP, turn * PI) * radius
			if _spot_is_clear(spot):
				global_position = spot
				return


func _spot_is_clear(spot: Vector3) -> bool:
	var body := get_node_or_null(^"BodyCollision") as CollisionShape3D
	if body == null:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.collision_mask = COVER_MASK
	query.exclude = [get_rid()]
	# Lifted a little so the floor he stands on does not count.
	query.transform = Transform3D(global_basis, spot + Vector3.UP * 0.15) * body.transform
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var collider: Object = hit.get("collider")
		if not (collider is CharacterBody3D or collider is RigidBody3D):
			return false
	return true


## `desired`, turned aside while something holds him; the side alternates, so one of the two gets him past.
func _round_snags(desired: Vector3, delta: float) -> Vector3:
	if _detour_left > 0.0:
		_detour_left -= delta
		return desired.rotated(Vector3.UP, DETOUR_ANGLE_RAD * _detour_sign)
	var moving: float = Vector2(get_real_velocity().x, get_real_velocity().z).length()
	_snag_s = _snag_s + delta if moving < _walk_speed() * SNAG_SPEED_SHARE else 0.0
	if _snag_s >= SNAG_AFTER_S:
		_snag_s = 0.0
		_detour_left = DETOUR_S
		_detour_sign = -_detour_sign
	return desired


## He only starts a charge on his own with room to build up: nothing solid across his width within
## `brute_charge_run_up_m`, so he does not headbutt the doorway he stands in. A wall further out still
## stops and stuns him.
func _has_run_up() -> bool:
	var flat: Vector3 = _flat_to_target()
	var reach: float = minf(flat.length(), Tune.data.brute_charge_run_up_m)
	var ahead: Vector3 = flat.normalized()
	var side: Vector3 = ahead.cross(Vector3.UP) * 0.9
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		var from: Vector3 = global_position + offset + Vector3.UP * CHEST_HEIGHT_M
		if is_line_blocked_by_cover(from, from + ahead * reach):
			return false
	return true


func _tick_spinup(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	if is_instance_valid(_target):
		var flat := Vector3(
			_target.global_position.x - global_position.x, 0.0, _target.global_position.z - global_position.z
		)
		if flat.length_squared() > 0.001:
			_face(flat.normalized(), delta, 0.6)
	_state_timer -= delta
	var progress: float = 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)
	if _visual != null:
		_visual.set_spinup(progress)
	# Keep the lease alive while spooling.
	request_attack_token(AttackTokenPoolScript.AttackKind.RANGED, _get_target_camera())
	if not has_attack_token(AttackTokenPoolScript.AttackKind.RANGED):
		# Lost the token (e.g. target walked off-screen long enough): stop, never fire.
		_abort_gatling()
		_state = State.WALK
		return
	if _state_timer <= 0.0:
		_begin_sweep()


func _begin_sweep() -> void:
	var tune := Tune.data
	_state = State.SWEEP
	_state_duration = tune.brute_gatling_sweep_s
	_state_timer = _state_duration
	_tick_left = 0.0
	_sweep_dir = 1.0
	# Start on the side the player isn't leaning toward so the sweep crosses them: pick by sign.
	if is_instance_valid(_target):
		var rel: Vector3 = _target.global_position - global_position
		var local: Vector3 = global_basis.inverse() * rel
		_sweep_dir = -1.0 if local.x > 0.0 else 1.0
	_sweep_center_yaw = _bearing_to_target_yaw()
	_aim_yaw = _sweep_center_yaw - _sweep_dir * deg_to_rad(tune.brute_gatling_arc_deg) * 0.5
	_sweep_offset = wrapf(_aim_yaw - rotation.y, -PI, PI)
	_sweeps_started += 1
	gatling_sweep_started.emit(_state_duration)


func _tick_sweep(delta: float) -> void:
	var tune := Tune.data
	_steer(Vector3.ZERO, delta)
	_state_timer -= delta
	var t: float = 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)
	var arc: float = deg_to_rad(tune.brute_gatling_arc_deg)
	# Tracking sweep: the centre follows the player's bearing, the aim chases (centre + sweep
	# position) and never turns faster than brute_gatling_track_deg_s.
	var bearing: float = _bearing_to_target_yaw(_sweep_center_yaw)
	var center_step: float = deg_to_rad(tune.brute_gatling_track_deg_s) * delta
	var center_err: float = wrapf(bearing - _sweep_center_yaw, -PI, PI) * tune.brute_gatling_track_gain * delta
	_sweep_center_yaw = wrapf(_sweep_center_yaw + clampf(center_err, -center_step, center_step), -PI, PI)
	# The stream dwells a little in the middle of the arc (slowest at the centre).
	var eased_t: float = t + SWEEP_DWELL * sin(TAU * t) / TAU
	var desired: float = _sweep_center_yaw + _sweep_dir * (eased_t - 0.5) * arc
	var max_step: float = deg_to_rad(tune.brute_gatling_track_deg_s) * delta
	_aim_yaw = wrapf(_aim_yaw + clampf(wrapf(desired - _aim_yaw, -PI, PI), -max_step, max_step), -PI, PI)
	_sweep_offset = wrapf(_aim_yaw - rotation.y, -PI, PI)
	if _visual != null:
		_visual.set_firing(true, _sweep_offset, _tracer_pitch())
	_tick_left -= delta
	while _tick_left <= 0.0:
		_tick_left += tune.brute_gatling_tick_s
		_fire_tick()
	if _state_timer <= 0.0:
		_state = State.WALK
		release_attack_token()
		_cooldown_left = _pause(tune.brute_gatling_cooldown_s)
		if _visual != null:
			_visual.cool_down()
		gatling_sweep_ended.emit()


## Pitch (radians, up is positive) for the drawn tracer, so a player above or below the Brute sees
## the stream that is hitting them. Above the muzzle it points at the target's chest; below the
## Brute's own floor it drops with the floor; a target on the Brute's level keeps it level, as before.
## Only the drawing tilts: the damage check in `_line_hits_target` stays flat and ignores height.
func _tracer_pitch() -> float:
	if not is_instance_valid(_target):
		return 0.0
	var muzzle: Vector3 = get_muzzle_position()
	var to_t: Vector3 = _target.global_position - muzzle
	var flat: float = Vector2(to_t.x, to_t.z).length()
	var rise: float = maxf(0.0, to_t.y + CHEST_HEIGHT_M) + minf(0.0, _target.global_position.y - global_position.y)
	var limit: float = deg_to_rad(TRACER_MAX_PITCH_DEG)
	return clampf(atan2(rise, maxf(flat, 0.001)), -limit, limit)


## World yaw from the Brute to the target (`fallback` when there is none).
func _bearing_to_target_yaw(fallback: float = 0.0) -> float:
	if not is_instance_valid(_target):
		return fallback
	var flat: Vector3 = _target.global_position - global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return fallback
	return atan2(-flat.x, -flat.z)


func _fire_tick() -> void:
	_shots_fired += 1
	var yaw: float = _aim_yaw
	var hit: bool = _line_hits_target(yaw)
	if hit and is_line_blocked_by_cover(get_muzzle_position(), _target.global_position + Vector3.UP * CHEST_HEIGHT_M):
		hit = false
	if hit and _target.has_method(&"apply_damage"):
		_target.call(&"apply_damage", Tune.data.brute_gatling_damage, self)
	gatling_fired.emit(yaw, hit)


## Whether a tracer along world `yaw` from the muzzle passes within the hit cone of the target.
func _line_hits_target(yaw: float) -> bool:
	if not is_instance_valid(_target):
		return false
	var tune := Tune.data
	var muzzle: Vector3 = get_muzzle_position()
	var to_t: Vector3 = _target.global_position - muzzle
	to_t.y = 0.0
	var dist: float = to_t.length()
	if dist > tune.brute_gatling_range_m or dist < 0.5:
		return false
	var line := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var cos_a: float = clampf(line.dot(to_t / dist), -1.0, 1.0)
	return acos(cos_a) <= deg_to_rad(tune.brute_gatling_hit_cone_deg)


## True when level geometry (a wall, a 2.2 m pier) sits between `from` and `to`. Characters and
## bodies that move do not count as cover.
func is_line_blocked_by_cover(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	for _i: int in 4:
		var query := PhysicsRayQueryParameters3D.create(from, to, COVER_MASK, exclude)
		var result: Dictionary = space.intersect_ray(query)
		if result.is_empty():
			return false
		var collider: Object = result.get("collider")
		if collider is CharacterBody3D or collider is RigidBody3D:
			exclude.append(result.get("rid") as RID)
			continue
		return true
	return false


## True when a wall stands between the Brute's chest and the player's chest, so the stomp and the
## backhand miss (#1632: cover protects from every hit). Same ray rule as the gatling.
func _melee_blocked_by_cover() -> bool:
	if not is_instance_valid(_target):
		return false
	return is_line_blocked_by_cover(global_position + Vector3.UP * CHEST_HEIGHT_M,
			_target.global_position + Vector3.UP * CHEST_HEIGHT_M)


# --- Part 2: melee moves -------------------------------------------------------------------

## Counts how long the player has stayed behind him, close by and not circling, and answers with a stomp. It cuts a
## gatling short (the sweep does not turn his body, which is what made his back safe).
func _tick_rear(delta: float) -> void:
	var tune := Tune.data
	var offset: Vector3 = _flat_to_target()
	if delta > 0.0 and offset.length_squared() > 0.01 and _rear_last_offset.length_squared() > 0.01:
		var raw: float = _rear_last_offset.angle_to(offset) / delta
		_rear_rate = lerpf(_rear_rate, raw, minf(1.0, delta * 6.0))
	_rear_last_offset = offset
	var behind: bool = is_instance_valid(_target) and not is_staggered() \
			and offset.length() <= tune.brute_rear_range_m \
			and _angle_to_target_deg() >= tune.brute_rear_angle_deg \
			and _rear_rate <= tune.brute_rear_circle_rad_s \
			and absf(_target.global_position.y - global_position.y) < 2.5
	if not behind:
		_rear_time = 0.0
		return
	_rear_time += delta
	if _rear_time < tune.brute_rear_delay_s or _melee_cooldown_left > 0.0 or _melee_blocked_by_cover():
		return
	if _state == State.SPINUP or _state == State.SWEEP:
		_abort_gatling()
		_state = State.WALK
	if _state != State.WALK and _state != State.RECOVER:
		return
	if _try_begin_stomp(tune.brute_rear_stomp_range_m):
		_rear_time = 0.0
		_rear_answers += 1
		if _visual != null:
			_visual.cool_down()



func _setup_melee() -> void:
	_backhand_attack = ParryableAttackScript.new()
	_backhand_attack.name = "BackhandAttack"
	_backhand_attack.kind = ParryableAttackScript.Kind.MELEE
	_backhand_attack.damage = Tune.data.brute_backhand_damage
	_backhand_attack.stagger_s = Tune.data.brute_backhand_parry_stagger_s
	_backhand_attack.attacker = self
	_backhand_attack.parried.connect(_on_backhand_parried)
	add_child(_backhand_attack)
	if _visual != null and _visual.get_arm_anchor() != null:
		var tell := ParryTellScript.new()
		tell.name = "BarrelParryTell"
		tell.glint_size_m = 1.1
		tell.enable_light = false # the HeatLight is the Brute's only light (#1235); the cyan overlay and glint carry the tell
		tell.target_meshes.assign(_visual.get_barrel_arm_meshes())
		_visual.get_arm_anchor().add_child(tell)
		tell.position = MUZZLE_LOCAL - BruteVisualScript.ARM_PIVOT + Vector3(0.0, 0.0, 0.8)
		register_parry_tell(tell)


## Drops every melee move in progress (stagger, death): tells off, swing disarmed, stance reset.
func _cancel_melee() -> void:
	if _backhand_attack != null:
		_backhand_attack.disarm()
	stop_parry_tell()
	release_attack_token()
	if _visual != null:
		_visual.clear_attack_pose()


func _flat_to_target() -> Vector3:
	if not is_instance_valid(_target):
		return Vector3.ZERO
	var v: Vector3 = _target.global_position - global_position
	v.y = 0.0
	return v


## Degrees between the Brute's facing and the player.
func _angle_to_target_deg() -> float:
	var flat: Vector3 = _flat_to_target()
	if flat.length_squared() < 0.0001:
		return 0.0
	var forward := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
	return rad_to_deg(forward.angle_to(flat.normalized()))


func _try_close_attack(dist: float) -> bool:
	var tune := Tune.data
	var front: bool = _angle_to_target_deg() <= tune.brute_backhand_arc_deg * 0.5
	if dist <= tune.brute_backhand_range_m and front:
		return _try_begin_backhand()
	return _try_begin_stomp()


func _begin_timed(state: State, duration_s: float) -> void:
	_state = state
	_state_duration = duration_s
	_state_timer = duration_s
	_hit_checked = false


func _face_target(delta: float) -> void:
	var flat: Vector3 = _flat_to_target()
	if flat.length_squared() > 0.001 and _state_timer > TELL_LOCK_S:
		_face(flat.normalized(), delta, 1.0)


func _tick_progress(delta: float) -> float:
	_state_timer -= delta
	return 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)


func _try_begin_charge() -> bool:
	if not request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera()):
		return false
	_begin_timed(State.CHARGE_WINDUP, Tune.data.brute_charge_windup_s)
	charge_windup_started.emit(_state_duration)
	return true


func _tick_charge_windup(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	_face_target(delta)
	var progress: float = _tick_progress(delta)
	if _visual != null:
		_visual.set_charge_windup(progress)
		var streak_s: float = Tune.data.brute_charge_streak_s
		_visual.set_charge_streak(_state_timer <= streak_s, Tune.data.brute_charge_max_m, \
				1.0 - _state_timer / maxf(0.001, streak_s))
	request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera())
	if not has_attack_token(AttackTokenPoolScript.AttackKind.MELEE):
		_cancel_melee()
		_state = State.WALK
		return
	if _state_timer <= 0.0:
		_begin_charge_run()


func _begin_charge_run() -> void:
	var flat: Vector3 = _flat_to_target()
	if flat.length_squared() < 0.01:
		flat = Vector3(-global_basis.z.x, 0.0, -global_basis.z.z)
	_charge_dir = flat.normalized()
	_charge_travelled = 0.0
	_charge_hit_player = false
	_state = State.CHARGE
	_charges_started += 1
	rotation.y = atan2(-_charge_dir.x, -_charge_dir.z)
	if _visual != null:
		_visual.set_charge_windup(0.0)
		_visual.set_charge_streak(false, 0.0, 0.0)
		_visual.set_charging(true)
	charge_started.emit(_charge_dir)


func _tick_charge(delta: float) -> void:
	var tune := Tune.data
	_ai_velocity = _charge_dir * tune.brute_charge_speed_mps
	# The wind-up already checked the screen; a charge in flight keeps its lease untouched.
	if _charge_hit_player or not is_instance_valid(_target):
		return
	var flat: Vector3 = _flat_to_target()
	var close: bool = flat.length() <= tune.brute_charge_hit_radius_m
	var ahead: bool = flat.dot(_charge_dir) > -0.3
	if close and ahead and absf(_target.global_position.y - global_position.y) < 2.5:
		_charge_hit_player = true
		_hit_target_with_charge()
		_end_charge(false)


func _hit_target_with_charge() -> void:
	var tune := Tune.data
	if _target.has_method(&"apply_damage"):
		_target.call(&"apply_damage", tune.brute_charge_damage, self)
	if _target.has_method(&"launch"):
		_target.call(&"launch", _charge_dir * tune.brute_stomp_knockback_mps + Vector3.UP * 4.0)


## Runs after the physics step while charging: wall/pier contact or the 15 m cap end the run.
func _after_charge_move(before: Vector3) -> void:
	_charge_travelled += Vector2(global_position.x - before.x, global_position.z - before.z).length()
	for i: int in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = hit.get_collider()
		if collider == _target:
			continue
		if absf(hit.get_normal().y) < 0.5 and hit.get_normal().dot(_charge_dir) < -0.3:
			_end_charge(true)
			return
	if _charge_travelled >= Tune.data.brute_charge_max_m:
		_end_charge(false)


func _end_charge(hit_wall: bool) -> void:
	var distance: float = _charge_travelled
	var tune := Tune.data
	_charge_cooldown_left = _pause(tune.brute_charge_cooldown_s)
	_chain_stomp = _enraged and not hit_wall
	_ai_velocity = Vector3.ZERO
	if _visual != null:
		_visual.set_charging(false)
	if hit_wall:
		# Stunned against the wall: apply_stagger resets the stance and gives the token back.
		charge_ended.emit(true, distance)
		apply_stagger(tune.brute_charge_stun_s, 1.0)
		if _visual != null:
			_visual.play_wall_stun(tune.brute_charge_stun_s)
		return
	release_attack_token()
	if _visual != null:
		_visual.clear_attack_pose()
	if _charge_hit_player:
		_begin_timed(State.RECOVER, _pause(RECOVER_S))
		charge_ended.emit(false, distance)
		return
	# Dodged: skid to a halt with the rear tank exposed (no stun, no extra weakpoint multiplier).
	_skidding = true
	var skid_s: float = _pause(tune.brute_charge_skid_s)
	apply_stagger(skid_s, 1.0)
	charge_ended.emit(false, distance)
	charge_skid_started.emit(skid_s)


func _try_begin_backhand() -> bool:
	if not request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera()):
		return false
	_begin_timed(State.BACKHAND_TELL, Tune.data.brute_backhand_tell_s)
	_backhand_attack.damage = Tune.data.brute_backhand_damage
	_backhand_attack.stagger_s = Tune.data.brute_backhand_parry_stagger_s
	_backhand_attack.arm()
	start_parry_tell(_state_duration, 0)
	backhand_tell_started.emit(_state_duration)
	return true


func _tick_backhand(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	_face_target(delta)
	var progress: float = _tick_progress(delta)
	if _visual != null:
		_visual.set_backhand_tell(progress)
	if _state_timer > 0.0:
		return
	stop_parry_tell()
	var tune := Tune.data
	var in_reach: bool = _flat_to_target().length() <= tune.brute_backhand_range_m * 1.3 \
			and _angle_to_target_deg() <= tune.brute_backhand_arc_deg * 0.6 \
			and absf(_target.global_position.y - global_position.y) < 2.5 \
			and not _melee_blocked_by_cover()
	if _visual != null:
		_visual.backhand_strike()
	if in_reach and is_instance_valid(_target):
		_backhand_attack.strike(_target, global_position)
	else:
		_backhand_attack.disarm()
	backhand_swung.emit()
	release_attack_token()
	_melee_cooldown_left = _pause(tune.brute_melee_cooldown_s)
	_begin_timed(State.RECOVER, _pause(RECOVER_S))


func _on_backhand_parried(by: Node) -> void:
	# The player's Parry already staggered us (`ParryableAttack.stagger_s`); tidy up the tell.
	stop_parry_tell()
	_melee_cooldown_left = _pause(Tune.data.brute_melee_cooldown_s)
	backhand_parried.emit(by, Tune.data.brute_backhand_parry_stagger_s)


## `range_m` 0 = the close stomp's `brute_stomp_range_m`.
func _try_begin_stomp(range_m: float = 0.0) -> bool:
	if not request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera()):
		return false
	_stomp_range = range_m if range_m > 0.0 else Tune.data.brute_stomp_range_m
	_begin_timed(State.STOMP_TELL, Tune.data.brute_stomp_tell_s)
	stomp_tell_started.emit(_state_duration)
	return true


func _tick_stomp(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	var progress: float = _tick_progress(delta)
	var tune := Tune.data
	if _visual != null:
		_visual.set_stomp_tell(progress, _stomp_range)
	if _state_timer > 0.0:
		return
	var hit: bool = false
	if is_instance_valid(_target):
		var flat: Vector3 = _flat_to_target()
		var grounded: bool = _target.global_position.y - global_position.y < 1.5
		if flat.length() <= _stomp_range and grounded and not _melee_blocked_by_cover():
			hit = true
			if _target.has_method(&"apply_damage"):
				_target.call(&"apply_damage", tune.brute_stomp_damage, self)
			if _target.has_method(&"launch"):
				var away: Vector3 = flat.normalized() if flat.length_squared() > 0.01 else -global_basis.z
				_target.call(&"launch", away * tune.brute_stomp_knockback_mps + Vector3.UP * 3.5)
	if _visual != null:
		_visual.stomp_slam()
		_visual.set_stomp_ring(0.0, 0.0)
	release_attack_token()
	_melee_cooldown_left = _pause(tune.brute_melee_cooldown_s * 1.5)
	_begin_timed(State.RECOVER, _pause(RECOVER_S))
	stomp_landed.emit(hit)


func _tick_recover(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	if _tick_progress(delta) >= 1.0 or _state_timer <= 0.0:
		_state = State.WALK
		if _visual != null:
			_visual.clear_attack_pose()


## Rear tank: ~300 weakpoint damage blows it for a share of max health and a long stagger.
func _on_tank_hitbox_broken(_weakpoint_id: StringName) -> void:
	if _tank_is_detonated or is_dead:
		return
	_tank_is_detonated = true
	var blast: float = get_effective_max_health() * Tune.data.brute_tank_blast_fraction
	if _visual != null:
		_visual.detonate_tank()
	var dealt: float = 0.0
	if damageable != null:
		# Full body damage even while cabled: the tank is a weakpoint burst, not a body hit.
		var prev_scale: float = body_damage_scale
		body_damage_scale = 1.0
		dealt = damageable.apply_damage(blast, self, false)
		body_damage_scale = prev_scale
	if dealt > 0.0:
		# The blast shows its number at the tank, like any hit (#1725). Not a weakpoint hit: no Rage.
		var point: Vector3 = global_position
		if _tank_hitbox is Node3D:
			point = (_tank_hitbox as Node3D).global_position
		Events.hit_landed.emit(self, point, global_basis.z, dealt, false, false)
	tank_detonated.emit(dealt)
	if not is_dead:
		apply_stagger(Tune.data.brute_tank_stagger_s, 1.0)


func _nav_dir(goal: Vector3, delta: float, fallback: Vector3) -> Vector3:
	if _nav_agent == null or not is_inside_tree():
		return fallback
	var nav_map: RID = _nav_agent.get_navigation_map()
	if not EnemyBase.nav_map_has_regions(nav_map):
		return fallback
	_nav_refresh_left -= delta
	if _nav_refresh_left <= 0.0 or _nav_agent.target_position.distance_squared_to(goal) > 0.16:
		_nav_agent.target_position = goal
		_nav_refresh_left = NAV_REFRESH_S
	if _nav_agent.is_navigation_finished():
		return fallback
	var step: Vector3 = _nav_agent.get_next_path_position() - global_position
	step.y = 0.0
	return step.normalized() if step.length_squared() > 0.0004 else fallback


func _get_target_camera() -> Camera3D:
	if not is_instance_valid(_target):
		return null
	return _target.get_node_or_null(^"Camera") as Camera3D


func _steer(desired_vel: Vector3, delta: float) -> void:
	var flat := Vector3(_ai_velocity.x, 0.0, _ai_velocity.z)
	flat = flat.move_toward(Vector3(desired_vel.x, 0.0, desired_vel.z), Tune.data.brute_accel_mps2 * delta)
	_ai_velocity = flat


func _face(flat_dir: Vector3, delta: float, speed_scale: float) -> void:
	var target_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	var diff: float = wrapf(target_yaw - rotation.y, -PI, PI)
	var max_step: float = Tune.data.brute_turn_speed_rad * speed_scale * delta
	rotation.y = wrapf(rotation.y + clampf(diff, -max_step, max_step), -PI, PI)


func _find_player_target() -> Node3D:
	return EnemyBase.find_player_cached(get_tree())
