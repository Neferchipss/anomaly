class_name WeakpointHitbox
extends StaticBody3D
## Distinct hitbox for an enemy weakpoint (e.g., Jackal Claw's glowing amber mask).
## Sits on collision layer 3 (bit 4) with mask 0 so physical bodies never collide with it,
## while hitscan raycasts (default full mask) strike it cleanly before the body capsule.

@export var is_weakpoint: bool = true
## Optional path to the owning enemy node; when empty, searches ancestors for `apply_damage`.
@export var enemy_path: NodePath = NodePath("")

var _enemy: Node


func _ready() -> void:
	_enemy = _resolve_enemy()


## Returns the owning enemy node this hitbox forwards damage to.
func get_enemy() -> Node:
	if not is_instance_valid(_enemy):
		_enemy = _resolve_enemy()
	return _enemy


## Compatible with Multi-F Gun raycasts (`apply_damage(amount, source)`) and direct test calls.
func apply_damage(
	amount: float,
	source: Node = null,
	hit_point: Vector3 = Vector3.ZERO,
	hit_normal: Vector3 = Vector3.UP,
) -> float:
	var target_enemy: Node = get_enemy()
	if target_enemy == null or not target_enemy.has_method(&"apply_damage"):
		return 0.0
	var point: Vector3 = hit_point if hit_point != Vector3.ZERO else global_position
	return float(target_enemy.call(&"apply_damage", amount, source, is_weakpoint, point, hit_normal))


## Alias matching the `Hurtbox.hit(amount, source)` contract shape.
func hit(amount: float, source: Node = null) -> float:
	return apply_damage(amount, source, global_position, Vector3.UP)


func _resolve_enemy() -> Node:
	if not enemy_path.is_empty():
		var explicit: Node = get_node_or_null(enemy_path)
		if explicit != null:
			return explicit
	var node: Node = get_parent()
	while node != null:
		if node.has_method(&"apply_damage") and node != self:
			return node
		node = node.get_parent()
	return null
