extends Node
## Right-stick look (child `Player/Look`): deadzones, response curve, and which input device is
## in use. Aim assist (child `AimAssist`) is applied only while the last device used was a gamepad;
## mouse look never comes through here (`Player` handles it).
## Every number is read live from `Tune.data`, so an options screen can change it at any time.

enum ResponseCurve { LINEAR, EXPONENTIAL }

const AimAssistScript := preload("res://player/look/aim_assist.gd")

## Last device used was a gamepad.
var using_gamepad: bool = false
## Joypad id of that gamepad, for vibration.
var gamepad_id: int = 0

@onready var _player: Player = get_parent() as Player
@onready var _camera: Camera3D = _player.get_node("Camera") as Camera3D
@onready var _assist: AimAssistScript = $AimAssist


func _ready() -> void:
	# the device is still tracked in a paused menu
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.is_pressed():
		using_gamepad = true
		gamepad_id = event.device
	elif event is InputEventJoypadMotion:
		# the threshold keeps a drifting stick from taking over from the mouse
		if absf((event as InputEventJoypadMotion).axis_value) >= Tune.data.look_device_axis_threshold:
			using_gamepad = true
			gamepad_id = event.device
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		using_gamepad = false


func _process(delta: float) -> void:
	if get_tree().paused or not _player.input_enabled:
		_assist.clear()
		return
	update(delta)


## One frame of stick look and aim assist.
func update(delta: float) -> void:
	var tune := Tune.data
	# raw: the action deadzones in project.godot would cut each axis before ours
	var raw := Vector2(
			Input.get_action_raw_strength(&"look_right") - Input.get_action_raw_strength(&"look_left"),
			Input.get_action_raw_strength(&"look_up") - Input.get_action_raw_strength(&"look_down"))
	var stick: Vector2 = shape_stick(raw, tune.look_stick_deadzone_inner, tune.look_stick_deadzone_outer,
			tune.look_stick_curve, tune.look_stick_exponent)
	var turn: Vector2 = stick * tune.player_stick_look_speed_deg * delta
	if tune.look_invert_y:
		turn.y = -turn.y
	if not using_gamepad:
		_assist.clear()
	else:
		var gun: Node = _camera.get_node_or_null(^"MultiF")
		_assist.weapon_mode = gun.call(&"current_mode") if gun != null else &""
		_assist.scan(_camera, _player)
		turn *= _assist.look_scale()
		# only while the player is steering: the aim never moves on its own
		var moving: bool = Input.get_vector(
				&"move_left", &"move_right", &"move_forward", &"move_back") != Vector2.ZERO
		if stick != Vector2.ZERO or moving:
			turn += _assist.pull(_camera, delta)
	if turn != Vector2.ZERO:
		_player.look(turn)


## Radial deadzones and response curve. `inner` is ignored around the centre, `outer` is the rim
## that already counts as full deflection. The result keeps the stick's direction, length 0 to 1.
static func shape_stick(raw: Vector2, inner: float, outer: float, curve: int, exponent: float) -> Vector2:
	var length: float = raw.length()
	if length <= inner or length <= 0.0:
		return Vector2.ZERO
	var span: float = maxf(1.0 - outer - inner, 0.001)
	var t: float = clampf((length - inner) / span, 0.0, 1.0)
	if curve == ResponseCurve.EXPONENTIAL:
		t = pow(t, exponent)
	return raw / length * t
