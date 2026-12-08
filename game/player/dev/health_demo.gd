extends Node3D
## Dev only: the test arena with a hazard and health pickups. `-- --autoplay` drives the proof clip.

var _autoplay: bool = "--autoplay" in OS.get_cmdline_user_args()
var _time: float = 0.0
var _killed: bool = false

@onready var _player: Player = $Player
@onready var _readout: Label = %Readout


func _ready() -> void:
	Events.player_health_changed.connect(_on_health_changed)


func _physics_process(delta: float) -> void:
	if not _autoplay:
		return
	_time += delta
	# over the pickup at full health, into the red box, back onto the pickup, then die
	_hold(&"move_forward", _in(0.5, 1.05) or _in(3.8, 4.3))
	_hold(&"move_back", _in(2.6, 3.05))
	if _time > 5.0 and not _killed:
		_killed = true
		_player.apply_damage(95.0, self)
	if _time > 8.0:
		get_tree().quit()


func _in(from: float, to: float) -> bool:
	return _time >= from and _time < to


func _hold(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _on_health_changed(health: float, max_health: float) -> void:
	_readout.text = "health %d / %d" % [ceili(health), roundi(max_health)]
	print("[health_demo] t=%.2f health %.1f pos %s" % [_time, health, _player.position])
