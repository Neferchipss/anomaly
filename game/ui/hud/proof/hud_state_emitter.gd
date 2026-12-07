extends Node3D
## Proof capture helper: spawns inside HudProof and drives the HUD via the Events bus.

@export var mode: StringName = &"rifle"
@export var in_mag: int = 40
@export var reserve: int = 200
@export var health: float = 100.0
@export var max_health: float = 100.0
@export var trigger_damage: bool = false
@export var damage_amount: float = 20.0
@export var rage: float = 0.0
@export var activate_rage: bool = false


func _ready() -> void:
	Events.weapon_mode_changed.emit(mode)
	Events.ammo_changed.emit(mode, in_mag, reserve)
	Events.player_health_changed.emit(health, max_health)
	Events.rage_ended.emit()
	if activate_rage:
		Events.rage_changed.emit(100.0)
		Events.rage_activated.emit()
		Events.rage_changed.emit(rage)
	else:
		Events.rage_changed.emit(rage)
	if trigger_damage:
		Events.player_damaged.emit(damage_amount, health, null)
