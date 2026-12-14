extends Node3D
## One large health drops a few steps from a player who is nearly dead, at most once per wave (#2294).
## A child of the arena scene's root, beside `Arena`. The drop is on the player's own floor, in clear
## walking line, on the side away from the enemies, so it has to be run for.

const PICKUP := preload("res://pickups/health_large.tscn")

## Share of full health at or under which the drop comes.
const LOW_SHARE := 0.25
const DISTANCES: Array[float] = [7.0, 5.0, 3.0]
const DIRECTIONS := 16
## How far above or below the player's feet the drop's floor may be.
const FLOOR_TOL_M := 0.6

var _used: bool = false
var _drop: Node3D = null

@onready var _arena: Node = get_node_or_null(^"../Arena")


func _ready() -> void:
	Events.player_damaged.connect(_on_player_damaged)
	Events.wave_started.connect(_on_wave_started)
	Events.player_respawned.connect(_clear)
	Events.player_died.connect(_clear)


func _on_wave_started(arena_id: StringName, _wave: int) -> void:
	if _arena != null and arena_id == _arena.call(&"resolved_arena_id"):
		_used = false


func _clear() -> void:
	_used = false
	if is_instance_valid(_drop):
		_drop.queue_free()
	_drop = null


func _on_player_damaged(_amount: float, health_left: float, _source: Node) -> void:
	if _used or health_left <= 0.0 or health_left > Tune.data.player_max_health * LOW_SHARE:
		return
	if _arena == null or not bool(_arena.call(&"is_active")):
		return
	_used = true
	# Adding an Area3D inside the physics flush is not allowed.
	_drop_near_player.call_deferred()


func _drop_near_player() -> void:
	var player: Node3D = _find_player()
	var spot: Variant = null
	if player != null:
		spot = find_spot(player, _arena.call(&"get_alive_enemies"))
	if spot == null:
		_used = false # nowhere to put it here: the next hit tries again
		return
	_drop = PICKUP.instantiate()
	add_child(_drop)
	_drop.global_position = spot


## The real player is in no group: it is the body with `launch()`.
func _find_player() -> Node3D:
	for body: Node in get_tree().root.find_children("Player", "CharacterBody3D", true, false):
		if body.has_method(&"launch"):
			return body as Node3D
	return null


## A floor point a few metres from `player`, or null.
func find_spot(player: Node3D, enemies: Array) -> Variant:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var feet: Vector3 = player.global_position
	var skip: Array[RID] = [(player as CollisionObject3D).get_rid()]
	for enemy: Node3D in enemies:
		if enemy is CollisionObject3D:
			skip.append((enemy as CollisionObject3D).get_rid())
	for distance: float in DISTANCES:
		var best: Variant = null
		var best_score: float = -INF
		for i: int in range(DIRECTIONS):
			var dir := Vector3(cos(TAU * i / DIRECTIONS), 0.0, sin(TAU * i / DIRECTIONS))
			var at: Vector3 = feet + dir * distance
			var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 1.5, 1, skip)
			var floor_hit: Dictionary = space.intersect_ray(down)
			if floor_hit.is_empty() or absf((floor_hit["position"] as Vector3).y - feet.y) > FLOOR_TOL_M:
				continue
			var spot: Vector3 = floor_hit["position"]
			var walk := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.8, spot + Vector3.UP * 0.8, 1, skip)
			if not space.intersect_ray(walk).is_empty() or not _has_floor_along(space, feet, spot, skip):
				continue
			var score: float = 1000.0
			for enemy: Node3D in enemies:
				score = minf(score, enemy.global_position.distance_to(spot))
			if score > best_score:
				best_score = score
				best = spot
		if best != null:
			return best
	return null


## No pit or drop between the two points.
func _has_floor_along(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, skip: Array[RID]) -> bool:
	for step: float in [0.25, 0.5, 0.75]:
		var at: Vector3 = from.lerp(to, step)
		var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.8, 1, skip)
		if space.intersect_ray(down).is_empty():
			return false
	return true
