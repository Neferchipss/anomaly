extends "res://pickups/health_drops.gd"
## DESIGN → Parry: an enemy that dies while parry-staggered, or to its own reflected shot, leaves a
## satchel. It claims the limit shared with Return Charge (`SatchelRefundLimit`), and this node's physics
## process is what counts that limit down. Child of `Player`, shares the floor
## search and clear-on-death of `HealthDrops`. No drop while the player carries the maximum.

const SATCHEL_PICKUP := preload("res://pickups/satchel_pickup.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")
const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	LimitScript.advance(delta)


func restart_clear() -> void:
	super()
	LimitScript.reset()


func _on_enemy_killed(enemy: Node, _by_weakpoint: bool) -> void:
	var body := enemy as Node3D
	if body == null:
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
	if not LimitScript.try_claim():
		return
	_drop_satchel.call_deferred(body.global_position)


func _drop_satchel(from: Vector3) -> void:
	var floor_point: Variant = _floor_below(from)
	if floor_point == null:
		return
	var pickup: Node3D = SATCHEL_PICKUP.instantiate()
	pickup.set(&"respawns", false)
	pickup.position = floor_point
	add_child(pickup)
