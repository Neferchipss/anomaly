extends Node3D
## Proof capture helper: spawns inside HudProof and drives the HUD via the Events bus.

const SettingsScript := preload("res://ui/options/settings.gd")

@export var mode: StringName = &"rifle"
@export var in_mag: int = 40
@export var reserve: int = 200
@export var health: float = 100.0
@export var max_health: float = 100.0
@export var trigger_damage: bool = false
@export var damage_amount: float = 20.0
@export var damage_delay_frames: int = 0
@export var rage: float = 0.0
@export var activate_rage: bool = false
@export var fire_rage_shot: bool = false
@export var reduce_flashing: bool = false
@export var override_reduce_flashing: bool = false

var _frames_left: int = -1
var _prev_reduce_flashing: bool = false


func _ready() -> void:
	if override_reduce_flashing:
		var s := SettingsScript.shared()
		_prev_reduce_flashing = s.get_value(&"reduce_flashing") == true
		s.set_value(&"reduce_flashing", reduce_flashing)
	Events.weapon_mode_changed.emit(mode)
	Events.ammo_changed.emit(mode, in_mag, reserve)
	Events.player_health_changed.emit(health, max_health)
	Events.rage_ended.emit()
	if activate_rage:
		Events.rage_changed.emit(100.0)
		Events.rage_activated.emit()
		Events.rage_changed.emit(rage)
		if fire_rage_shot:
			Events.rage_shot_fired.emit()
	else:
		Events.rage_changed.emit(rage)
	if trigger_damage:
		if damage_delay_frames <= 0:
			Events.player_damaged.emit(damage_amount, health, null)
			set_physics_process(false)
		else:
			_frames_left = damage_delay_frames
			set_physics_process(true)
	else:
		set_physics_process(false)


func _exit_tree() -> void:
	if override_reduce_flashing and SettingsScript._shared != null:
		SettingsScript._shared.set_value(&"reduce_flashing", _prev_reduce_flashing)


func _physics_process(_delta: float) -> void:
	if _frames_left < 0:
		set_physics_process(false)
		return
	_frames_left -= 1
	if _frames_left == 0:
		Events.player_damaged.emit(damage_amount, health, null)
		set_physics_process(false)
