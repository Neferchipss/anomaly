class_name SatchelPickup
extends "res://pickups/pickup.gd"
## Walk over to collect a satchel charge.
## Delegates to `Player/Abilities/Satchel` (or any child exposing `add_satchels`/`add_satchel`)
## when present so charges are never wasted at max capacity; until that ability is attached,
## any living player can collect it and broadcast `Events.pickup_collected(&"satchel", amount)`.

## A pickup placed in the level returns after `Tune.data.satchel_pickup_respawn_s`. Turn off for
## drops spawned by enemies, which stay one-shot.
@export var respawns: bool = true


func _init() -> void:
	pickup_kind = &"satchel"
	amount_field = &"pickup_satchel_amount"


func respawn_delay_s() -> float:
	if not respawns or Tune.data == null:
		return 0.0
	return Tune.data.satchel_pickup_respawn_s


func _try_collect(body: Node3D, amount: float) -> bool:
	var count: int = roundi(amount)
	if count <= 0:
		return false
	var carrier: Node = _find_satchel_carrier(body)
	if carrier != null:
		if carrier.has_method(&"add_satchels"):
			return bool(carrier.call(&"add_satchels", count))
		return bool(carrier.call(&"add_satchel", count))
	return body.get_node_or_null(^"Health") != null


func _find_satchel_carrier(body: Node3D) -> Node:
	var abilities: Node = body.get_node_or_null(^"Abilities")
	if abilities != null:
		# Check most recently added child first so test/override carriers attached under
		# `Abilities` take precedence over the default `Player/Abilities/Satchel` node.
		var children: Array[Node] = abilities.get_children()
		for i: int in range(children.size() - 1, -1, -1):
			if _is_carrier(children[i]):
				return children[i]
	var direct: Node = body.get_node_or_null(^"Abilities/Satchel")
	if direct != null and _is_carrier(direct):
		return direct
	if _is_carrier(body):
		return body
	return null


func _is_carrier(node: Node) -> bool:
	return node.has_method(&"add_satchels") or node.has_method(&"add_satchel")
