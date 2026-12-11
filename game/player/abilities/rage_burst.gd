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
const MAX_COLLIDERS := 256
## Set on an enemy while the Burst's stagger lasts: a weakpoint kill then always drops health.
const STAGGERED_META := &"rage_burst_staggered"
## Placeholder shockwave, until the effect exists.
const RING_S := 0.3
const RING_COLOR := Color(1.0, 0.25, 0.12, 0.9)

var rage_active := false
## True once this activation's Burst has been used.
var used := false

var _activated_frame: int = -1
## Enemies carrying `STAGGERED_META`.
var _marked: Array[Node] = []

@onready var _player: Player = owner as Player


func _ready() -> void:
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)


func _physics_process(_delta: float) -> void:
	_clear_ended_marks()
	if RageChord.just_pressed():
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
	for target: Node in _targets(centre, radius):
		_hit(target as Node3D, centre)
	# knockback: enemies and props react to this themselves (contract `event-bus`)
	Events.explosion.emit(centre, radius, Tune.data.rage_burst_knockback_mps, _player)
	_show_ring(centre, radius)
	burst.emit(centre, radius)
	Events.rage_burst_spent.emit()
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
		_mark_staggered(target)


func _mark_staggered(target: Node) -> void:
	if target.has_method(&"is_staggered") and target.call(&"is_staggered"):
		target.set_meta(STAGGERED_META, true)
		if not _marked.has(target):
			_marked.append(target)


## Polled, not `stagger_ended`: `EnemyBase` never emits it when a stagger with no weakpoint bonus
## (the Burst's) runs out. A kill is announced within the hit, so the mark is still there for it.
func _clear_ended_marks() -> void:
	for i: int in range(_marked.size() - 1, -1, -1):
		var target: Variant = _marked[i]
		if is_instance_valid(target) and target.call(&"is_staggered"):
			continue
		if is_instance_valid(target):
			target.remove_meta(STAGGERED_META)
		_marked.remove_at(i)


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
