class_name Player
extends CharacterBody3D
## First-person controller: run, jump, air control, launches, momentum, mouse look.
## Right-stick look, aim assist and vibration live in the `Look` child (`res://player/look/`).
## Every gameplay number comes from `Tune.data` (contract `tuning`), every input from contract `input-actions`.
## Contract `player-motion`: abilities live under `Player/Abilities`, call `launch()`, or set `motion_locked`.

const ProgressScript := preload("res://player/progress.gd")
const HOP_EPSILON_S := 0.0001

## Hang Time caught the fall (`WorldSfx` sounds it).
signal hang_time_started()

## False while dead: no moving, looking or jumping.
var input_enabled: bool = true
## True while an ability (e.g. grapple or dash) owns motion: skips normal WASD, jump, gravity and
## `move_and_slide()`. The ability that sets it drives the player and must clear it when done.
## Mouse and stick look still work.
var motion_locked: bool = false

## Contract `player-airborne`: cleared on landing; for once-per-jump/grapple effects.
var air_actions_used: Dictionary = {}

var _launch_airborne: bool = false
var _hang_left: float = 0.0
var _cause: StringName = &"ground"
var _air_time_s: float = 0.0
var _ground_excess_rate: float = 0.0
## True from a blast launch until landing, even if a grapple re-labels the flight (Return Charge reads it).
var _blast_in_flight := false
var _coyote_left_s: float = 0.0  # time left to still jump after walking off a ledge
var _jump_buffer_left_s: float = 0.0  # a jump pressed this recently fires on landing
## Landing hop (D-009 a): armed by a grapple or blast flight, open for `grapple_hop_window_s` after it lands.
var _hop_armed := false
var _hop_left_s: float = 0.0
var _hop_velocity := Vector3.ZERO  # horizontal velocity at touchdown
## Feet height at the last physics tick on a floor; NAN until first known. Falling `player_fall_death_depth_m` below it kills.
var _last_floor_y: float = NAN

@onready var _camera: Camera3D = %Camera


func _ready() -> void:
	ProgressScript.shared()  # listens for level_completed from here on
	_camera.position.y = Tune.data.player_eye_height_m
	_camera.fov = Tune.data.player_fov_deg
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.grapple_started.connect(_on_grapple_started)
	Events.player_respawned.connect(_clear_air)
	Events.player_respawned.connect(func() -> void: _last_floor_y = global_position.y)
	Events.hit_landed.connect(_on_hit_landed)


func _on_hit_landed(_target: Node, _point: Vector3, _normal: Vector3, _damage: float, is_weakpoint: bool, _rage: bool) -> void:
	if is_weakpoint:
		try_hang_time()


func _on_grapple_started(_point: Node3D) -> void:
	air_actions_used.erase(&"hang_time") # Hang Time is once per jump or grapple (#1563)
	_begin_air(&"grapple")


func _clear_air() -> void:
	_blast_in_flight = false
	_cause = &"ground"
	_air_time_s = 0.0
	_hang_left = 0.0
	_hop_armed = false
	_hop_left_s = 0.0
	air_actions_used.clear()


func _begin_air(cause: StringName) -> void:
	_hop_left_s = 0.0  # in the air again: the window is gone
	if cause == &"grapple" or cause == &"blast":
		_hop_armed = true
		_jump_buffer_left_s = 0.0  # a press from before the pull or blast never becomes the hop
	if cause == &"blast":
		_blast_in_flight = true
	if _cause == &"ground":
		_air_time_s = 0.0
		_cause = cause
	elif cause != &"other":
		_cause = cause  # a later jump/grapple/blast re-labels the flight; a plain fall or dash doesn't


## Contract `player-airborne`: `&"ground"`, `&"jump"`, `&"grapple"`, `&"blast"` or `&"other"`.
func airborne_cause() -> StringName:
	return _cause


## True if this airborne stretch included a blast jump (survives a grapple re-label).
func blasted_this_flight() -> bool:
	return _blast_in_flight


## Skyline Hang Time (D-005 A §3): a weakpoint hit in the air stops the fall for `skill_hang_time_s`,
## once per jump or grapple (`air_actions_used`). No invulnerability. Returns true if it started.
func try_hang_time() -> bool:
	if _cause == &"ground" or motion_locked or air_actions_used.has(&"hang_time"):
		return false
	if not Skills.owns(&"hang_time"):
		return false
	if velocity.y > 0.0:
		return false # it stops a fall, never a rise: the jump keeps going and the use is kept (#1563)
	air_actions_used[&"hang_time"] = true
	_hang_left = Tune.data.skill_hang_time_s
	velocity.y = 0.0
	hang_time_started.emit()
	return true


func _track_air(delta: float, left_ground_now: bool) -> void:
	if _cause != &"ground":
		_air_time_s += delta
	if left_ground_now:
		return
	if is_on_floor():
		if _cause != &"ground":
			var landed_cause: StringName = _cause
			var air_time: float = _air_time_s
			var armed: bool = _hop_armed
			_clear_air()
			if armed:
				_hop_velocity = Vector3(velocity.x, 0.0, velocity.z)
				_hop_left_s = Tune.data.grapple_hop_window_s
			Events.player_landed.emit(landed_cause, global_position, air_time)
	elif _cause == &"ground":
		_begin_air(&"other")


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# screen_relative: unscaled pixels, so sensitivity doesn't change with the window size
		var motion: Vector2 = (event as InputEventMouseMotion).screen_relative
		mouse_look(motion)
	elif event is InputEventMouseButton and event.is_pressed():
		# web builds only capture on a click
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if motion_locked:
		_ground_excess_rate = 0.0
		if _cause != &"ground":
			_air_time_s += delta
		return

	var tune := Tune.data
	var launched_up: bool = _launch_airborne
	var left_ground_now: bool = launched_up
	_launch_airborne = false
	var grounded: bool = is_on_floor() and not launched_up
	var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") \
			if input_enabled else Vector2.ZERO
	var wish: Vector3 = Basis(Vector3.UP, rotation.y) * Vector3(input.x, 0.0, input.y)

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var step: float = tune.player_run_speed / tune.player_accel_s * delta
	if grounded:
		flat = _step_ground_velocity(flat, wish, tune, step, delta)
	else:
		_ground_excess_rate = 0.0
		if input != Vector2.ZERO:
			flat = _step_air_velocity(flat, wish, tune, step)
	velocity.x = flat.x
	velocity.z = flat.z

	# coyote time and jump buffer: forgiveness for a jump 1-2 frames off; never a double jump,
	# and a grapple release or blast flight keeps its old behaviour (launch()/jump zero the coyote)
	if grounded:
		_coyote_left_s = tune.coyote_time_s
	else:
		_coyote_left_s = maxf(0.0, _coyote_left_s - delta)
	_jump_buffer_left_s = maxf(0.0, _jump_buffer_left_s - delta)
	var hop: bool = _hop_left_s > HOP_EPSILON_S
	_hop_left_s = maxf(0.0, _hop_left_s - delta)
	if input_enabled and Input.is_action_just_pressed(&"jump") \
			and _cause != &"grapple" and _cause != &"blast":
		_jump_buffer_left_s = tune.jump_buffer_s
	if input_enabled and _jump_buffer_left_s > 0.0 and (grounded or _coyote_left_s > 0.0):
		velocity.y = sqrt(2.0 * tune.player_gravity_mps2 * tune.player_jump_height_m)
		grounded = false
		_coyote_left_s = 0.0
		_jump_buffer_left_s = 0.0
		_ground_excess_rate = 0.0
		if hop:
			_apply_hop(tune)
			_begin_air(&"grapple")  # the hop is grapple air (Hang Time, Wind Loader, Hawk)
			_hop_armed = false  # once per pull or blast: its landing decays as usual
		else:
			_begin_air(&"jump")
		left_ground_now = true

	# half the gravity before moving and half after, so the apex matches jump/launch physics at any tick rate
	var half_fall: float = 0.0 if grounded else tune.player_gravity_mps2 * delta * 0.5
	if _hang_left > 0.0:
		_hang_left -= delta
		half_fall = 0.0
		velocity.y = 0.0
	velocity.y -= half_fall
	var saved_snap: float = floor_snap_length
	if launched_up:
		floor_snap_length = 0.0
	move_and_slide()
	if launched_up:
		floor_snap_length = saved_snap
	if _hop_left_s > 0.0 and is_on_wall():
		# a wall took the speed: the hop must not give it back
		_hop_velocity = _hop_velocity.limit_length(Vector2(velocity.x, velocity.z).length())
	if not is_on_floor() and not is_on_ceiling():
		velocity.y -= half_fall
	_track_air(delta, left_ground_now)
	_check_fall_death()


## Gives back the touchdown speed the ground took during the window, up to the grapple's top exit speed.
func _apply_hop(tune: Tuning) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = minf(maxf(flat.length(), _hop_velocity.length()), top_grapple_exit_speed(tune))
	var dir: Vector3 = flat.normalized() if flat.length() > 0.01 else _hop_velocity.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed


## Exit speed of the longest grapple pull (about 18.5 m/s).
static func top_grapple_exit_speed(tune: Tuning) -> float:
	var pull_s: float = clampf(
			tune.grapple_pull_time_s * tune.grapple_range_m / maxf(tune.grapple_ref_distance_m, 0.01),
			tune.grapple_min_pull_time_s, tune.grapple_max_pull_time_s)
	var arrival: float = tune.grapple_arrival_speed_ratio * tune.grapple_range_m / maxf(pull_s, 0.01)
	return maxf(arrival * tune.grapple_exit_speed_scale, tune.grapple_exit_speed_min_mps)


## Dies through the normal path once the feet are `player_fall_death_depth_m` below the last floor stood on.
func _check_fall_death() -> void:
	if is_on_floor() or is_nan(_last_floor_y):
		_last_floor_y = global_position.y
		return
	var health: Node = get_node_or_null(^"Health")
	if health == null or health.is_dead:
		return
	if _last_floor_y - global_position.y > Tune.data.player_fall_death_depth_m:
		health.apply_damage(health.health, null)


## Contract `player-motion`: sets player velocity directly; pointing upward lifts off the floor this frame.
## `cause` (contract `player-airborne`): `&"grapple"`, `&"blast"` or the default `&"other"`.
func launch(launch_velocity: Vector3, cause: StringName = &"other") -> void:
	velocity = launch_velocity
	_coyote_left_s = 0.0
	_hang_left = 0.0
	_launch_airborne = launch_velocity.y > 0.0
	if _launch_airborne or not is_on_floor() or cause != &"other":
		_begin_air(cause)
	_ground_excess_rate = 0.0


## Contract `damage`: whatever hits the body hurts the `Health` child.
func apply_damage(amount: float, source: Node) -> void:
	if not $Abilities/Parry.intercept(amount, source):
		$Health.apply_damage(amount, source)


## Forwards satchel pickups (#127) to `Player/Abilities/Satchel`. Returns count actually added.
func add_satchels(amount: int) -> int:
	var satchel: Node = get_node_or_null(^"Abilities/Satchel")
	if satchel != null and satchel.has_method(&"add_satchels"):
		return int(satchel.call(&"add_satchels", amount))
	return 0


## Mouse motion in pixels turns the view; Invert Y flips the pitch.
func mouse_look(motion: Vector2) -> void:
	var pitch: float = motion.y if Tune.data.look_invert_y else -motion.y
	look(Vector2(motion.x, pitch) * Tune.data.player_mouse_sensitivity_deg)


## Turns by `degrees` (x: right, y: up). Yaw turns the body, pitch only the camera.
func look(degrees: Vector2) -> void:
	rotation.y = wrapf(rotation.y - deg_to_rad(degrees.x), -PI, PI)
	var limit: float = deg_to_rad(Tune.data.player_pitch_limit_deg)
	_camera.rotation.x = clampf(_camera.rotation.x + deg_to_rad(degrees.y), -limit, limit)


func _step_ground_velocity(flat: Vector3, wish: Vector3, tune: Tuning, step: float, delta: float) -> Vector3:
	var speed: float = flat.length()
	if speed <= tune.player_run_speed:
		_ground_excess_rate = 0.0
		return flat.move_toward(wish * tune.player_run_speed, step)
	var excess: float = speed - tune.player_run_speed
	if _ground_excess_rate <= 0.0:
		_ground_excess_rate = excess / maxf(tune.player_momentum_ground_decay_s, 0.001)
	var next_speed: float = maxf(tune.player_run_speed, speed - _ground_excess_rate * delta)
	var dir: Vector3 = flat / speed
	var wish_mag: float = wish.length()
	if wish_mag > 0.0001:
		var wish_dir: Vector3 = wish / wish_mag
		if dir.dot(wish_dir) >= -0.999:
			var max_turn: float = (step * wish_mag) / speed
			var angle: float = dir.signed_angle_to(wish_dir, Vector3.UP)
			dir = dir.rotated(Vector3.UP, clampf(angle, -max_turn, max_turn))
	if next_speed <= tune.player_run_speed:
		_ground_excess_rate = 0.0
	return dir * next_speed


func _step_air_velocity(flat: Vector3, wish: Vector3, tune: Tuning, step: float) -> Vector3:
	var air_step: float = step * tune.player_air_control
	var speed: float = flat.length()
	if speed <= tune.player_run_speed:
		return flat.move_toward(wish * tune.player_run_speed, air_step)
	var wish_mag: float = wish.length()
	if wish_mag <= 0.0001:
		return flat
	var cur_dir: Vector3 = flat / speed
	var wish_dir: Vector3 = wish / wish_mag
	if cur_dir.dot(wish_dir) < -0.999:
		return flat
	var max_turn: float = (air_step * wish_mag) / speed
	var angle: float = cur_dir.signed_angle_to(wish_dir, Vector3.UP)
	return flat.rotated(Vector3.UP, clampf(angle, -max_turn, max_turn))
