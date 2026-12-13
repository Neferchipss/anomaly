extends Node
## Weakpoint kills sometimes leave a small health pickup on the floor, and always do on an enemy
## staggered by Rage Burst (child of `Player`, so every level has it). Drops are children of this plain Node: they stay in world space, outlive the enemy
## and go with the player.

const PICKUP := preload("res://pickups/health_small.tscn")
const RageBurstScript := preload("res://player/abilities/rage_burst.gd")
## World geometry (the default physics layer).
const FLOOR_MASK := 1
## The ray starts this far above the enemy's origin, which sits on the floor for walking enemies.
const RAY_LIFT_M := 0.5


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.player_died.connect(_on_player_died)


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	var body := enemy as Node3D
	if not by_weakpoint or body == null:
		return
	var chance: float = Tune.data.health_drop_weakpoint_chance
	# `randf()` includes 1.0, so a chance of 0 needs its own check
	if not body.has_meta(RageBurstScript.STAGGERED_META) and (chance <= 0.0 or randf() > chance):
		return
	# the place is read now (the enemy may be freed); adding an Area3D mid-physics-callback is not allowed
	_drop.call_deferred(body.global_position)


func _drop(from: Vector3) -> void:
	var floor_point: Variant = _floor_below(from)
	if floor_point == null:
		return # over a pit: nothing reachable to leave
	var pickup: Node3D = PICKUP.instantiate()
	pickup.position = floor_point
	add_child(pickup)


## The first piece of level geometry under `from`, or null.
func _floor_below(from: Vector3) -> Variant:
	var space: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var start: Vector3 = from + Vector3.UP * RAY_LIFT_M
	var query := PhysicsRayQueryParameters3D.create(
		start, start + Vector3.DOWN * Tune.data.health_drop_floor_search_m, FLOOR_MASK)
	var skipped: Array[RID] = []
	while true:
		query.exclude = skipped
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return null
		var collider: Object = hit["collider"]
		# characters, loose props and hurtboxes are not somewhere to rest
		var is_level: bool = collider is StaticBody3D or collider is CSGShape3D or collider is GridMap
		if is_level and not collider.has_method(&"hit"):
			return hit["position"]
		skipped.append(hit["rid"])
	return null


func _on_player_died() -> void:
	restart_clear()


## The arena restarts from its checkpoint, so drops earned since then go.
func restart_clear() -> void:
	for pickup: Node in get_children():
		pickup.queue_free()
