extends Node3D
## Proof capture trigger spawned by `screenshot_rig.gd` per shot.
## Emits contract `event-bus` signals on ready so `Crosshair` enters the target state.

@export var mode: StringName = &"pistol"
@export var fire_count: int = 0
@export var hit_damage: float = 0.0
@export var hit_weakpoint: bool = false
@export var hit_rage: bool = false
@export var trigger_kill: bool = false
@export var kill_by_weakpoint: bool = false
@export var caption: String = ""


func _ready() -> void:
	Events.weapon_mode_changed.emit(mode)
	for _i: int in range(fire_count):
		Events.weapon_fired.emit(mode, Vector3.ZERO, Vector3.FORWARD)
	if hit_damage > 0.0:
		Events.hit_landed.emit(
			null,
			Vector3.ZERO,
			Vector3.UP,
			hit_damage,
			hit_weakpoint,
			hit_rage,
		)
	if trigger_kill:
		Events.enemy_killed.emit(null, kill_by_weakpoint)
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method(&"set_caption"):
		parent_node.call(&"set_caption", caption)
