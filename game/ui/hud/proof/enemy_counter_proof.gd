extends Node3D
## Proof capture only: A1 Dry Cistern mid-fight. Starts the arena and kills one enemy of wave 1.

@onready var _level: Node = $A1DryCistern


func _ready() -> void:
	_start_fight.call_deferred()


func _start_fight() -> void:
	var arena := _level.get_node("Arena") as Arena
	var player := _level.get_node("Player") as Node3D
	player.global_position = Vector3(0.0, 0.1, 9.0)
	arena.start_arena(player)
	await get_tree().physics_frame
	for enemy: Node in get_tree().get_nodes_in_group(&"enemy"):
		var health: Damageable = Damageable.find_on(enemy)
		if health != null:
			health.apply_damage(100000.0, self)
			break
