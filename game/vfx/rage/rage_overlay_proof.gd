extends Node3D
## Dedicated proof scene controller for `res://vfx/rage/rage_overlay.tscn` (#100).
## Drives the overlay strictly through `Events` signals (never calls overlay internals)
## so human reviewers and `screenshot_rig` can inspect Off, 90% Ready, and Active states.
##
## Controls (keyboard or `screenshot_rig` `input_hold`):
##   1 (`mode_pistol`) -> Rage off (0%)
##   2 (`mode_rifle`)  -> Rage 90% ready
##   3 (`mode_volley`) -> Rage active (100% + `rage_activated`)
##   R (`reload`)      -> Rage ended (`rage_ended` + 0%)
##   Q (`rage`)        -> Toggle Rage active / ended

var _active: bool = false
var _prev_pressed: Dictionary[StringName, bool] = {
	&"mode_pistol": false,
	&"mode_rifle": false,
	&"mode_volley": false,
	&"reload": false,
	&"rage": false,
}


func _ready() -> void:
	Events.weapon_mode_changed.emit(&"pistol")
	Events.ammo_changed.emit(&"pistol", 12, -1)
	_set_off()


func _physics_process(_delta: float) -> void:
	if _just_triggered(&"mode_pistol"):
		_set_off()
	elif _just_triggered(&"mode_rifle"):
		_set_ready_90()
	elif _just_triggered(&"mode_volley"):
		_set_active()
	elif _just_triggered(&"reload"):
		_set_ended()
	elif _just_triggered(&"rage"):
		if _active:
			_set_ended()
		else:
			_set_active()


func _just_triggered(action: StringName) -> bool:
	var pressed: bool = InputMap.has_action(action) and Input.is_action_pressed(action)
	var was_pressed: bool = _prev_pressed.get(action, false)
	_prev_pressed[action] = pressed
	return pressed and not was_pressed


func _set_off() -> void:
	if _active:
		_active = false
		Events.rage_ended.emit()
	Events.rage_changed.emit(0.0)


func _set_ready_90() -> void:
	if _active:
		_active = false
		Events.rage_ended.emit()
	Events.rage_changed.emit(90.0)


func _set_active() -> void:
	_active = true
	Events.rage_changed.emit(100.0)
	Events.rage_activated.emit()


func _set_ended() -> void:
	_active = false
	Events.rage_ended.emit()
	Events.rage_changed.emit(0.0)
