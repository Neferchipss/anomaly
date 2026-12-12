extends Node3D
## Proof driver (#741): Rage active with a draining bar value, optional last-2-s flash and spent icons.

@export var rage: float = 100.0
@export var ending: bool = false
@export var shot_spent: bool = false
@export var burst_spent: bool = false


func _ready() -> void:
	Events.weapon_mode_changed.emit(&"rifle")
	Events.ammo_changed.emit(&"rifle", 28, 160)
	Events.player_health_changed.emit(100.0, 100.0)
	Events.rage_ended.emit()
	Events.rage_changed.emit(100.0)
	Events.rage_activated.emit()
	Events.rage_changed.emit(rage)
	if shot_spent:
		Events.rage_shot_spent.emit()
	if burst_spent:
		Events.rage_burst_spent.emit()
	if ending:
		Events.rage_ending_soon.emit()
