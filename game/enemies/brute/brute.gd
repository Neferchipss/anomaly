class_name Brute
extends "res://enemies/base/enemy_base.gd"
## Brute part 1 (D-001 heavy anchor): a slow ~1200 HP centaur gunner.
## Walks toward the player and holds 8-20 m while its gatling works: ~1 s white-hot spin-up
## (glow + rising whine, NOT cyan: it can't be parried), then a horizontal sweep of fire.
## The gatling uses the ranged attack token and never starts off-screen.
## The amber shoulder feed drum (x2.5 weakpoint) breaks for good after
## `Tune.data.brute_drum_break_damage` weakpoint damage: the gatling never fires again and the
## stump stays a x2.5 weakpoint. `drum_broken` is emitted so part 2 can hook the Charge onto it.
## Part 2 adds Charge, stomp, backhand and the rear tank weakpoint.

const BruteVisualScript := preload("res://enemies/brute/brute_visual.gd")
const BruteWhineScript := preload("res://enemies/brute/brute_whine.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

const GROUP_ENEMIES := &"enemies"
const GROUP_BRUTE := &"brute"
const DRUM_ID := &"feed_drum"
const NAV_REFRESH_S := 0.15
const BACKOFF_SPEED_SCALE := 0.7
const MUZZLE_LOCAL := Vector3(0.9, 2.45, -2.5)

enum State {
	WALK,
	SPINUP,
	SWEEP,
	STAGGERED,
	DEAD,
}

## Spin-up began (the white-hot tell). Always precedes `gatling_sweep_started`.
signal gatling_spinup_started(duration_s: float)
signal gatling_sweep_started(duration_s: float)
signal gatling_sweep_ended()
## One tracer tick: `sweep_yaw` is the world yaw (radians) of the line of fire.
signal gatling_fired(sweep_yaw: float, hit_target: bool)
## The feed drum broke for good (part 2 hooks the Charge onto this).
signal drum_broken()

@export var target_path: NodePath = NodePath("")
## Disables autonomous movement/attacking when false (staged inspection, tests).
@export var ai_enabled: bool = true

var _state: State = State.WALK
var _state_timer: float = 0.0
var _state_duration: float = 0.0
var _cooldown_left: float = 0.0
var _tick_left: float = 0.0
var _sweep_center_yaw: float = 0.0
var _sweep_dir: float = 1.0
var _sweep_offset: float = 0.0
var _drum_is_broken: bool = false
var _spinups_started: int = 0
var _sweeps_started: int = 0
var _shots_fired: int = 0
var _target: Node3D
var _ai_velocity: Vector3 = Vector3.ZERO
var _nav_refresh_left: float = 0.0
var _whine: AudioStreamPlayer3D

@onready var _nav_agent: NavigationAgent3D = %NavAgent
@onready var _visual: BruteVisualScript = %VisualRoot as BruteVisualScript
@onready var _drum_hitbox: Node = %DrumHitbox


func _ready() -> void:
	add_to_group(GROUP_ENEMIES)
	add_to_group(GROUP_BRUTE)
	if max_health <= 0.0:
		max_health = Tune.data.brute_max_health
	super._ready()
	if body_meshes.is_empty() and _visual != null:
		body_meshes.assign(_visual.get_body_meshes())
	if _drum_hitbox != null:
		_drum_hitbox.set(&"weakpoint_id", DRUM_ID)
		_drum_hitbox.set(&"break_health", Tune.data.brute_drum_break_damage)
		_drum_hitbox.set(&"stays_weakpoint_when_broken", true)
		_drum_hitbox.connect(&"weakpoint_broken", _on_drum_hitbox_broken)
	_whine = AudioStreamPlayer3D.new()
	_whine.name = "SpinupWhine"
	_whine.stream = BruteWhineScript.build(Tune.data.brute_gatling_spinup_s)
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
		if not is_instance_valid(_target):
			_target = _find_player_target()
	super._physics_process(delta)
	if _visual != null:
		var speed_ratio: float = 0.0
		if not is_dead:
			speed_ratio = Vector2(velocity.x, velocity.z).length() / maxf(0.1, Tune.data.brute_walk_speed)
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


## True while the gatling is spooling up (white-hot tell). Never parryable.
func is_spinning_up() -> bool:
	return _state == State.SPINUP


func is_sweeping() -> bool:
	return _state == State.SWEEP


## The Brute's gatling attack is never parryable (D-001).
func is_parryable() -> bool:
	return false


func get_spinups_started() -> int:
	return _spinups_started


func get_sweeps_started() -> int:
	return _sweeps_started


func get_shots_fired() -> int:
	return _shots_fired


func get_drum_hitbox() -> Node:
	return _drum_hitbox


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
	match _state:
		State.WALK:
			_tick_walk(delta)
		State.SPINUP:
			_tick_spinup(delta)
		State.SWEEP:
			_tick_sweep(delta)
		_:
			_steer(Vector3.ZERO, delta)
	return _ai_velocity


func _on_damaged(_amount: float, _source: Node, is_weakpoint: bool) -> void:
	if _visual != null:
		_visual.trigger_hit_flash(is_weakpoint)


func _on_stagger_started(_duration_s: float, _extra_wp_mult: float) -> void:
	_abort_gatling()
	_state = State.STAGGERED
	_ai_velocity = Vector3.ZERO


func _on_stagger_ended() -> void:
	if not is_dead:
		_state = State.WALK


func _on_died(_source: Node, by_weakpoint: bool) -> void:
	_abort_gatling()
	_state = State.DEAD
	_ai_velocity = Vector3.ZERO
	if _visual != null:
		_visual.play_death(by_weakpoint)


func _on_drum_hitbox_broken(_weakpoint_id: StringName) -> void:
	if _drum_is_broken:
		return
	_drum_is_broken = true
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
	_cooldown_left = Tune.data.brute_gatling_cooldown_s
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

	if not _drum_is_broken and _cooldown_left <= 0.0 and dist <= tune.brute_gatling_range_m:
		if _try_begin_gatling():
			_steer(Vector3.ZERO, delta)
			return

	var desired := Vector3.ZERO
	if dist > tune.brute_hold_max_m:
		desired = _nav_dir(_target.global_position, delta, dir) * tune.brute_walk_speed
	elif dist < tune.brute_hold_min_m:
		desired = -dir * tune.brute_walk_speed * BACKOFF_SPEED_SCALE
	elif _drum_is_broken:
		# Part 1 has no melee: a Brute without its gatling just keeps walking in.
		desired = _nav_dir(_target.global_position, delta, dir) * tune.brute_walk_speed * 0.6
	_steer(desired, delta)
	if dir != Vector3.ZERO:
		_face(dir, delta, 1.0)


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
	_sweep_center_yaw = 0.0
	_sweep_offset = -_sweep_dir * deg_to_rad(tune.brute_gatling_arc_deg) * 0.5
	_sweeps_started += 1
	gatling_sweep_started.emit(_state_duration)


func _tick_sweep(delta: float) -> void:
	var tune := Tune.data
	_steer(Vector3.ZERO, delta)
	_state_timer -= delta
	var t: float = 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)
	var arc: float = deg_to_rad(tune.brute_gatling_arc_deg)
	_sweep_offset = _sweep_center_yaw + _sweep_dir * (t - 0.5) * arc
	if _visual != null:
		_visual.set_firing(true, _sweep_offset)
	_tick_left -= delta
	while _tick_left <= 0.0:
		_tick_left += tune.brute_gatling_tick_s
		_fire_tick()
	if _state_timer <= 0.0:
		_state = State.WALK
		release_attack_token()
		_cooldown_left = tune.brute_gatling_cooldown_s
		if _visual != null:
			_visual.cool_down()
		gatling_sweep_ended.emit()


func _fire_tick() -> void:
	_shots_fired += 1
	var yaw: float = rotation.y + _sweep_offset
	var hit: bool = _line_hits_target(yaw)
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


func _nav_dir(goal: Vector3, delta: float, fallback: Vector3) -> Vector3:
	if _nav_agent == null or not is_inside_tree():
		return fallback
	var nav_map: RID = _nav_agent.get_navigation_map()
	if not nav_map.is_valid() or NavigationServer3D.map_get_regions(nav_map).is_empty():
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
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var by_group: Node3D = tree.get_first_node_in_group(&"player") as Node3D
	if by_group != null:
		return by_group
	var current_scene: Node = tree.current_scene
	if current_scene != null:
		var found: Node = current_scene.find_child("Player", true, false)
		if found is Node3D:
			return found as Node3D
	return null
