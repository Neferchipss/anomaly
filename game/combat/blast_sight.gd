class_name BlastSight
extends RefCounted
## A blast reaches a target only along a clear line (DESIGN.md, Decided 2026-12-11): the same ray
## as the satchel's damage check. Only level geometry blocks; the target's own bodies, characters
## and other breakables are skipped and the ray keeps going.

const HEAD_OFFSET_M := 0.25
## The ray starts this far above the blast: a blast lying on the floor must not be blocked by that floor.
const ORIGIN_LIFT_M := 0.25
const MAX_SKIPS := 16


## True if a ray from `origin` reaches `center` (or `target`'s position + 0.25 m up) with no level
## geometry in between. `target` and everything under it never block.
static func has_clear_line(origin: Vector3, target: Node3D, center: Vector3) -> bool:
	if target == null or not target.is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = target.get_world_3d().direct_space_state
	var from: Vector3 = origin + Vector3.UP * ORIGIN_LIFT_M
	return _ray_clear(space, from, center, target, false) \
			or _ray_clear(space, from, target.global_position + Vector3.UP * HEAD_OFFSET_M, target, false)


## One ray of the same rule, with no origin lift, for callers that pick their own points (satchel,
## Rage Burst, melee). Reaching the target's body is enough: a target's origin may lie on the floor.
static func ray_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, target: Node3D) -> bool:
	return _ray_clear(space, from, to, target, true)


static func _ray_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, target: Node3D,
		stop_at_target: bool) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return true
	var exclude: Array[RID] = []
	for _i in MAX_SKIPS:
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return true
		var node := hit["collider"] as Node
		if node == null:
			return true
		var own: bool = node == target or target.is_ancestor_of(node)
		if own and stop_at_target:
			return true
		var level: bool = node is StaticBody3D or node is CSGShape3D or node is GridMap
		# enemy weakpoint plates are StaticBody3D too, but an enemy never shields another
		if level and not own and not node is Breakable and not node is EnemyWeakpointHurtbox:
			return false
		exclude.append(hit["rid"])
	return false
