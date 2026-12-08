extends Node
## Controller aim assist (child `Player/Look/AimAssist`): is the crosshair on an enemy hurtbox, and
## which weakpoint is nearest to it inside the cone. `ControllerLook` calls it for gamepads only.
## Hurtboxes are recognised by their shape in contract `damage`: a collider with `is_weakpoint` and `hit()`.

## True while the crosshair is over a living hurtbox.
var over_target: bool = false
## The weakpoint being pulled toward, or null.
var target: CollisionObject3D

var _hurtboxes: Array[CollisionObject3D] = []


func _ready() -> void:
	get_tree().node_added.connect(_track)
	for node: Node in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		_track(node)


func clear() -> void:
	over_target = false
	target = null


## Refreshes `over_target` and `target` from where `camera` looks.
func scan(camera: Camera3D, holder: CollisionObject3D) -> void:
	clear()
	if Tune.data.aim_assist_strength <= 0.0:
		return
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z.normalized()
	var hit: CollisionObject3D = _first_solid(camera, holder, origin + forward * Tune.data.aim_assist_range_m)
	over_target = hit != null and is_hurtbox(hit)

	var best: float = deg_to_rad(Tune.data.aim_assist_cone_deg)
	for i: int in range(_hurtboxes.size() - 1, -1, -1):
		if not is_instance_valid(_hurtboxes[i]):
			_hurtboxes.remove_at(i)
			continue
		var box: CollisionObject3D = _hurtboxes[i]
		# `is_weakpoint` is read here, not when tracked: it may be set after the node enters the tree
		if not box.is_inside_tree() or box.get_world_3d() != camera.get_world_3d() \
				or not box.get(&"is_weakpoint") or not _alive(box):
			continue
		var point: Vector3 = aim_point(box)
		var angle: float = forward.angle_to(point - origin)
		if angle > best or origin.distance_to(point) > Tune.data.aim_assist_range_m:
			continue
		# a shot at it must land on it: no pull through walls, or toward a corpse with its collision off
		if _first_solid(camera, holder, point) != box:
			continue
		best = angle
		target = box


## Multiplier for stick look speed: 1 off target, `aim_assist_slowdown` on target at full strength.
func look_scale() -> float:
	if not over_target:
		return 1.0
	return lerpf(1.0, Tune.data.aim_assist_slowdown, clampf(Tune.data.aim_assist_strength, 0.0, 1.0))


## Degrees (x: right, y: up) to turn this frame toward `target`.
func pull(camera: Camera3D, delta: float) -> Vector2:
	if target == null:
		return Vector2.ZERO
	var strength: float = clampf(Tune.data.aim_assist_strength, 0.0, 1.0)
	return pull_step(-camera.global_basis.z, aim_point(target) - camera.global_position,
			Tune.data.aim_assist_cone_deg, Tune.data.aim_assist_pull_deg_s * strength * delta)


## One step from `forward` toward `to_target`: nothing outside the cone, never more than
## `max_step_deg`, never past the target.
static func pull_step(forward: Vector3, to_target: Vector3, cone_deg: float, max_step_deg: float) -> Vector2:
	var angle: float = rad_to_deg(forward.angle_to(to_target))
	if angle > cone_deg or angle <= 0.001 or max_step_deg <= 0.0:
		return Vector2.ZERO
	var from: Vector3 = forward.normalized()
	var to: Vector3 = to_target.normalized()
	var yaw: float = wrapf(atan2(-to.x, -to.z) - atan2(-from.x, -from.z), -PI, PI)
	var pitch: float = asin(clampf(to.y, -1.0, 1.0)) - asin(clampf(from.y, -1.0, 1.0))
	return Vector2(-rad_to_deg(yaw), rad_to_deg(pitch)) * minf(max_step_deg / angle, 1.0)


static func is_hurtbox(node: Object) -> bool:
	return node is CollisionObject3D and &"is_weakpoint" in node and node.has_method(&"hit")


## Centre of the first collision shape: where a pull aims.
static func aim_point(body: CollisionObject3D) -> Vector3:
	for child: Node in body.get_children():
		if child is CollisionShape3D:
			return (child as CollisionShape3D).global_position
	return body.global_position


func _track(node: Node) -> void:
	if is_hurtbox(node) and node not in _hurtboxes:
		_hurtboxes.append(node as CollisionObject3D)


func _alive(hurtbox: CollisionObject3D) -> bool:
	var damageable: Variant = hurtbox.get(&"damageable")
	return not damageable is Node or float((damageable as Node).get(&"health")) > 0.0


## The first thing a bullet toward `to` would stop on (same pass-through rules as the gun):
## dead hurtboxes, other areas and the movement body around an enemy's hurtboxes don't block.
func _first_solid(camera: Camera3D, holder: CollisionObject3D, to: Vector3) -> CollisionObject3D:
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, to)
	query.collide_with_areas = true
	var skipped: Array[RID] = [holder.get_rid()]
	while true:
		query.exclude = skipped
		var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		var body := hit["collider"] as CollisionObject3D
		if body == null:
			break
		var passes: bool = not _alive(body) if is_hurtbox(body) else body is Area3D or _has_hurtboxes(body)
		if not passes:
			return body
		skipped.append(hit["rid"])
	return null


func _has_hurtboxes(body: Node) -> bool:
	for child: Node in body.get_children():
		if &"has_hurtboxes" in child and child.get(&"has_hurtboxes"):
			return true
	return false
