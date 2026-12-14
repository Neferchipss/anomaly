extends Node3D
## One HUD state for the #2030 proof shots, spawned by `screenshot_rig`.

@export var health: float = 100.0
@export var rage_active: bool = false
@export var boss: bool = false
@export var hit: bool = false

var _point: Node3D


func _ready() -> void:
	_point = Node3D.new()
	add_child(_point)
	Events.weapon_mode_changed.emit(&"rifle")
	Events.ammo_changed.emit(&"rifle", 25, 150)
	Events.satchels_changed.emit(2)
	Events.grapple_target_changed.emit(_point)
	Events.player_health_changed.emit(health, 100.0)
	Events.rage_ended.emit()
	if rage_active:
		Events.rage_changed.emit(100.0)
		Events.rage_activated.emit()
		Events.rage_changed.emit(70.0)
	else:
		Events.rage_changed.emit(40.0)
	Events.boss_defeated.emit()
	if boss:
		Events.boss_started.emit([4, 3, 2] as Array[int])
	if hit:
		Events.player_damaged.emit(12.0, health, self)
