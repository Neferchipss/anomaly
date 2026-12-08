extends Node3D
## Proof scene for the damage numbers: `weapons/dev/range_demo.tscn` + `damage_numbers.tscn`.
## It fires pistol and rifle at the dummy's body and head by itself (`agent-tools clip`),
## then ends on a wall shot, which shows no number.

## Heights on the dummy: chest of the body box, centre of the amber head.
const BODY_HEIGHT_M := 1.4
const HEAD_HEIGHT_M := 2.4
const WALL_POINT := Vector3(3.2, 1.7, -10.0)

## [seconds, action, argument].
const SCRIPT_STEPS: Array = [
	[0.2, "aim", BODY_HEIGHT_M],
	[0.3, "tap", &"fire"], [0.85, "tap", &"fire"],
	[1.4, "aim", HEAD_HEIGHT_M],
	[1.5, "tap", &"fire"], [2.15, "tap", &"fire"],
	[2.8, "mode", &"rifle"],
	[2.85, "aim", BODY_HEIGHT_M],
	[3.0, "press", &"fire"], [3.9, "release", &"fire"],
	[4.7, "aim", HEAD_HEIGHT_M],
	[4.8, "press", &"fire"], [5.5, "release", &"fire"],
	[6.3, "wall", null],
	[6.4, "press", &"fire"], [6.7, "release", &"fire"],
]

var _time: float = 0.0
var _step: int = 0
var _tapped: StringName = &""

@onready var _player: Node3D = $RangeDemo/Player
@onready var _camera: Camera3D = $RangeDemo/Player/Camera
@onready var _gun: Node3D = $RangeDemo/Player/Camera/MultiF
@onready var _dummy: Node3D = $RangeDemo/TargetDummy


func _ready() -> void:
	# the dummy's own readout would be a second damage number on screen
	(_dummy.get_node("Label") as Label3D).visible = false


func _physics_process(delta: float) -> void:
	_time += delta
	if _tapped != &"":
		Input.action_release(_tapped)
		_tapped = &""
	while _step < SCRIPT_STEPS.size() and _time >= float(SCRIPT_STEPS[_step][0]):
		_run_step(SCRIPT_STEPS[_step][1], SCRIPT_STEPS[_step][2])
		_step += 1


func _run_step(what: String, arg: Variant) -> void:
	match what:
		"aim":
			_aim_at(_dummy.global_position + Vector3(0.0, arg, 0.0))
		"wall":
			_aim_at(WALL_POINT)
		"mode":
			_gun.call(&"set_mode", arg)
		"tap":
			Input.action_press(arg)
			_tapped = arg
		"press":
			Input.action_press(arg)
		"release":
			Input.action_release(arg)


func _aim_at(world_target: Vector3) -> void:
	var to_target: Vector3 = world_target - _camera.global_position
	_player.rotation.y = atan2(-to_target.x, -to_target.z)
	_camera.rotation.x = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
