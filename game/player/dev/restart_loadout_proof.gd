extends Node3D
## Proof scene (#697): the player starts an arena with 12 pistol, 30 rifle and 2 satchels, spends it all
## and dies. Hold `mode_rifle` to restart and see the ammo panel refilled.

var _restarted: bool = false

@onready var _player: Node = $Player
@onready var _gun: Node = $Player/Camera/MultiF
@onready var _satchel: Node = $Player/Abilities/Satchel


func _ready() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(12, -1), &"rifle": Vector2i(30, 30), &"volley": Vector2i(6, 12)})
	_satchel.call(&"set_satchel_count", 2)
	Events.arena_started.emit(&"proof")
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(0, -1), &"rifle": Vector2i(0, 0), &"volley": Vector2i(0, 0)})
	_satchel.call(&"set_satchel_count", 0)
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	add_child(screen)
	_player.call(&"apply_damage", 500.0, null)


func _physics_process(_delta: float) -> void:
	if not _restarted and Input.is_action_pressed(&"mode_rifle"):
		_restarted = true
		Events.restart_requested.emit()
