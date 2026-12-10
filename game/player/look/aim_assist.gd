extends Node
## Controller aim assist (child `Player/Look/AimAssist`): is the crosshair on an enemy hurtbox, and
## which weakpoint is nearest to it inside the cone. `ControllerLook` calls it for gamepads only.
## Hurtboxes are recognised by their shape in contract `damage`: a collider with `is_weakpoint` and `hit()`.

const VOLLEY := &"volley"

## True while the crosshair is over a living hurtbox.
var over_target: bool = false
## The weakpoint being pulled toward, or null.
var target: CollisionObject3D
## Weapon mode in hand (`MultiF.current_mode()`), set by `ControllerLook`: the volley pulls toward the
## body centre, every other mode toward weakpoints.
var weapon_mode: StringName = &""
## The living hurtbox, body or weakpoint, inside the tracking cone, or null.
var track_target: CollisionObject3D
## Degrees (x: right, y: up) its bearing from the camera moved since the previous scan.
var track_delta: Vector2 = Vector2.ZERO

var _prev_track: CollisionObject3D
var _prev_dir: Vector3 = Vector3.ZERO
var _hurtboxes: Array[CollisionObject3D] = []


func _ready() -> void:
	get_tree().node_added.connect(_track)
	for node: Node in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		_track(node)


func clear() -> void:
	_clear_result()
	_prev_track = null


func _clear_result() -> void:
	over_target = false
	target = null
	track_target = null
	track_delta = Vector2.ZERO


## Refreshes `over_target` and `target` from where `camera` looks.
func scan(camera: Camera3D, holder: CollisionObject3D) -> void:
	_clear_result()
	if Tune.data.aim_assist_strength <= 0.0:
		_prev_track = null
		return
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z.normalized()
	var hit: CollisionObject3D = _first_solid(camera, holder, origin + forward * Tune.data.aim_assist_range_m)
	over_target = hit != null and is_hurtbox(hit)

	var best: float = deg_to_rad(Tune.data.aim_assist_cone_deg)
	var best_track: float = deg_to_rad(Tune.data.aim_assist_track_cone_deg)
	var want_weak: bool = weapon_mode != VOLLEY
	for i: int in range(_hurtboxes.size() - 1, -1, -1):
		if not is_instance_valid(_hurtboxes[i]):
			_hurtboxes.remove_at(i)
			continue
		var box: CollisionObject3D = _hurtboxes[i]
		# `is_weakpoint` is read here, not when tracked: it may be set after the node enters the tree
		if not box.is_inside_tree() or box.get_world_3d() != camera.get_world_3d() or not _alive(box):
			continue
		var point: Vector3 = aim_point(box)
		var angle: float = forward.angle_to(point - origin)
		var pulls: bool = angle <= best and bool(box.get(&"is_weakpoint")) == want_weak
		var tracks: bool = angle <= best_track
		if not (pulls or tracks) or origin.distance_to(point) > Tune.data.aim_assist_range_m:
			continue
		# a shot at it must land on it: no pull through walls, or toward a corpse with its collision off
		if _first_solid(camera, holder, point) != box:
			continue
		if pulls:
			best = angle
			target = box
		if tracks:
			best_track = angle
			track_target = box
	_update_track(origin)


## Multiplier for stick look speed: 1 off target, `aim_assist_slowdown_min` on target at full strength.
func look_scale() -> float:
	if not over_target:
		return 1.0
	return lerpf(1.0, Tune.data.aim_assist_slowdown_min, clampf(Tune.data.aim_assist_strength, 0.0, 1.0))


## Degrees (x: right, y: up) to turn this frame: the pull toward `target` plus the target's own
## motion across the view while the reticle is inside the tracking cone.
func pull(camera: Camera3D, delta: float) -> Vector2:
	var strength: float = clampf(Tune.data.aim_assist_strength, 0.0, 1.0)
	var turn := Vector2.ZERO
	if target != null:
		turn = pull_step(-camera.global_basis.z, aim_point(target) - camera.global_position,
				Tune.data.aim_assist_cone_deg, Tune.data.aim_assist_pull_deg_s * strength * delta)
	if track_target != null:
		turn += track_delta * Tune.data.aim_assist_track_gain * strength
	return turn


## One step from `forward` toward `to_target`: nothing outside the cone, never more than
## `max_step_deg`, never past the target.
static func pull_step(forward: Vector3, to_target: Vector3, cone_deg: float, max_step_deg: float) -> Vector2:
	var angle: float = rad_to_deg(forward.angle_to(to_target))
	if angle > cone_deg or angle <= 0.001 or max_step_deg <= 0.0:
		return Vector2.ZERO
	return bearing_delta(forward, to_target) * minf(max_step_deg / angle, 1.0)


## Degrees (x: right, y: up) to turn from direction `from` to direction `to`.
static func bearing_delta(from: Vector3, to: Vector3) -> Vector2:
	var a: Vector3 = from.normalized()
	var b: Vector3 = to.normalized()
	var yaw: float = wrapf(atan2(-b.x, -b.z) - atan2(-a.x, -a.z), -PI, PI)
	var pitch: float = asin(clampf(b.y, -1.0, 1.0)) - asin(clampf(a.y, -1.0, 1.0))
	return Vector2(-rad_to_deg(yaw), rad_to_deg(pitch))


static func is_hurtbox(node: Object) -> bool:
	return node is CollisionObject3D and &"is_weakpoint" in node and node.has_method(&"hit")


## Centre of the first collision shape: where a pull aims.
static func aim_point(body: CollisionObject3D) -> Vector3:
	for child: Node in body.get_children():
		if child is CollisionShape3D:
			return (child as CollisionShape3D).global_position
	return body.global_position


## The bearing is measured in the world, so the player's own turning does not count as target motion.
func _update_track(origin: Vector3) -> void:
	if track_target == null:
		_prev_track = null
		return
	var dir: Vector3 = aim_point(track_target) - origin
	if track_target == _prev_track:
		track_delta = bearing_delta(_prev_dir, dir)
	_prev_track = track_target
	_prev_dir = dir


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
