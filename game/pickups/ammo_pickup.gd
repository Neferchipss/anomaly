class_name AmmoPickup
extends "res://pickups/pickup.gd"
## Walk over to refill reserve ammo for one Multi-F Gun mode.
## Left in place while that mode is already at max reserve or has infinite reserve.

## Multi-F mode id (`&"rifle"` or `&"volley"`).
@export var weapon_mode: StringName = &"rifle"

## Set for a Scavenger drop: the pickup homes in on this node's feet, through the air.
var fly_to: Node3D


func _init() -> void:
	pickup_kind = &"ammo_rifle"
	amount_field = &"pickup_rifle_ammo"


func _physics_process(delta: float) -> void:
	if is_instance_valid(fly_to):
		global_position = global_position.move_toward(
				fly_to.global_position, Tune.data.skill_scavenger_fly_speed_mps * delta)
	super(delta)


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
