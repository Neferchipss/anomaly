extends Node3D
## #739 proof: puts the real HUD ammo panel into a low-ammo or empty state for a screenshot.

@export var mode: StringName = &"pistol"
@export var in_mag: int = 3
@export var reserve: int = -1


func _ready() -> void:
	var hud: Node = (load("res://ui/hud/hud.tscn") as PackedScene).instantiate()
	add_child(hud)
	await get_tree().process_frame
	Events.weapon_mode_changed.emit(mode)
	Events.ammo_changed.emit(mode, in_mag, reserve)
