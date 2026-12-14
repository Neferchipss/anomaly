class_name BossPlasmaBolt
extends ParryableProjectile
## The Core's plasma orb (contract `boss`, `parryable`). Parried, it does not go back to the Core
## but into the nearest live valve (`BossCore.nearest_live_valve_hitbox`), and damages it.

## Weakpoint colliders sit on layer 3 (bit 4); the orb flies through them.
const WEAKPOINT_LAYER_BIT := 4

## The orb burst against something: a wall, the player or (parried) a valve.
signal impacted(at: Vector3)

var core: Node

## The parry cue: a glint that lights `enemy_tell_committed_s` before contact.
var _tell: ParryTell


func fire(shooter: Node3D, from: Vector3, target: Node3D, speed_mps: float) -> void:
	super.fire(shooter, from, target, speed_mps)
	_tick_cue()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_tick_cue()


func _tick_cue() -> void:
	if reflected or not is_instance_valid(_target):
		if _tell != null:
			_tell.stop_tell()
		return
	var left_s: float = ParryTell.seconds_to_contact(global_position, _target, velocity.length(), radius_m)
	if left_s > Tune.data.enemy_tell_committed_s:
		return
	if _tell == null:
		_tell = ParryTell.new()
		_tell.name = "ParryTell"
		_tell.glint_size_m = radius_m * 3.5
		_tell.enable_light = false # the bolt already carries the bolt lamp (#798)
		add_child(_tell)
		_tell.start_tell(INF)
	if left_s <= Tune.data.enemy_tell_crescendo_s:
		_tell.start_crescendo()


func _hits_wall(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 0xFFFFFFFF & ~WEAKPOINT_LAYER_BIT
	var skipped: Array[RID] = []
	for body: Node in [_shooter, _target]:
		if is_instance_valid(body) and body is CollisionObject3D:
			skipped.append((body as CollisionObject3D).get_rid())
	query.exclude = skipped
	var hit: bool = not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	if hit:
		impacted.emit(global_position)
	return hit


func _on_landed(target: Node) -> void:
	impacted.emit(global_position)
	super._on_landed(target)


func _fly_back(delta: float) -> void:
	var valve: Node3D = null
	if is_instance_valid(core) and core.has_method(&"nearest_live_valve_hitbox"):
		valve = core.call(&"nearest_live_valve_hitbox", global_position) as Node3D
	if valve == null:
		super._fly_back(delta)
		return
	var speed: float = velocity.length()
	var step: float = speed * delta
	if global_position.distance_to(valve.global_position) > maxf(step, radius_m):
		velocity = global_position.direction_to(valve.global_position) * speed
		global_position += velocity * delta
		return
	# reflected damage never fills Rage (D-002), even on a weakpoint
	var rage: Node = _holder.get_node_or_null(^"Rage") if is_instance_valid(_holder) else null
	if rage != null:
		rage.set(&"gain_blocked", true)
	valve.call(&"hit", Tune.data.boss_core_plasma_reflect_damage,
			_holder if is_instance_valid(_holder) else null)
	if rage != null:
		rage.set(&"gain_blocked", false)
	impacted.emit(global_position)
	queue_free()
