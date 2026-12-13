extends Node
## The closing dawn (#2016): when the Heart dies, the night over the boss hall turns to dawn. Only the
## picture changes; the dawn sky reflects the same colours as the night one.

@export var world_path: NodePath
@export var dawn: Sky


func _ready() -> void:
	Events.boss_defeated.connect(_on_boss_defeated)


func _on_boss_defeated() -> void:
	var world := get_node_or_null(world_path) as WorldEnvironment
	if world == null or world.environment == null:
		return
	# A copy: the hall scene's own resource stays on night for the next run.
	var environment: Environment = world.environment.duplicate()
	environment.sky = dawn
	world.environment = environment
