extends "res://pickups/health_drops.gd"
## DESIGN → Parry: an enemy that dies while parry-staggered, or to its own reflected shot, leaves a
## satchel, at most once per `satchel_parry_drop_cooldown_s`. Child of `Player`, shares the floor
## search and clear-on-death of `HealthDrops`. No drop while the player carries the maximum.

const SATCHEL_PICKUP := preload("res://pickups/satchel_pickup.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")

## Seconds until the next parry kill may drop; counts down in physics time.
var cooldown_left: float = 0.0


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)


func _on_enemy_killed(enemy: Node, _by_weakpoint: bool) -> void:
	var body := enemy as Node3D
	if body == null or cooldown_left > 0.0:
		return
	if not (body.has_meta(AttackScript.PARRY_STAGGER_META) or body.has_meta(AttackScript.REFLECTED_HIT_META)):
		return
	# no satchel pickups in a level where the satchel is still locked (#1564)
	if not ToolUnlocks.allows(get_parent(), ToolUnlocks.SATCHEL):
		return
	var carrier: Node = get_parent().get_node_or_null(^"Abilities/Satchel")
	if carrier != null and carrier.has_method(&"get_satchel_count") \
			and int(carrier.call(&"get_satchel_count")) >= Tune.data.satchel_max:
		return
	cooldown_left = Tune.data.satchel_parry_drop_cooldown_s
	_drop_satchel.call_deferred(body.global_position)


func _drop_satchel(from: Vector3) -> void:
	var floor_point: Variant = _floor_below(from)
	if floor_point == null:
		return
	var pickup: Node3D = SATCHEL_PICKUP.instantiate()
	pickup.set(&"respawns", false)
	pickup.position = floor_point
	add_child(pickup)
