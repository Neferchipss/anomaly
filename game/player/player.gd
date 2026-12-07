class_name Player
extends CharacterBody3D
## First-person controller: run, jump, air control, mouse and right-stick look.
## Every gameplay number comes from `Tune.data` (contract `tuning`), every input from contract `input-actions`.

## False while dead: no moving, looking or jumping.
var input_enabled: bool = true

@onready var _camera: Camera3D = %Camera


func _ready() -> void:
	_camera.position.y = Tune.data.player_eye_height_m
	_camera.fov = Tune.data.player_fov_deg
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# screen_relative: unscaled pixels, so sensitivity doesn't change with the window size
		var motion: Vector2 = (event as InputEventMouseMotion).screen_relative
		look(Vector2(motion.x, -motion.y) * Tune.data.player_mouse_sensitivity_deg)
	elif event is InputEventMouseButton and event.is_pressed():
		# web builds only capture on a click
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_down", &"look_up")
	if input_enabled and stick != Vector2.ZERO:
		look(stick * Tune.data.player_stick_look_speed_deg * delta)


func _physics_process(delta: float) -> void:
	var tune := Tune.data
	var grounded: bool = is_on_floor()
	var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") \
			if input_enabled else Vector2.ZERO
	var wish: Vector3 = Basis(Vector3.UP, rotation.y) * Vector3(input.x, 0.0, input.y)

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var step: float = tune.player_run_speed / tune.player_accel_s * delta
	if grounded:
		flat = flat.move_toward(wish * tune.player_run_speed, step)
	elif input != Vector2.ZERO:
		# in the air only input steers; speed gained from a launch is never braked
		var top: float = maxf(tune.player_run_speed, flat.length())
		flat = flat.move_toward(wish * top, step * tune.player_air_control)
	velocity.x = flat.x
	velocity.z = flat.z

	if grounded and input_enabled and Input.is_action_just_pressed(&"jump"):
		velocity.y = sqrt(2.0 * tune.player_gravity_mps2 * tune.player_jump_height_m)
		grounded = false

	# half the gravity before moving and half after, so the apex matches the jump height at any tick rate
	var half_fall: float = 0.0 if grounded else tune.player_gravity_mps2 * delta * 0.5
	velocity.y -= half_fall
	move_and_slide()
	if not is_on_floor() and not is_on_ceiling():
		velocity.y -= half_fall


## Contract `damage`: whatever hits the body hurts the `Health` child.
func apply_damage(amount: float, source: Node) -> void:
	$Health.apply_damage(amount, source)


## Turns by `degrees` (x: right, y: up). Yaw turns the body, pitch only the camera.
func look(degrees: Vector2) -> void:
	rotation.y = wrapf(rotation.y - deg_to_rad(degrees.x), -PI, PI)
	var limit: float = deg_to_rad(Tune.data.player_pitch_limit_deg)
	_camera.rotation.x = clampf(_camera.rotation.x + deg_to_rad(degrees.y), -limit, limit)
