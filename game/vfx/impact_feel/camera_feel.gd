class_name CameraFeel
extends Node
## Impact feel controller: spring-damped weapon recoil kick, distance-attenuated explosion
## trauma shake, and brief real-time hit-stop on weakpoint kills / Rage shots.
##
## Listens purely to `Events` (contract `event-bus`) and reads every parameter from `Tune.data`
## (contract `tuning`). Attach as a child of any `Camera3D`, assign `target_camera`, or drop
## anywhere in a scene to drive the active viewport `Camera3D` non-destructively.

const MAX_STEP_DT_S := 0.1
const MAX_SPRING_SUBSTEP_S := 1.0 / 120.0
const RECOIL_SETTLE_DEG := 0.0005
const RECOIL_SETTLE_VEL := 0.005
const TRAUMA_EPSILON := 0.0001
const MAX_HITSTOP_INTENSITY_SCALE := 1.5
const MAX_HITSTOP_DURATION_S := 0.08

const NOISE_SEED_PITCH := 1.1
const NOISE_SEED_YAW := 4.7
const NOISE_SEED_ROLL := 8.3
const NOISE_SEED_POS_X := 13.9
const NOISE_SEED_POS_Y := 19.4

## Optional explicit Camera3D target. When null, uses parent if it is a Camera3D,
## otherwise follows the active viewport Camera3D automatically.
@export var target_camera: Camera3D = null

## Player-camera mode (#650): only the trauma shake runs. No weapon recoil kick (it would rotate the
## camera the weapons aim along) and no Rage/kill hit-stop here (Hurtbox's hit-stop covers weakpoints).
@export var shake_only: bool = false

## Live telemetry values (read by HUD overlays and headless tests).
var trauma: float = 0.0
var recoil_pitch_deg: float = 0.0
var recoil_roll_deg: float = 0.0
var shake_pitch_deg: float = 0.0
var shake_yaw_deg: float = 0.0
var shake_roll_deg: float = 0.0
var shake_offset_m: Vector3 = Vector3.ZERO
var total_pitch_deg: float = 0.0
var total_yaw_deg: float = 0.0
var total_roll_deg: float = 0.0
var is_hitstop_active: bool = false
var hitstop_remaining_s: float = 0.0
var hitstop_trigger_count: int = 0
var last_event_label: String = "NEUTRAL"
var last_explosion_distance_m: float = -1.0

var _recoil_pitch_vel: float = 0.0
var _recoil_roll_vel: float = 0.0
var _recoil_stiffness: float = 625.0
var _recoil_damping: float = 45.0
var _roll_sign: float = -1.0

var _noise_time: float = 0.0
var _hitstop_cooldown_remaining_s: float = 0.0
var _pre_hitstop_time_scale: float = 1.0
var _last_ticks_usec: int = 0

var _bound_camera: Camera3D = null
var _applied_rot_rad: Vector3 = Vector3.ZERO
var _applied_pos_offset: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(&"camera_feel")
	if not Events.player_died.is_connected(_on_player_died):
		Events.player_died.connect(_on_player_died)
	_last_ticks_usec = Time.get_ticks_usec()
	_connect_events()
	_sync_bound_camera()


func _exit_tree() -> void:
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)
	_disconnect_events()
	_end_hitstop()
	_restore_camera(_bound_camera)
	_bound_camera = null


func _process(delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var unscaled_dt: float = clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, MAX_STEP_DT_S)
	_last_ticks_usec = now_usec
	step(delta, unscaled_dt)


## Advances hit-stop, recoil springs, and trauma shake by `dt` (scaled) and `unscaled_dt` (real-time).
## Called every frame from `_process()`, and callable directly in deterministic headless tests.
func step(dt: float, unscaled_dt: float = -1.0) -> void:
	var clamped_dt: float = clampf(dt, 0.0, MAX_STEP_DT_S)
	var real_dt: float = clamped_dt if unscaled_dt < 0.0 else clampf(unscaled_dt, 0.0, MAX_STEP_DT_S)
	var tune: Tuning = Tune.data

	_step_hitstop(real_dt)
	_sync_bound_camera()

	var intensity: float = maxf(tune.impact_feel_intensity, 0.0)
	if is_zero_approx(intensity):
		if is_hitstop_active:
			_end_hitstop()
		_zero_motion_state()
		_apply_to_camera()
		return

	_step_recoil(clamped_dt, tune, intensity)
	_step_trauma_shake(clamped_dt, tune, intensity)

	total_pitch_deg = recoil_pitch_deg + shake_pitch_deg
	total_yaw_deg = shake_yaw_deg
	total_roll_deg = recoil_roll_deg + shake_roll_deg

	_apply_to_camera()


## Adds clamped trauma in [0.0, 1.0]. Respects `impact_feel_intensity == 0.0`.
func add_trauma(amount: float) -> void:
	if amount <= 0.0 or Tune.data.impact_feel_intensity <= 0.0:
		return
	trauma = clampf(trauma + amount, 0.0, 1.0)


## Returns the currently driven Camera3D (explicit target, parent Camera3D, or active viewport camera).
func get_bound_camera() -> Camera3D:
	return _sync_bound_camera()


## Clears all recoil, trauma, and active hit-stop state. Restores previous camera offsets when requested.
func reset_state(restore_camera: bool = true) -> void:
	_end_hitstop()
	_hitstop_cooldown_remaining_s = 0.0
	if restore_camera:
		_restore_camera(_bound_camera)
	else:
		_applied_rot_rad = Vector3.ZERO
		_applied_pos_offset = Vector3.ZERO
	_zero_motion_state()
	_roll_sign = -1.0
	last_event_label = "NEUTRAL"
	last_explosion_distance_m = -1.0


func _connect_events() -> void:
	if not Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.connect(_on_weapon_fired)
	if not Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.connect(_on_hit_landed)
	if not Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.connect(_on_enemy_killed)
	if not Events.explosion.is_connected(_on_explosion):
		Events.explosion.connect(_on_explosion)


func _disconnect_events() -> void:
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)
	if Events.explosion.is_connected(_on_explosion):
		Events.explosion.disconnect(_on_explosion)


func _resolve_camera() -> Camera3D:
	if is_instance_valid(target_camera):
		return target_camera
	var parent_node: Node = get_parent()
	if parent_node is Camera3D:
		return parent_node as Camera3D
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			return vp.get_camera_3d()
	return null


func _sync_bound_camera() -> Camera3D:
	var resolved: Camera3D = _resolve_camera()
	if resolved != _bound_camera:
		_restore_camera(_bound_camera)
		_bound_camera = resolved
		_applied_rot_rad = Vector3.ZERO
		_applied_pos_offset = Vector3.ZERO
	return _bound_camera


func _restore_camera(cam: Camera3D) -> void:
	if is_instance_valid(cam):
		if _applied_rot_rad != Vector3.ZERO:
			cam.rotation -= _applied_rot_rad
		if _applied_pos_offset != Vector3.ZERO:
			cam.position -= _applied_pos_offset
	_applied_rot_rad = Vector3.ZERO
	_applied_pos_offset = Vector3.ZERO


func _apply_to_camera() -> void:
	if not is_instance_valid(_bound_camera):
		_applied_rot_rad = Vector3.ZERO
		_applied_pos_offset = Vector3.ZERO
		return

	# Back out previous frame's contribution first so external look input never drifts.
	if _applied_rot_rad != Vector3.ZERO:
		_bound_camera.rotation -= _applied_rot_rad
	if _applied_pos_offset != Vector3.ZERO:
		_bound_camera.position -= _applied_pos_offset

	var new_rot_rad := Vector3(
		deg_to_rad(total_pitch_deg),
		deg_to_rad(total_yaw_deg),
		deg_to_rad(total_roll_deg),
	)
	var new_pos_offset: Vector3 = shake_offset_m

	_applied_rot_rad = new_rot_rad
	_applied_pos_offset = new_pos_offset

	if _applied_rot_rad != Vector3.ZERO:
		_bound_camera.rotation += _applied_rot_rad
	if _applied_pos_offset != Vector3.ZERO:
		_bound_camera.position += _applied_pos_offset


func _zero_motion_state() -> void:
	trauma = 0.0
	recoil_pitch_deg = 0.0
	recoil_roll_deg = 0.0
	_recoil_pitch_vel = 0.0
	_recoil_roll_vel = 0.0
	shake_pitch_deg = 0.0
	shake_yaw_deg = 0.0
	shake_roll_deg = 0.0
	shake_offset_m = Vector3.ZERO
	total_pitch_deg = 0.0
	total_yaw_deg = 0.0
	total_roll_deg = 0.0


func _step_recoil(dt: float, tune: Tuning, intensity: float) -> void:
	if (
		absf(recoil_pitch_deg) < RECOIL_SETTLE_DEG
		and absf(_recoil_pitch_vel) < RECOIL_SETTLE_VEL
		and absf(recoil_roll_deg) < RECOIL_SETTLE_DEG
		and absf(_recoil_roll_vel) < RECOIL_SETTLE_VEL
	):
		recoil_pitch_deg = 0.0
		_recoil_pitch_vel = 0.0
		recoil_roll_deg = 0.0
		_recoil_roll_vel = 0.0
		return

	var remaining: float = dt
	var max_pitch: float = tune.recoil_max_pitch_deg * intensity
	var max_roll: float = tune.recoil_max_roll_deg * intensity

	while remaining > 0.0:
		var h: float = minf(remaining, MAX_SPRING_SUBSTEP_S)
		remaining -= h

		var pitch_acc: float = -_recoil_stiffness * recoil_pitch_deg - _recoil_damping * _recoil_pitch_vel
		_recoil_pitch_vel += pitch_acc * h
		recoil_pitch_deg += _recoil_pitch_vel * h
		if absf(recoil_pitch_deg) > max_pitch:
			recoil_pitch_deg = clampf(recoil_pitch_deg, -max_pitch, max_pitch)
			if signf(_recoil_pitch_vel) == signf(recoil_pitch_deg):
				_recoil_pitch_vel = 0.0

		var roll_acc: float = -_recoil_stiffness * recoil_roll_deg - _recoil_damping * _recoil_roll_vel
		_recoil_roll_vel += roll_acc * h
		recoil_roll_deg += _recoil_roll_vel * h
		if absf(recoil_roll_deg) > max_roll:
			recoil_roll_deg = clampf(recoil_roll_deg, -max_roll, max_roll)
			if signf(_recoil_roll_vel) == signf(recoil_roll_deg):
				_recoil_roll_vel = 0.0

	if absf(recoil_pitch_deg) < RECOIL_SETTLE_DEG and absf(_recoil_pitch_vel) < RECOIL_SETTLE_VEL:
		recoil_pitch_deg = 0.0
		_recoil_pitch_vel = 0.0
	if absf(recoil_roll_deg) < RECOIL_SETTLE_DEG and absf(_recoil_roll_vel) < RECOIL_SETTLE_VEL:
		recoil_roll_deg = 0.0
		_recoil_roll_vel = 0.0


func _step_trauma_shake(dt: float, tune: Tuning, intensity: float) -> void:
	if trauma <= TRAUMA_EPSILON:
		trauma = 0.0
		shake_pitch_deg = 0.0
		shake_yaw_deg = 0.0
		shake_roll_deg = 0.0
		shake_offset_m = Vector3.ZERO
		return

	trauma = maxf(trauma - tune.shake_trauma_decay_per_s * dt, 0.0)
	if trauma <= TRAUMA_EPSILON:
		trauma = 0.0
		shake_pitch_deg = 0.0
		shake_yaw_deg = 0.0
		shake_roll_deg = 0.0
		shake_offset_m = Vector3.ZERO
		return

	_noise_time += dt * tune.shake_noise_freq_hz
	var shake: float = pow(trauma, tune.shake_trauma_power) * intensity

	shake_pitch_deg = _coherent_noise(_noise_time, NOISE_SEED_PITCH) * tune.shake_max_pitch_deg * shake
	shake_yaw_deg = _coherent_noise(_noise_time, NOISE_SEED_YAW) * tune.shake_max_yaw_deg * shake
	shake_roll_deg = _coherent_noise(_noise_time, NOISE_SEED_ROLL) * tune.shake_max_roll_deg * shake
	shake_offset_m = Vector3(
		_coherent_noise(_noise_time, NOISE_SEED_POS_X) * tune.shake_max_offset_m * shake,
		_coherent_noise(_noise_time, NOISE_SEED_POS_Y) * tune.shake_max_offset_m * shake,
		0.0,
	)


func _step_hitstop(real_dt: float) -> void:
	if _hitstop_cooldown_remaining_s > 0.0:
		_hitstop_cooldown_remaining_s = maxf(_hitstop_cooldown_remaining_s - real_dt, 0.0)

	if not is_hitstop_active:
		return

	hitstop_remaining_s -= real_dt
	if hitstop_remaining_s <= 0.0:
		_end_hitstop()


func _request_hitstop(base_duration_s: float) -> void:
	if shake_only:
		return
	var tune: Tuning = Tune.data
	var intensity: float = maxf(tune.impact_feel_intensity, 0.0)
	if intensity <= 0.0 or base_duration_s <= 0.0:
		return

	var duration_s: float = clampf(
		base_duration_s * clampf(intensity, 0.0, MAX_HITSTOP_INTENSITY_SCALE),
		0.0,
		MAX_HITSTOP_DURATION_S,
	)
	if duration_s <= 0.0:
		return

	if is_hitstop_active:
		# Anti-stacking: multi-pellet hits never add durations; at most upgrade to the stronger hit ceiling.
		hitstop_remaining_s = maxf(hitstop_remaining_s, duration_s)
		return

	if _hitstop_cooldown_remaining_s > 0.0:
		return

	_pre_hitstop_time_scale = Hurtbox.base_time_scale() if Hurtbox.base_time_scale() > 0.0 else 1.0
	is_hitstop_active = true
	hitstop_remaining_s = duration_s
	_hitstop_cooldown_remaining_s = tune.hitstop_cooldown_s
	Hurtbox.begin_slow(clampf(tune.hitstop_time_scale, 0.01, 1.0))
	hitstop_trigger_count += 1


## Death: nothing may keep the game slow into the death screen or the restart.
func _on_player_died() -> void:
	is_hitstop_active = false
	hitstop_remaining_s = 0.0
	Hurtbox.reset_time_scale()


func _end_hitstop() -> void:
	if not is_hitstop_active:
		return
	Hurtbox.end_slow()
	is_hitstop_active = false
	hitstop_remaining_s = 0.0


func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	var tune: Tuning = Tune.data
	var intensity: float = maxf(tune.impact_feel_intensity, 0.0)
	if intensity <= 0.0:
		return
	if shake_only:
		if mode == &"volley":
			add_trauma(tune.recoil_volley_trauma)
		return

	var pitch_deg: float = 0.0
	var roll_deg: float = 0.0
	var stiffness: float = _recoil_stiffness
	var damping: float = _recoil_damping
	var extra_trauma: float = 0.0

	match mode:
		&"pistol":
			pitch_deg = tune.recoil_pistol_pitch_deg * intensity
			roll_deg = tune.recoil_pistol_roll_deg * intensity
			stiffness = tune.recoil_pistol_stiffness
			damping = tune.recoil_pistol_damping
			last_event_label = "PISTOL KICK"
		&"rifle":
			pitch_deg = tune.recoil_rifle_pitch_deg * intensity
			roll_deg = tune.recoil_rifle_roll_deg * intensity
			stiffness = tune.recoil_rifle_stiffness
			damping = tune.recoil_rifle_damping
			last_event_label = "RIFLE KICK"
		&"volley":
			pitch_deg = tune.recoil_volley_pitch_deg * intensity
			roll_deg = tune.recoil_volley_roll_deg * intensity
			stiffness = tune.recoil_volley_stiffness
			damping = tune.recoil_volley_damping
			extra_trauma = tune.recoil_volley_trauma
			last_event_label = "VOLLEY KICK"
		_:
			return

	_recoil_stiffness = stiffness
	_recoil_damping = damping
	_roll_sign = -_roll_sign

	_recoil_pitch_vel += _impulse_for_peak(pitch_deg, stiffness, damping)
	_recoil_roll_vel += _impulse_for_peak(roll_deg, stiffness, damping) * _roll_sign

	if extra_trauma > 0.0:
		add_trauma(extra_trauma)


func _on_hit_landed(
	_target: Node,
	_point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	# Zero-damage geometry impacts (walls/floors) never trigger weakpoint hit-stop or hit trauma.
	if damage <= 0.0:
		return

	var tune: Tuning = Tune.data
	if is_weakpoint:
		add_trauma(tune.shake_hit_weakpoint_trauma)

	if is_rage_shot:
		add_trauma(tune.shake_hit_rage_trauma)
		var duration_s: float = tune.hitstop_rage_weakpoint_s if is_weakpoint else tune.hitstop_rage_shot_s
		last_event_label = "RAGE WEAKPOINT HIT-STOP" if is_weakpoint else "RAGE SHOT HIT-STOP"
		_request_hitstop(duration_s)


func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	if not by_weakpoint:
		return
	var tune: Tuning = Tune.data
	add_trauma(tune.shake_hit_weakpoint_trauma)
	last_event_label = "WEAKPOINT KILL HIT-STOP"
	_request_hitstop(tune.hitstop_weakpoint_kill_s)


func _on_explosion(origin: Vector3, radius: float, force: float, _source: Node) -> void:
	var tune: Tuning = Tune.data
	if tune.impact_feel_intensity <= 0.0:
		return

	var cam: Camera3D = _sync_bound_camera()
	var listener_pos: Vector3 = cam.global_position if is_instance_valid(cam) else Vector3.ZERO
	var distance_m: float = listener_pos.distance_to(origin)
	var max_range_m: float = maxf(radius * tune.shake_explosion_range_mult, tune.shake_explosion_min_range_m)
	last_explosion_distance_m = distance_m

	if distance_m >= max_range_m:
		return

	var normalized_dist: float = clampf(distance_m / max_range_m, 0.0, 1.0)
	var falloff: float = pow(1.0 - normalized_dist, tune.shake_explosion_falloff_exp)
	var ref_force: float = maxf(tune.shake_explosion_ref_force, 0.001)
	var force_scale: float = clampf(
		force / ref_force,
		tune.shake_explosion_force_min_scale,
		tune.shake_explosion_force_max_scale,
	)
	var added_trauma: float = tune.shake_explosion_base_trauma * falloff * force_scale
	if added_trauma > 0.0:
		add_trauma(added_trauma)
		last_event_label = "EXPLOSION SHAKE (%.1f m)" % distance_m


static func _impulse_for_peak(target_deg: float, stiffness: float, damping: float) -> float:
	if is_zero_approx(target_deg) or stiffness <= 0.0:
		return 0.0
	var omega: float = sqrt(stiffness)
	var zeta: float = clampf(damping / (2.0 * omega), 0.01, 4.0)
	var peak_factor: float = 0.36787944
	if zeta < 0.999:
		var root: float = sqrt(1.0 - zeta * zeta)
		peak_factor = exp(-zeta * acos(zeta) / root)
	elif zeta > 1.001:
		var root: float = sqrt(zeta * zeta - 1.0)
		var t_peak_omega: float = log((zeta + root) / (zeta - root)) / (2.0 * root)
		peak_factor = exp(-zeta * t_peak_omega) * sinh(root * t_peak_omega) / root
	return target_deg * omega / maxf(peak_factor, 0.01)


static func _coherent_noise(t: float, seed_offset: float) -> float:
	var p: float = t + seed_offset
	return (
		sin(p) * 0.52
		+ sin(p * 2.17 + 1.3) * 0.31
		+ sin(p * 3.73 + 2.7) * 0.17
	)
