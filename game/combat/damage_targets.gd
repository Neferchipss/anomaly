extends RefCounted
## Which thing a collider belongs to can be hurt (contract `damage`), for area effects.

const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")


## The node to damage for `collider`, or null.
static func of(collider: Node) -> Node:
	var hurtbox := collider as HurtboxScript
	if hurtbox != null:
		return hurtbox.damageable.get_parent() if hurtbox.damageable != null else null
	var node: Node = collider
	while node is Node3D:
		if node.has_method(&"apply_damage") and node.get(&"is_weakpoint") == null:
			return node
		if DamageableScript.find_on(node) != null:
			return node
		node = node.get_parent()
	return null
