extends Node3D
## Dev only: play it by hand in `test_arena.tscn`, or run with `-- --autoplay` to record
## a mid-air chain of two grapples for the proof clip (`game/tools/shots/task-146.json`).
## Add `--chain3` for a three-hook chain with each next press made mid-pull (`task-724.json`).

const AIM_SPEED_DEG_S := 240.0
const FIRST_LOCK_HOLD_S := 0.45
const SECOND_LOCK_HOLD_S := 0.18
const POST_CHAIN_PITCH_DEG := -8.0
const FLICK_SPEED_DEG_S := 600.0
## Seconds into a pull before the demo presses for the next hook (so the lock-on reads).
const QUEUE_PRESS_AFTER_S := 0.08

var _autoplay: bool = "--autoplay" in OS.get_cmdline_user_args()
var _chain3: bool = "--chain3" in OS.get_cmdline_user_args()
var _stage: int = 0
var _stage_time: float = 0.0
var _chains: int = 0
var _release_grapple_next: bool = false
## `_chains` value the chain3 demo last pressed on: one press per pull (re-pressing every tick
## hides it, since a scripted press only reads as just-pressed on the next physics tick).
var _pressed_on_chain: int = 0
var _last_exit_speed: float = 0.0

@onready var _player: Player = $Player
@onready var _camera: Camera3D = $Player/Camera
@onready var _grapple: Node = $Player/Abilities/Grapple
@onready var _point_1: Node3D = $TestArena/GrapplePoints/GrappleMidSwing
@onready var _point_2: Node3D = $TestArena/GrapplePoints/GrappleFarPlatform
@onready var _point_3: Node3D = $TestArena/GrapplePoints/GrappleHighVantage
@onready var _readout: Label = %Readout


func _ready() -> void:
	Events.grapple_started.connect(_on_grapple_started)
	Events.grapple_ended.connect(_on_grapple_ended)
	if _autoplay:
		start_autoplay()


## Enables the three-hook chain with early presses (`-- --autoplay --chain3`).
func start_chain3() -> void:
	_chain3 = true
	start_autoplay()


## Enables the deterministic two-grapple chain demo (used by `-- --autoplay` and headless tests).
func start_autoplay() -> void:
	_autoplay = true
	_pressed_on_chain = 0
	_stage = 0
	_stage_time = 0.0
	# Start aimed just below point 1 so the initial lock-on reads cleanly on frame 1.
	_snap_aim_toward(_point_1.global_position, Vector2(0.0, -3.0))


func _exit_tree() -> void:
	if _release_grapple_next:
		Input.action_release(&"grapple")
	if Events.grapple_started.is_connected(_on_grapple_started):
		Events.grapple_started.disconnect(_on_grapple_started)
	if Events.grapple_ended.is_connected(_on_grapple_ended):
		Events.grapple_ended.disconnect(_on_grapple_ended)


func _physics_process(delta: float) -> void:
	if _release_grapple_next:
		Input.action_release(&"grapple")
		_release_grapple_next = false

	if _autoplay:
		if _chain3:
			_drive_chain3(delta)
		else:
			_drive(delta)

	_update_readout()


func _drive(delta: float) -> void:
	_stage_time += delta
	match _stage:
		0:
			# Frame 1: acquire point 1, show acid-green highlight + HUD prompt, then fire grapple #1.
			_turn_toward(_point_1.global_position, delta, AIM_SPEED_DEG_S)
			if _stage_time >= FIRST_LOCK_HOLD_S and _grapple.get(&"current_target") == _point_1:
				_press_grapple()
				_stage = 1
				_stage_time = 0.0
		1:
			# Pulling toward point 1 along arc.
			_turn_toward(_point_1.global_position, delta, AIM_SPEED_DEG_S * 0.5)
		2:
			# Airborne after pull #1: swing view onto point 2, hold highlight briefly, then chain grapple #2.
			_turn_toward(_point_2.global_position, delta, AIM_SPEED_DEG_S)
			if _grapple.get(&"current_target") == _point_2:
				if _stage_time >= SECOND_LOCK_HOLD_S:
					_press_grapple()
					_stage = 3
					_stage_time = 0.0
			else:
				_stage_time = 0.0
		3:
			# Pulling toward point 2 mid-air along arc.
			_turn_toward(_point_2.global_position, delta, AIM_SPEED_DEG_S * 0.5)
		4:
			# Launched off point 2 with preserved momentum: ease pitch slightly down to show height + flight.
			var cur_pitch_deg: float = rad_to_deg(_camera.rotation.x)
			var pitch_delta: float = clampf(
					POST_CHAIN_PITCH_DEG - cur_pitch_deg,
					-AIM_SPEED_DEG_S * 0.35 * delta,
					AIM_SPEED_DEG_S * 0.35 * delta)
			_player.look(Vector2(0.0, pitch_delta))


## Hook 1 from the ground, then flick to the next hook and press while still being pulled.
func _drive_chain3(delta: float) -> void:
	_stage_time += delta
	var points: Array[Node3D] = [_point_1, _point_2, _point_3]
	if _chains == 0:
		_turn_toward(_point_1.global_position, delta, AIM_SPEED_DEG_S)
		if _stage_time >= FIRST_LOCK_HOLD_S and _grapple.get(&"current_target") == _point_1:
			_press_grapple()
			_stage_time = 0.0
		return
	if _chains >= points.size():
		return
	var next: Node3D = points[_chains]
	_turn_toward(next.global_position, delta, FLICK_SPEED_DEG_S)
	if _grapple.call(&"is_pulling") and _stage_time >= QUEUE_PRESS_AFTER_S \
			and _grapple.get(&"current_target") == next and _pressed_on_chain != _chains:
		_pressed_on_chain = _chains
		_press_grapple()


func _press_grapple() -> void:
	Input.action_press(&"grapple")
	_release_grapple_next = true


func _snap_aim_toward(world_pos: Vector3, offset_deg: Vector2 = Vector2.ZERO) -> void:
	var to: Vector3 = (world_pos - _camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z) + deg_to_rad(offset_deg.x)
	_camera.rotation.x = asin(clampf(to.y, -1.0, 1.0)) + deg_to_rad(offset_deg.y)


func _turn_toward(world_pos: Vector3, delta: float, max_deg_s: float) -> void:
	var to: Vector3 = (world_pos - _camera.global_position).normalized()
	var target_yaw: float = atan2(-to.x, -to.z)
	var target_pitch: float = asin(clampf(to.y, -1.0, 1.0))
	var yaw_diff_deg: float = rad_to_deg(angle_difference(_player.rotation.y, target_yaw))
	var pitch_diff_deg: float = rad_to_deg(target_pitch - _camera.rotation.x)
	var step: float = max_deg_s * delta
	# Player.look(x) subtracts x from rotation.y, so negate yaw_diff_deg.
	_player.look(Vector2(
			clampf(-yaw_diff_deg, -step, step),
			clampf(pitch_diff_deg, -step, step)))


func _update_readout() -> void:
	var horiz_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var state: String = "PULLING #%d" % _chains if _grapple.call(&"is_pulling") else (
		"LOCKED" if _grapple.get(&"current_target") != null else (
			"AIRBORNE" if not _player.is_on_floor() else "GROUNDED"
		)
	)
	if _grapple.get(&"queued_point") != null:
		state += " | NEXT HOOK QUEUED"
	_readout.text = "GRAPPLE DEMO — %s (chains: %d)\nspeed %4.1f m/s | last exit %4.1f m/s | height %4.2f m" % [
		state, _chains, horiz_speed, _last_exit_speed, _player.global_position.y
	]


func _on_grapple_started(_point: Node3D) -> void:
	_chains += 1
	if _chain3:
		_stage_time = 0.0


func _on_grapple_ended() -> void:
	var exit_vel: Vector3 = _grapple.get(&"last_exit_velocity")
	_last_exit_speed = Vector2(exit_vel.x, exit_vel.z).length()
	if _autoplay and not _chain3:
		if _stage == 1:
			_stage = 2
			_stage_time = 0.0
		elif _stage == 3:
			_stage = 4
			_stage_time = 0.0
