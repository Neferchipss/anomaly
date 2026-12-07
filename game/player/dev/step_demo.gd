extends Node3D
## Dev only: play it by hand, or run with `-- --autoplay` to drive the player for the proof clip.

const JUMP_AT_Z := 9.4

var _autoplay: bool = "--autoplay" in OS.get_cmdline_user_args()
var _time: float = 0.0
var _stage: int = 0

@onready var _player: Player = $Player
@onready var _readout: Label = %Readout


func _physics_process(delta: float) -> void:
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	_readout.text = "speed %4.1f m/s\nfeet %4.2f m" % [speed, _player.position.y]
	if _autoplay:
		_drive(delta)


func _drive(delta: float) -> void:
	_time += delta
	Input.action_release(&"jump")
	match _stage:
		0: # stand, then run at the step
			if _time > 0.4:
				Input.action_press(&"move_forward")
				_stage = 1
		1:
			if _player.position.z < JUMP_AT_Z:
				Input.action_press(&"jump")
				_stage = 2
		2: # stop on top of the step
			if _player.is_on_floor() and _player.position.y > 1.5:
				Input.action_release(&"move_forward")
				print("[step_demo] landed on the step at %s" % _player.position)
				_stage = 3
				_time = 0.0
		3: # look around with the mouse (right and down, then back), then jump off
			if _time < 1.2:
				_mouse(Vector2(6.0, 2.0) if _time < 0.6 else Vector2(-6.0, -2.0))
			else:
				Input.action_press(&"move_forward")
				Input.action_press(&"jump")
				_stage = 4
				_time = 0.0
		4:
			if _time > 0.8:
				Input.action_release(&"move_forward")
			if _time > 1.2:
				print("[step_demo] end at %s yaw %.1f" % [_player.position, _player.rotation_degrees.y])
				get_tree().quit()


func _mouse(pixels_per_tick: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = pixels_per_tick
	Input.parse_input_event(event)
