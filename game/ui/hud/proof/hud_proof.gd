extends Node3D
## Proof capture only: the test arena with the HUD, fed through the event bus.

@export var mode: StringName = &"rifle"
@export var in_mag: int = 12
@export var reserve: int = 150
@export var health: float = 100.0
@export var max_health: float = 100.0
@export var rage: float = 0.0


func _ready() -> void:
	Events.weapon_mode_changed.emit(mode)
	Events.ammo_changed.emit(mode, in_mag, reserve)
	Events.player_health_changed.emit(health, max_health)
	Events.rage_changed.emit(rage)
