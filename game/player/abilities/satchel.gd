extends Node
## Satchel charge ability (`Player/Abilities/Satchel`, DESIGN → Satchel charge, D-002).
## Press `satchel` (G / LT) to throw a sticky charge; press again (including mid-air) to detonate.
## Damages Damageables in range (full inside the core radius, then linear falloff) with line of
## sight (never weakpoint, never self-damage), pushes bodies via `Events.explosion`, and launches the player for a blast jump.

signal thrown(charge: Node3D)
signal detonated(origin: Vector3, radius: float)

const ChargeScene := preload("res://player/abilities/satchel_charge.tscn")
const ChargeScript := preload("res://player/abilities/satchel_charge.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")

const THROW_SPAWN_OFFSET_M := 0.45
const PLAYER_TORSO_HEIGHT_M := 0.9
const PLAYER_HEIGHT_M := 1.8
const PLAYER_FEET_LOS_OFFSET_M := 0.15
const DEFAULT_TARGET_HEIGHT_M := 1.0
const STICK_COLLISION_MASK := 5

var satchel_count: int = 0

var _live_charge: ChargeScript = null
var _detonate_queued: bool = false
var _cooldown_left: float = 0.0
## Blast impulses that arrived mid-pull or mid-dash, waiting for that movement to end (#1826).
var _held_blasts: Array[Vector3] = []

@onready var _player: Player = owner as Player
@onready var _camera: Camera3D = _player.get_node(^"Camera")


func _ready() -> void:
	satchel_count = clampi(Tune.data.satchel_start, 0, Tune.data.satchel_max)
	# A new level is a new player: the shared 15 s refund limit starts again (#1329).
	LimitScript.reset()
	Events.player_died.connect(clear_live_charge)
	# deferred so HUD listeners entering the tree after Player still receive initial count
	_announce.call_deferred()


func _exit_tree() -> void:
	clear_live_charge()


func _physics_process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if _live_charge != null and not is_instance_valid(_live_charge):
		_live_charge = null
		_detonate_queued = false
	if _live_charge != null and _detonate_queued and _live_charge.is_armed():
		detonate()
	if Input.is_action_just_pressed(&"satchel"):
		press()


## Handles a `satchel` button press: throws when none is live, or detonates (buffered during arming).
func press() -> bool:
	if _player == null or not _player.input_enabled or not ToolUnlocks.allows(self, &"satchel"):
		return false
	if has_live_charge():
		if _live_charge.is_armed():
			return detonate()
		_detonate_queued = true
		return true
	return throw_charge()


## True while a thrown satchel charge is currently live in the world.
func has_live_charge() -> bool:
	return _live_charge != null and is_instance_valid(_live_charge)


## Returns the active live charge node, or null.
func get_live_charge() -> ChargeScript:
	return _live_charge if has_live_charge() else null


## Returns current carried satchel count.
func get_satchel_count() -> int:
	return satchel_count


## Adds up to `amount` satchels clamped to `Tune.data.satchel_max`.
## Returns the number actually added (`0` if already full or `amount <= 0`). Used by pickups (#127).
func add_satchels(amount: int) -> int:
	if amount <= 0:
		return 0
	var before: int = satchel_count
	satchel_count = mini(satchel_count + amount, Tune.data.satchel_max)
	var added: int = satchel_count - before
	if added > 0:
		_announce()
	return added


## Sets carried satchel count directly (for checkpoints and tests) and announces if changed.
func set_satchel_count(count: int) -> void:
	var clamped: int = clampi(count, 0, Tune.data.satchel_max)
	if clamped == satchel_count:
		return
	satchel_count = clamped
	_announce()


## Raises the carried count to `count` (clamped to the maximum); never lowers it.
func top_up_satchels(count: int) -> void:
	set_satchel_count(maxi(count, satchel_count))


## Throws one satchel charge if none is out, cooldown is ready, and ammo > 0.
func throw_charge() -> bool:
	if _player == null or not _player.input_enabled or not ToolUnlocks.allows(self, &"satchel"):
		return false
	if has_live_charge() or _cooldown_left > 0.0 or satchel_count <= 0:
		return false
	var parent: Node = _world_parent()
	if parent == null:
		return false

	# Spare Parts (Mercy Bad Idea): throwing doesn't use one up.
	var bad_ideas: Node = get_node_or_null(^"/root/BadIdeas")
	var spare: bool = bad_ideas != null and bool(bad_ideas.call(&"applies", &"spare_parts"))
	if not spare:
		satchel_count -= 1
		_announce()

	var charge: ChargeScript = ChargeScene.instantiate() as ChargeScript
	parent.add_child(charge)

	var aim_origin: Vector3 = _camera.global_position
	var aim_dir: Vector3 = -_camera.global_basis.z.normalized()
	var spawn_target: Vector3 = aim_origin + aim_dir * THROW_SPAWN_OFFSET_M

	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(aim_origin, spawn_target, STICK_COLLISION_MASK)
	ray.exclude = [_player.get_rid()]
	ray.collide_with_areas = false
	var immediate_hit: Dictionary = space.intersect_ray(ray)
	if not immediate_hit.is_empty():
		charge.launch(immediate_hit["position"], Vector3.ZERO, _player)
		charge.stick_at(immediate_hit["position"], immediate_hit["normal"], immediate_hit["collider"] as Node3D)
	else:
		var loft_scale: float = clampf(1.0 - maxf(-aim_dir.y, 0.0), 0.0, 1.0)
		var launch_vel: Vector3 = (
			aim_dir * Tune.data.satchel_throw_speed_mps
			+ Vector3.UP * (Tune.data.satchel_throw_loft_mps * loft_scale)
		)
		charge.launch(spawn_target, launch_vel, _player)

	_live_charge = charge
	_detonate_queued = false
	thrown.emit(charge)
	return true


## Detonates the live satchel immediately, applying blast damage, knockback, and player blast jump.
func detonate() -> bool:
	if not has_live_charge():
		return false
	var charge: ChargeScript = _live_charge
	var origin: Vector3 = charge.global_position
	var los_origin: Vector3 = charge.get_los_origin()
	var stuck_body: Node3D = charge.stuck_body if is_instance_valid(charge.stuck_body) else null
	var charge_rid: RID = charge.get_rid()
	var fx_parent: Node = charge.get_parent()
	var radius: float = Tune.data.satchel_radius_m

	_live_charge = null
	_detonate_queued = false
	_cooldown_left = Tune.data.satchel_throw_cooldown_s

	ChargeScript.spawn_blast_flash(fx_parent, origin, radius)
	charge.queue_free()

	_apply_blast_damage_and_impulse(origin, los_origin, stuck_body, charge_rid)
	_apply_blast_jump(origin, los_origin, charge_rid)

	Events.explosion.emit(origin, radius, Tune.data.satchel_knockback_force, _player)
	detonated.emit(origin, radius)
	return true


## Removes any live satchel charge without detonating (used on death / teardown).
func clear_live_charge() -> void:
	_detonate_queued = false
	_cooldown_left = 0.0
	_held_blasts.clear()
	if _live_charge != null and is_instance_valid(_live_charge):
		_live_charge.queue_free()
	_live_charge = null


func _apply_blast_damage_and_impulse(
	origin: Vector3,
	los_origin: Vector3,
	stuck_body: Node3D,
	charge_rid: RID,
) -> void:
	var radius: float = Tune.data.satchel_radius_m
	var peak_damage: float = Tune.data.satchel_damage
	var knockback_force: float = Tune.data.satchel_knockback_force
	if radius <= 0.0:
		return

	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = [_player.get_rid(), charge_rid]

	var stuck_target: Node3D = _damage_target(stuck_body) if stuck_body != null else null
	var damaged_targets: Array[Node] = []
	var pushed_bodies: Array[RigidBody3D] = []

	if stuck_target != null and not _is_player_node(stuck_target):
		damaged_targets.append(stuck_target)
		_damage_target_with_falloff(stuck_target, origin, los_origin, 0.0, radius, peak_damage)

	for found: Dictionary in space.intersect_shape(query, 64):
		var collider: Node3D = found["collider"] as Node3D
		if collider == null or _is_player_node(collider):
			continue

		var target: Node3D = _damage_target(collider)
		if target != null and not _is_player_node(target) and not damaged_targets.has(target):
			var dist: float = _distance_to_target(origin, target)
			if dist < radius and _has_line_of_sight_to_target(space, los_origin, target, charge_rid):
				damaged_targets.append(target)
				_damage_target_with_falloff(target, origin, los_origin, dist, radius, peak_damage)

		if collider is RigidBody3D:
			var rb: RigidBody3D = collider as RigidBody3D
			if not pushed_bodies.has(rb):
				var offset: Vector3 = rb.global_position - origin
				var dist: float = offset.length()
				if dist < radius and _has_line_of_sight_to_point(space, los_origin, rb.global_position, rb, charge_rid):
					pushed_bodies.append(rb)
					var falloff: float = clampf(1.0 - (dist / radius), 0.0, 1.0)
					var dir: Vector3 = (offset / dist) if dist > 0.001 else Vector3.UP
					dir.y = maxf(dir.y, Tune.data.satchel_upward_bias)
					dir = dir.normalized()
					rb.apply_central_impulse(dir * (knockback_force * falloff * rb.mass))


func _damage_target_with_falloff(
	target: Node3D,
	origin: Vector3,
	los_origin: Vector3,
	dist: float,
	radius: float,
	peak_damage: float,
) -> void:
	var core: float = Tune.data.satchel_core_radius_m
	var falloff: float = clampf((radius - dist) / maxf(radius - core, 0.001), 0.0, 1.0)
	var raw_damage: float = peak_damage * falloff
	if raw_damage <= 0.0:
		return

	var hit_point: Vector3 = _target_hit_center(target)
	var to_blast: Vector3 = los_origin - hit_point
	var hit_normal: Vector3 = to_blast.normalized() if to_blast.length_squared() > 0.0001 else Vector3.UP

	var health: DamageableScript = DamageableScript.find_on(target)
	if health != null:
		# an enemy's own Damageable applies `body_damage_scale` (Herald cables): scaling here too cut
		# a cabled enemy's blast damage twice, to 6.25% (#1562)
		var dealt: float = health.damage_for(raw_damage, false)
		if dealt > 0.0:
			Events.hit_landed.emit(target, hit_point, hit_normal, dealt, false, false)
			health.apply_damage(raw_damage, _player, false)
	elif target.has_method(&"apply_damage"):
		var dealt: float = float(target.call(&"damage_for", raw_damage)) \
				if target.has_method(&"damage_for") else raw_damage
		if dealt > 0.0:
			Events.hit_landed.emit(target, hit_point, hit_normal, dealt, false, false)
			target.call(&"apply_damage", raw_damage, _player)

	# D-002: satchel blast staggers/downs surviving fodder (never heavy Brutes).
	if is_instance_valid(target) and Tune.data.satchel_fodder_stagger_s > 0.0 \
			and target.has_method(&"apply_stagger") and target.has_method(&"get_effective_max_health"):
		if float(target.call(&"get_effective_max_health")) <= Tune.data.melee_stagger_max_health:
			target.call(&"apply_stagger", Tune.data.satchel_fodder_stagger_s, 1.0)


func _apply_blast_jump(origin: Vector3, los_origin: Vector3, charge_rid: RID) -> void:
	var tune := Tune.data
	var radius: float = tune.satchel_radius_m
	if radius <= 0.0:
		return

	var feet: Vector3 = _player.global_position
	var torso: Vector3 = feet + Vector3.UP * PLAYER_TORSO_HEIGHT_M
	var head: Vector3 = feet + Vector3.UP * PLAYER_HEIGHT_M
	var closest: Vector3 = _closest_point_on_segment(origin, feet, head)
	var dist: float = origin.distance_to(closest)
	if dist > radius:
		return

	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var clear_torso: bool = _has_line_of_sight_to_point(space, los_origin, torso, _player, charge_rid)
	var clear_feet: bool = clear_torso or _has_line_of_sight_to_point(
			space, los_origin, feet + Vector3.UP * PLAYER_FEET_LOS_OFFSET_M, _player, charge_rid)
	if not clear_feet:
		return

	var g: float = tune.player_gravity_mps2
	var v_feet: float = sqrt(2.0 * g * tune.satchel_blast_jump_m)
	var v_edge: float = sqrt(2.0 * g * tune.satchel_blast_jump_edge_m)
	var sweetspot: float = clampf(tune.satchel_self_sweetspot_m, 0.0, radius * 0.9)
	var t: float = clampf((dist - sweetspot) / maxf(radius - sweetspot, 0.001), 0.0, 1.0)
	var blast_speed: float = lerpf(v_feet, v_edge, t)

	var offset: Vector3 = torso - origin
	var dir: Vector3 = offset.normalized() if offset.length_squared() > 0.0001 else Vector3.UP
	if origin.y <= torso.y:
		dir.y = maxf(dir.y, tune.satchel_upward_bias)
		dir = dir.normalized()

	# A pull or dash would overwrite the velocity on its next tick: keep the blast until it ends.
	if _player.motion_locked:
		_held_blasts.append(dir * blast_speed)
		return
	_push_player(dir * blast_speed)


## Grapple and RageDash call this once they have set their exit velocity. Holds on while either
## still drives the player (a dash that cut the rope, or a queued pull).
func apply_held_blast() -> void:
	var dash: Node = get_parent().get_node_or_null(^"RageDash")
	if _player.motion_locked or (dash != null and bool(dash.call(&"is_dashing"))):
		return
	for impulse: Vector3 in _held_blasts:
		_push_player(impulse)
	_held_blasts.clear()


func _push_player(impulse: Vector3) -> void:
	var tune := Tune.data
	var horiz := Vector3(_player.velocity.x + impulse.x, 0.0, _player.velocity.z + impulse.z)
	if horiz.length() > tune.satchel_max_horiz_mps:
		horiz = horiz.normalized() * tune.satchel_max_horiz_mps

	var vy: float
	if impulse.y > 0.0:
		# Cancels falling velocity so mid-air second satchels launch cleanly.
		vy = minf(maxf(_player.velocity.y, 0.0) * tune.satchel_jump_carry + impulse.y, tune.satchel_max_vert_mps)
	else:
		vy = _player.velocity.y + impulse.y

	# A downward push on a standing player never lifts them: no `blast` cause, so no landing (#1683).
	var cause: StringName = &"other" if vy <= 0.0 and _player.is_on_floor() else &"blast"
	_player.launch(Vector3(horiz.x, vy, horiz.z), cause)


func _damage_target(collider: Node) -> Node3D:
	if collider == null:
		return null
	var hurtbox := collider as HurtboxScript
	if hurtbox != null:
		return hurtbox.damageable.get_parent() as Node3D if hurtbox.damageable != null else null
	var node: Node = collider
	while node is Node3D:
		if DamageableScript.find_on(node) != null:
			return node as Node3D
		if node.has_method(&"apply_damage") and node.get(&"is_weakpoint") == null:
			return node as Node3D
		node = node.get_parent()
	return null


func _is_player_node(node: Node) -> bool:
	return node == _player or _player.is_ancestor_of(node)


func _target_hit_center(target: Node3D) -> Vector3:
	if target.has_method(&"get_hit_center"):
		return target.call(&"get_hit_center") as Vector3
	if target is CharacterBody3D:
		return target.global_position + Vector3.UP * DEFAULT_TARGET_HEIGHT_M
	return target.global_position


func _distance_to_target(origin: Vector3, target: Node3D) -> float:
	var bottom: Vector3 = target.global_position
	var top: Vector3 = _target_hit_center(target)
	return origin.distance_to(_closest_point_on_segment(origin, bottom, top))


func _has_line_of_sight_to_target(
	space: PhysicsDirectSpaceState3D,
	from: Vector3,
	target: Node3D,
	charge_rid: RID,
) -> bool:
	var center: Vector3 = _target_hit_center(target)
	if _has_line_of_sight_to_point(space, from, center, target, charge_rid):
		return true
	if not center.is_equal_approx(target.global_position):
		return _has_line_of_sight_to_point(space, from, target.global_position + Vector3.UP * 0.25, target, charge_rid)
	return false


func _has_line_of_sight_to_point(
	space: PhysicsDirectSpaceState3D,
	from: Vector3,
	to: Vector3,
	target: Node,
	charge_rid: RID,
) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.exclude = [_player.get_rid(), charge_rid]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return true
	var hit_node: Node = hit["collider"] as Node
	return hit_node == target or target.is_ancestor_of(hit_node)


func _world_parent() -> Node:
	if _player != null and _player.get_parent() != null:
		return _player.get_parent()
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.current_scene if tree.current_scene != null else tree.root


func _announce() -> void:
	Events.satchels_changed.emit(satchel_count)


static func _closest_point_on_segment(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.000001:
		return a
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return a + ab * t
