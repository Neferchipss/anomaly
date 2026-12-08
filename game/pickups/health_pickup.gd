class_name HealthPickup
extends "res://pickups/pickup.gd"
## Walk over to heal. Left in place while the player is at full health or dead.


func _init() -> void:
	pickup_kind = &"health"
	amount_field = &"health_small_heal"


func _try_collect(body: Node3D, amount: float) -> bool:
	var health: Node = body.get_node_or_null(^"Health")
	return health != null and health.has_method(&"heal") and bool(health.call(&"heal", amount))
