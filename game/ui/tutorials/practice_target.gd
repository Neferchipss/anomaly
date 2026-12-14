extends Node3D
## The demos' practice enemy (contract `damage`): a body and an amber weakpoint mask, counts as
## fodder, can be staggered, and can lunge at the player so there is something to parry.

const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")

## The Claw Jackal's model, seen from outside; the hit shapes below stay as they are.
const MODEL_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"
## Its mask (1.39 m up, 0.47 m forward) lands on the weakpoint ball at 1.75 m.
const MODEL_SCALE := 1.26
const MODEL_BACK_M := 0.59
const STAGGER_COLOR := Color(0.95, 0.92, 0.85, 0.7)
const TELL_COLOR := Color(0.212, 0.941, 1.0, 0.75)
const WINDUP_S := 0.7
const LUNGE_S := 0.18
const LUNGE_DAMAGE := 10.0

var health_points: float = 100.0
var is_dead: bool = false
var staggers: int = 0

var _health: DamageableScript
var _meshes: Array[Node] = []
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
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.5, 0.4)
	_part("Body", box, 0.75, false)
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	_part("Head", ball, 1.75, true)
	_add_model()


func _part(part_name: String, shape: Shape3D, y: float, weakpoint: bool) -> void:
	var body := StaticBody3D.new()
	body.set_script(HurtboxScript)
	body.name = part_name
	body.set(&"damageable", _health)
	body.set(&"is_weakpoint", weakpoint)
	body.position.y = y
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


## The enemy's own `VisualRoot` only: no AI, sounds or hitboxes come with it.
func _add_model() -> void:
	var source := (load(MODEL_SCENE) as PackedScene).instantiate()
	var model := source.get_node(^"VisualRoot") as Node3D
	model.owner = null
	source.remove_child(model)
	source.free()
	model.name = "Model"
	model.rotation.y = PI
	model.scale = Vector3.ONE * MODEL_SCALE
	model.position.z = -MODEL_BACK_M
	add_child(model)
	if model.has_method(&"update_pose"):
		model.call(&"update_pose", 0.0, 0.0)
	_meshes = model.find_children("*", "MeshInstance3D", true, false)


## Washes the whole model in `color` (stagger, parry tell); a clear colour takes it off.
func _tint(color: Color) -> void:
	var material: StandardMaterial3D = null
	if color.a > 0.0:
		material = StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
	for mesh: Node in _meshes:
		(mesh as MeshInstance3D).material_overlay = material


func get_hit_center() -> Vector3:
	return global_position + Vector3.UP * 1.0


func head_position() -> Vector3:
	return global_position + Vector3.UP * 1.75


func get_effective_max_health() -> float:
	return health_points


func apply_stagger(seconds: float, _weakpoint_mult: float) -> void:
	staggers += 1
	_stagger_left = seconds
	_tint(STAGGER_COLOR)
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
	_tint(TELL_COLOR)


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
			_tint(Color.TRANSPARENT)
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
