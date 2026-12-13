extends Node3D
## The demos' practice enemy (contract `damage`): a body and an amber weakpoint head, counts as
## fodder, can be staggered, and can lunge at the player so there is something to parry.

const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")

const BODY_COLOR := Color(0.55, 0.16, 0.12)
const HEAD_COLOR := Color(1.0, 0.698, 0.122)
const STAGGER_COLOR := Color(0.95, 0.92, 0.85)
const TELL_COLOR := Color(0.1, 0.85, 0.95)
const WINDUP_S := 0.7
const LUNGE_S := 0.18
const LUNGE_DAMAGE := 10.0

var health_points: float = 100.0
var is_dead: bool = false
var staggers: int = 0

var _health: DamageableScript
var _body_material: StandardMaterial3D
var _stagger_left: float = 0.0
var _lunge_t: float = -1.0
var _home := Vector3.ZERO
var _toward := Vector3.ZERO
var _victim: Node3D


func _ready() -> void:
	add_to_group(&"enemy")
	add_to_group(&"jackal_claw")
	_health = DamageableScript.new()
	_health.name = "Damageable"
	_health.max_health = health_points
	add_child(_health)
	_health.died.connect(_on_died)
	_body_material = _material(BODY_COLOR, 0.0)
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.5, 0.4)
	var mesh := BoxMesh.new()
	mesh.size = box.size
	_part("Body", box, mesh, _body_material, 0.75, false)
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = ball.radius
	ball_mesh.height = ball.radius * 2.0
	_part("Head", ball, ball_mesh, _material(HEAD_COLOR, 0.7), 1.75, true)


func _part(part_name: String, shape: Shape3D, mesh: Mesh, material: Material, y: float,
		weakpoint: bool) -> void:
	var body := StaticBody3D.new()
	body.set_script(HurtboxScript)
	body.name = part_name
	body.set(&"damageable", _health)
	body.set(&"is_weakpoint", weakpoint)
	body.position.y = y
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	add_child(body)


func _material(color: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


func get_hit_center() -> Vector3:
	return global_position + Vector3.UP * 1.0


func head_position() -> Vector3:
	return global_position + Vector3.UP * 1.75


func get_effective_max_health() -> float:
	return health_points


func apply_stagger(seconds: float, _weakpoint_mult: float) -> void:
	staggers += 1
	_stagger_left = seconds
	_body_material.albedo_color = STAGGER_COLOR
	rotation.z = 0.25


func is_staggered() -> bool:
	return _stagger_left > 0.0


## Glows cyan, then jumps at `player`; the hit goes through `Player.apply_damage`, so a parry takes it.
func lunge_at(player: Node3D) -> void:
	if is_dead:
		return
	_victim = player
	_home = position
	_toward = player.position + (position - player.position).normalized() * 1.2
	_toward.y = position.y
	_lunge_t = 0.0
	_body_material.albedo_color = TELL_COLOR


func is_parryable() -> bool:
	return _lunge_t >= WINDUP_S


func try_parry(_by: Node) -> void:
	_lunge_t = -1.0
	position = _home
	apply_stagger(1.5, 1.0)


func _physics_process(delta: float) -> void:
	if _stagger_left > 0.0:
		_stagger_left -= delta
		if _stagger_left <= 0.0:
			_body_material.albedo_color = BODY_COLOR
			rotation.z = 0.0
	if _lunge_t < 0.0:
		return
	_lunge_t += delta
	if _lunge_t < WINDUP_S:
		return
	var t: float = minf((_lunge_t - WINDUP_S) / LUNGE_S, 1.0)
	position = _home.lerp(_toward, t)
	if t >= 1.0:
		_lunge_t = -1.0
		if is_instance_valid(_victim):
			_victim.call(&"apply_damage", LUNGE_DAMAGE, self)


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	is_dead = true
	_lunge_t = -1.0
	visible = false
	for child: Node in get_children():
		if child is CollisionObject3D:
			(child as CollisionObject3D).collision_layer = 0
	remove_from_group(&"enemy")
	remove_from_group(&"jackal_claw")
