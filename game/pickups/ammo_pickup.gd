class_name AmmoPickup
extends "res://pickups/pickup.gd"
## Walk over to refill reserve ammo for one Multi-F Gun mode.
## Left in place while that mode is already at max reserve or has infinite reserve.

## Multi-F mode id (`&"rifle"` or `&"volley"`).
@export var weapon_mode: StringName = &"rifle"


func _init() -> void:
	pickup_kind = &"ammo_rifle"
	amount_field = &"pickup_rifle_ammo"


func _try_collect(body: Node3D, amount: float) -> bool:
	var gun: Node = _find_gun(body)
	if gun == null or not gun.has_method(&"add_reserve"):
		return false
	return bool(gun.call(&"add_reserve", weapon_mode, roundi(amount)))


func _find_gun(body: Node3D) -> Node:
	var direct: Node = body.get_node_or_null(^"Camera/MultiF")
	if direct != null:
		return direct
	if body.has_method(&"add_reserve"):
		return body
	return body.find_child("MultiF", true, false)
