extends Node3D
## Dev only (#727): one 5 m grapple from a standstill that carries into a run.
## Record with `-- --autoplay` (`game/tools/shots/task-727.json`).

const PRESS_AT_S := 0.6
const RUN_PITCH_DEG := -6.0

var _time: float = 0.0
var _pressed: bool = false
var _last_exit: float = 0.0

@onready var _player: Player = $Player
@onready var _camera: Camera3D = $Player/Camera
@onready var _grapple: Node = $Player/Abilities/Grapple
@onready var _hook: Node3D = $ShortHook
@onready var _readout: Label = %Readout


func _ready() -> void:
	var to: Vector3 = (_hook.global_position - _camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	_camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))
	Events.grapple_ended.connect(_on_grapple_ended)


func _exit_tree() -> void:
	Events.grapple_ended.disconnect(_on_grapple_ended)
	Input.action_release(&"grapple")
	Input.action_release(&"move_forward")


func _physics_process(delta: float) -> void:
	_time += delta
	if not _pressed and _time >= PRESS_AT_S and "--autoplay" in OS.get_cmdline_user_args():
		_pressed = true
		Input.action_press(&"grapple")
	# level the view after the arrival so the run reads
	if _last_exit > 0.0:
		var pitch: float = rad_to_deg(_camera.rotation.x)
		_player.look(Vector2(0.0, clampf(RUN_PITCH_DEG - pitch, -60.0 * delta, 60.0 * delta)))
	_readout.text = "5 m GRAPPLE: speed %4.1f m/s | grapple exit %4.1f m/s (run %4.1f)" % [
		Vector2(_player.velocity.x, _player.velocity.z).length(), _last_exit,
		Tune.data.player_run_speed]


func _on_grapple_ended() -> void:
	var exit_vel: Vector3 = _grapple.get(&"last_exit_velocity")
	_last_exit = Vector2(exit_vel.x, exit_vel.z).length()
	Input.action_release(&"grapple")
	Input.action_press(&"move_forward")
