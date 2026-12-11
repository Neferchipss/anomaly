class_name ParryableProjectile
extends Node3D
## A slow, straight, parryable shot. Needs a `ParryableAttack` child named `Attack`
## (kind PROJECTILE). Parried, it flies back into its shooter's weakpoint.

const AttackScript := preload("res://combat/parryable_attack.gd")

## Enemy shots; the Rage Burst can destroy them.
const GROUP := &"enemy_projectile"
## The target's capsule, feet to head, for the contact test.
const TARGET_FOOT_M := 0.3
const TARGET_HEAD_M := 1.8
const TARGET_RADIUS_M := 0.4

@export_range(0.05, 2.0, 0.05) var radius_m: float = 0.25

var velocity := Vector3.ZERO
var reflected := false

var _shooter: Node3D
var _target: Node3D
var _holder: Node
var _life_left: float = 0.0
## Touching the target, waiting to hear whether it was parried.
var _held := false

@onready var attack: AttackScript = $Attack


## Launches from `from` toward `target`'s chest. Call after adding it to the tree.
func fire(shooter: Node3D, from: Vector3, target: Node3D, speed_mps: float) -> void:
	_shooter = shooter
	_target = target
	global_position = from
	velocity = from.direction_to(target.global_position + Vector3.UP * 1.2) * speed_mps
	_life_left = Tune.data.parry_projectile_life_s
	add_to_group(GROUP)
	attack.attacker = shooter
	attack.parried.connect(_on_parried)
	attack.landed.connect(_on_landed)
	attack.arm()


func _physics_process(delta: float) -> void:
	if _held:
		return
	_life_left -= delta
	if _life_left <= 0.0:
		queue_free()
	elif reflected:
		_fly_back(delta)
	else:
		_fly(delta)


func _fly(delta: float) -> void:
	var from: Vector3 = global_position
	var to: Vector3 = from + velocity * delta
	if is_instance_valid(_target):
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to,
				_target.global_position + Vector3.UP * TARGET_FOOT_M,
				_target.global_position + Vector3.UP * TARGET_HEAD_M)
		if closest[0].distance_to(closest[1]) <= radius_m + TARGET_RADIUS_M:
			global_position = closest[0]
			_held = true
			attack.strike(_target, closest[0] - velocity.normalized() * 2.0)
			return
	if _hits_wall(from, to):
		queue_free()
		return
	global_position = to


func _hits_wall(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var skipped: Array[RID] = []
	for body: Node in [_shooter, _target]:
		if is_instance_valid(body) and body is CollisionObject3D:
			skipped.append((body as CollisionObject3D).get_rid())
	query.exclude = skipped
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _fly_back(delta: float) -> void:
	if not is_instance_valid(_shooter):
		queue_free()
		return
	var weakpoint: Node3D = _find_weakpoint(_shooter)
	var aim: Vector3 = _shooter.global_position + Vector3.UP
	if weakpoint != null:
		aim = weakpoint.global_position
	var speed: float = velocity.length()
	var step: float = speed * delta
	if global_position.distance_to(aim) > maxf(step, radius_m):
		velocity = global_position.direction_to(aim) * speed
		global_position += velocity * delta
		return
	# reflected damage never fills Rage (D-002), even on a weakpoint
	var rage: Node = _holder.get_node_or_null(^"Rage") if is_instance_valid(_holder) else null
	if rage != null:
		rage.set(&"gain_blocked", true)
	_hit_shooter(weakpoint)
	if rage != null:
		rage.set(&"gain_blocked", false)
	queue_free()


func _hit_shooter(weakpoint: Node3D) -> void:
	var amount: float = Tune.data.parry_reflect_damage
	var source: Node = _holder if is_instance_valid(_holder) else null
	# `SatchelDrops` reads this while the kill is announced
	_shooter.set_meta(AttackScript.REFLECTED_HIT_META, true)
	_deal_reflect(weakpoint, amount, source)
	# a shooter whose death is deferred (a Kite's crash fall) announces its kill later: keep the flag
	if is_instance_valid(_shooter) and not _is_dying(_shooter):
		_shooter.remove_meta(AttackScript.REFLECTED_HIT_META)


## True while the shooter has no health left but has not announced its death yet.
static func _is_dying(shooter: Node) -> bool:
	var left: Variant = shooter.get(&"health")
	return shooter.get(&"is_dead") != true and left is float and left <= 0.0


func _deal_reflect(weakpoint: Node3D, amount: float, source: Node) -> void:
	if weakpoint != null:
		weakpoint.call(&"hit", amount, source)
		return
	var health: Damageable = Damageable.find_on(_shooter)
	if health != null:
		health.apply_damage(amount, source)
	elif _shooter.has_method(&"apply_damage"):
		_shooter.call(&"apply_damage", amount, source)


## The first child, at any depth, that is a weakpoint with `hit()` (EnemyWeakpoint or Hurtbox).
func _find_weakpoint(node: Node) -> Node3D:
	for child: Node in node.get_children():
		if child is Node3D and child.get(&"is_weakpoint") == true and child.has_method(&"hit"):
			return child as Node3D
		var found: Node3D = _find_weakpoint(child)
		if found != null:
			return found
	return null


func _on_parried(by: Node) -> void:
	_held = false
	reflected = true
	_holder = by
	remove_from_group(GROUP)
	velocity = -velocity * Tune.data.parry_reflect_speed_mult
	_life_left = Tune.data.parry_projectile_life_s


func _on_landed(_hit: Node) -> void:
	queue_free()
