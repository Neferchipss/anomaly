class_name SatchelCharge
extends CharacterBody3D
## Thrown satchel charge physics body (`Player/Abilities/Satchel`).
## Flies under gravity, sticks flush to the first surface or enemy hit, and follows moving bodies
## until detonated. Gameplay numbers live in `Tune.data`.

signal stuck_to(body: Node3D, normal: Vector3)

const TIME_EPSILON := 0.0001
## Half-height of the charge pack so it sits flush on contact surfaces.
const SURFACE_OFFSET_M := 0.05
## Extra clearance along `stuck_normal` for line-of-sight queries on detonation.
const LOS_OFFSET_M := 0.04
const FLIGHT_SPIN_RAD_S := 8.0
const BEACON_IDLE_HZ := 3.0
const BEACON_ARMED_HZ := 9.0
const BEACON_DIM_ENERGY := 0.6
const BEACON_BRIGHT_ENERGY := 3.2
const FLASH_DURATION_S := 0.22

var is_stuck: bool = false
var stuck_body: Node3D = null
var stuck_normal: Vector3 = Vector3.UP
var age_s: float = 0.0

var _saved_layer: int = 0
var _saved_mask: int = 1
var _stuck_local_transform: Transform3D = Transform3D.IDENTITY
var _stuck_local_normal: Vector3 = Vector3.UP
var _beacon_mat: StandardMaterial3D = null

@onready var _visual: Node3D = %Visual
@onready var _beacon: MeshInstance3D = %Beacon


func _ready() -> void:
	_saved_layer = collision_layer
	_saved_mask = collision_mask
	if _beacon != null:
		var mat := _beacon.get_surface_override_material(0) as StandardMaterial3D
		if mat != null:
			_beacon_mat = mat.duplicate() as StandardMaterial3D
			_beacon.set_surface_override_material(0, _beacon_mat)


func _physics_process(delta: float) -> void:
	age_s += delta
	_tick_beacon()
	if is_stuck:
		_follow_stuck_body()
		return
	var half_g: float = Tune.data.satchel_gravity_mps2 * delta * 0.5
	velocity.y -= half_g
	var collision: KinematicCollision3D = move_and_collide(velocity * delta)
	if collision != null:
		_stick_to_collision(collision)
		return
	velocity.y -= half_g
	if _visual != null:
		_visual.rotation.x += FLIGHT_SPIN_RAD_S * delta


## Initializes the thrown charge from `origin` with `initial_velocity`, ignoring `thrower`.
func launch(origin: Vector3, initial_velocity: Vector3, thrower: CollisionObject3D = null) -> void:
	global_position = origin
	velocity = initial_velocity
	age_s = 0.0
	is_stuck = false
	stuck_body = null
	stuck_normal = Vector3.UP
	if thrower != null and is_instance_valid(thrower):
		add_collision_exception_with(thrower)


## True once the minimum arming time has elapsed.
func is_armed() -> bool:
	return age_s >= Tune.data.satchel_arm_time_s - TIME_EPSILON


## Origin offset slightly off a stuck surface so detonation LOS rays do not self-occlude.
func get_los_origin() -> Vector3:
	if is_stuck:
		return global_position + stuck_normal * LOS_OFFSET_M
	return global_position


## Forces attachment onto a surface point/normal (used when thrown flush against an immediate surface).
func stick_at(world_pos: Vector3, normal: Vector3, body: Node3D = null) -> void:
	var n: Vector3 = normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	is_stuck = true
	velocity = Vector3.ZERO
	stuck_normal = n
	stuck_body = body
	collision_layer = 0
	collision_mask = 0
	global_transform = Transform3D(_basis_from_up(n), world_pos + n * SURFACE_OFFSET_M)
	if _visual != null:
		_visual.rotation = Vector3.ZERO
	if stuck_body != null and is_instance_valid(stuck_body) and stuck_body.is_inside_tree():
		_stuck_local_transform = stuck_body.global_transform.affine_inverse() * global_transform
		_stuck_local_normal = (stuck_body.global_transform.basis.inverse() * n).normalized()
	else:
		stuck_body = null
	stuck_to.emit(stuck_body, stuck_normal)


## Spawns a brief comic-styled detonation flash under `parent` that frees itself automatically.
static func spawn_blast_flash(parent: Node, origin: Vector3, radius: float) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var root := Node3D.new()
	root.name = "SatchelBlastFlash"
	parent.add_child(root)
	root.global_position = origin

	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.5
	core_mesh.height = 1.0
	core_mesh.radial_segments = 16
	core_mesh.rings = 8
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.albedo_color = Color(1.0, 0.48, 0.14, 0.85)
	core_mesh.material = core_mat

	var core := MeshInstance3D.new()
	core.mesh = core_mesh
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 0.96
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 8
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.0784, 0.0627, 0.0706, 0.9)
	ring_mesh.material = ring_mat

	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	var target_scale: float = maxf(radius * 0.7, 1.0)
	var tween: Tween = root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(core, ^"scale", Vector3.ONE * target_scale, FLASH_DURATION_S).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(core_mat, ^"albedo_color:a", 0.0, FLASH_DURATION_S)
	tween.tween_property(ring, ^"scale", Vector3.ONE * (target_scale * 1.15), FLASH_DURATION_S).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(ring_mat, ^"albedo_color:a", 0.0, FLASH_DURATION_S)
	tween.chain().tween_callback(root.queue_free)


func _stick_to_collision(collision: KinematicCollision3D) -> void:
	var collider: Node3D = collision.get_collider() as Node3D
	stick_at(collision.get_position(), collision.get_normal(), collider)


func _follow_stuck_body() -> void:
	if stuck_body == null:
		return
	if not is_instance_valid(stuck_body) or not stuck_body.is_inside_tree() \
			or _reports_dead(stuck_body) or stuck_body.get(&"is_broken") == true:
		_detach()
		return
	global_transform = stuck_body.global_transform * _stuck_local_transform
	stuck_normal = (stuck_body.global_transform.basis * _stuck_local_normal).normalized()


## `is_dead` is a method on some enemies and a `bool` property on others.
static func _reports_dead(body: Node3D) -> bool:
	if body.has_method(&"is_dead"):
		return body.call(&"is_dead") == true
	return body.get(&"is_dead") == true


func _detach() -> void:
	stuck_body = null
	is_stuck = false
	stuck_normal = Vector3.UP
	velocity = Vector3.ZERO
	collision_layer = _saved_layer
	collision_mask = _saved_mask


func _tick_beacon() -> void:
	if _beacon_mat == null:
		return
	var hz: float = BEACON_ARMED_HZ if is_armed() else BEACON_IDLE_HZ
	var pulse: float = 0.5 + 0.5 * sin(age_s * TAU * hz)
	_beacon_mat.emission_energy_multiplier = lerpf(BEACON_DIM_ENERGY, BEACON_BRIGHT_ENERGY, pulse)


static func _basis_from_up(up: Vector3) -> Basis:
	var y: Vector3 = up.normalized()
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)
