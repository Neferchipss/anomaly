extends Node
## Rage Burst (`Player/Abilities/RageBurst`, DESIGN → Signature mechanic, D-002): pressing `rage`
## again while Rage is active, once per activation. A shockwave around the player that damages,
## staggers and knocks back, and destroys enemy projectiles.

## Mirrors `Events.rage_burst`. `position` is the centre of the shockwave.
signal burst(position: Vector3, radius: float)

const DamageTargets := preload("res://combat/damage_targets.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const ProjectileScript := preload("res://combat/parryable_projectile.gd")
const AttackScript := preload("res://combat/parryable_attack.gd")
const CENTRE_M := 1.0
## Line of sight to a target also tries this height above its feet (as `satchel.gd`).
const LOS_FEET_LIFT_M := 0.25
const CHARACTER_CENTRE_M := 1.0
const MAX_COLLIDERS := 256
## Placeholder shockwave, until the effect exists.
const RING_S := 0.3
const RING_COLOR := Color(1.0, 0.25, 0.12, 0.9)

var rage_active := false
## True once this activation's Burst has been used.
var used := false

var _activated_frame: int = -1

@onready var _player: Player = owner as Player


func _ready() -> void:
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"rage"):
		try_burst()


func can_burst() -> bool:
	# the press that activated Rage must not also spend the Burst
	return rage_active and not used and _player.input_enabled \
			and Engine.get_physics_frames() != _activated_frame


func try_burst() -> bool:
	if not can_burst():
		return false
	used = true
	var centre: Vector3 = _player.global_position + Vector3.UP * CENTRE_M
	var aftershock: bool = Skills.owns(&"aftershock")
	var radius: float = Tune.data.skill_aftershock_burst_radius_m if aftershock \
			else Tune.data.rage_burst_radius_m
	_destroy_projectiles(centre, radius)
	var space := _player.get_world_3d().direct_space_state
	for target: Node in _targets(centre, radius):
		if _has_line_of_sight(space, centre, target as Node3D):
			_hit(target as Node3D, centre)
	# knockback: enemies and props react to this themselves (contract `event-bus`)
	Events.explosion.emit(centre, radius, Tune.data.rage_burst_knockback_mps, _player)
	_show_ring(centre, radius)
	burst.emit(centre, radius)
	_announce(centre, radius, aftershock)
	return true


## Emits `Events.rage_burst`. D-005 Aftershock also keeps Herald cables snapped longer: the Herald
## reads `herald_burst_snap_s` while handling the signal, so the longer time is there only for the emit.
func _announce(centre: Vector3, radius: float, aftershock: bool) -> void:
	var usual_snap_s: float = Tune.data.herald_burst_snap_s
	if aftershock:
		Tune.data.herald_burst_snap_s = Tune.data.skill_aftershock_cable_snap_s
	Events.rage_burst.emit(centre, radius)
	Tune.data.herald_burst_snap_s = usual_snap_s


## Everything hurtable with a collider inside the sphere, once each.
func _targets(centre: Vector3, radius: float) -> Array[Node]:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, centre)
	query.collide_with_areas = true
	query.exclude = [_player.get_rid()]
	var targets: Array[Node] = []
	for found: Dictionary in _player.get_world_3d().direct_space_state.intersect_shape(query, MAX_COLLIDERS):
		var collider := found["collider"] as Node3D
		if collider == null:
			continue
		var target: Node = DamageTargets.of(collider)
		if target is Node3D and target != _player and not targets.has(target):
			targets.append(target)
	return targets


## Clear sight from the burst centre to the target: its centre, then a point 0.25 m above its feet,
## as `satchel.gd` does. Only world geometry blocks; the player's and the target's own bodies don't.
func _has_line_of_sight(space: PhysicsDirectSpaceState3D, from: Vector3, target: Node3D) -> bool:
	var centre: Vector3 = _target_centre(target)
	if _ray_clear(space, from, centre, target):
		return true
	if not centre.is_equal_approx(target.global_position):
		return _ray_clear(space, from, target.global_position + Vector3.UP * LOS_FEET_LIFT_M, target)
	return false


func _ray_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, target: Node3D) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return true
	var hit_node := hit["collider"] as Node
	return hit_node == target or target.is_ancestor_of(hit_node)


## Same rule as `satchel.gd`: an enemy's `get_hit_center`, else the middle of a character, else its origin.
static func _target_centre(target: Node3D) -> Vector3:
	if target.has_method(&"get_hit_center"):
		return target.call(&"get_hit_center") as Vector3
	if target is CharacterBody3D:
		return target.global_position + Vector3.UP * CHARACTER_CENTRE_M
	return target.global_position


func _hit(target: Node3D, centre: Vector3) -> void:
	var amount: float = Tune.data.rage_burst_damage
	var health: DamageableScript = DamageableScript.find_on(target)
	var dealt: float = amount
	if target.has_method(&"damage_for"):
		dealt = target.call(&"damage_for", amount)
	elif health != null:
		dealt = health.damage_for(amount)
	var point: Vector3 = target.global_position + Vector3.UP * CENTRE_M
	Events.hit_landed.emit(target, point, point.direction_to(centre), dealt, false, false)
	if target.has_method(&"apply_damage"):
		target.call(&"apply_damage", amount, _player)
	else:
		health.apply_damage(amount, _player)
	if is_instance_valid(target) and target.has_method(&"apply_stagger"):
		# 1.0: the Burst adds no weakpoint bonus of its own
		target.call(&"apply_stagger", Tune.data.rage_burst_stagger_s, 1.0)
		var rage: Node = _player.get_node_or_null(^"Rage")
		if rage != null:
			rage.call(&"mark_cold_read", target)


func _destroy_projectiles(centre: Vector3, radius: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(ProjectileScript.GROUP):
		var shot := node as Node3D
		if shot == null or shot.global_position.distance_to(centre) > radius:
			continue
		var attack := shot.get_node_or_null(^"Attack") as AttackScript
		if attack != null:
			attack.disarm()
		shot.remove_from_group(ProjectileScript.GROUP)
		shot.queue_free()


func _show_ring(centre: Vector3, radius: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = RING_COLOR
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.9
	mesh.outer_radius = 1.0
	mesh.rings = 64
	mesh.material = material
	var ring := MeshInstance3D.new()
	ring.name = "RageBurstRing"
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	_player.add_child(ring)
	# below the chest, so it reads as a wave crossing the floor
	ring.global_position = centre + Vector3.DOWN * (CENTRE_M * 0.6)
	ring.scale = Vector3.ONE * 0.5
	var tween: Tween = ring.create_tween().set_parallel(true)
	tween.tween_property(ring, ^"scale", Vector3(radius, 1.0, radius), RING_S)
	tween.tween_property(material, ^"albedo_color:a", 0.0, RING_S).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


func _on_rage_activated() -> void:
	rage_active = true
	used = false
	_activated_frame = Engine.get_physics_frames()


func _on_rage_ended() -> void:
	rage_active = false
