class_name EnemyHurtbox
extends StaticBody3D
## Shootable enemy hitbox (body or weakpoint).
## Uses collision layer 3 (mask 0) so movement bodies never collide with it while hitscan rays hit it.

signal hit_received(dealt: float, source: Node, is_weakpoint: bool)

@export var damageable: EnemyDamageable
@export var is_weakpoint: bool = false


func _ready() -> void:
	# Layer 3 (bit 4), mask 0: hitscan rays hit it, CharacterBody3D movement ignores it.
	collision_layer = 4
	collision_mask = 0
	if damageable == null:
		damageable = _find_ancestor_damageable()


## Returns the damage a hit of `amount` (pre-multiplier) would deal to this hurtbox.
func damage_for(amount: float) -> float:
	var target_dmg: EnemyDamageable = _resolve_damageable()
	if target_dmg == null:
		return 0.0
	return target_dmg.damage_for(amount, is_weakpoint)


## Contract `damage` entry point: announces `Events.hit_landed` with `is_weakpoint`, then applies damage.
func hit(
	amount: float,
	source: Node,
	hit_point: Vector3 = Vector3.ZERO,
	hit_normal: Vector3 = Vector3.UP,
) -> float:
	var target_dmg: EnemyDamageable = _resolve_damageable()
	if target_dmg == null:
		return 0.0
	var dealt: float = target_dmg.damage_for(amount, is_weakpoint)
	var point: Vector3 = hit_point if hit_point != Vector3.ZERO else global_position
	# Announced before damage lands so listeners still inspect a living enemy.
	Events.hit_landed.emit(target_dmg.get_parent(), point, hit_normal, dealt, is_weakpoint, false)
	var applied: float = target_dmg.apply_damage(amount, source, is_weakpoint)
	hit_received.emit(applied, source, is_weakpoint)
	return applied


## Compatibility shim for shooters that still call `apply_damage(amount, source)` directly.
func apply_damage(amount: float, source: Node) -> float:
	var target_dmg: EnemyDamageable = _resolve_damageable()
	if target_dmg == null:
		return 0.0
	var applied: float = target_dmg.apply_damage(amount, source, is_weakpoint)
	hit_received.emit(applied, source, is_weakpoint)
	return applied


func _resolve_damageable() -> EnemyDamageable:
	if damageable == null or not is_instance_valid(damageable):
		damageable = _find_ancestor_damageable()
	return damageable


func _find_ancestor_damageable() -> EnemyDamageable:
	var node: Node = get_parent()
	while node != null:
		for child: Node in node.get_children():
			if child is EnemyDamageable:
				return child as EnemyDamageable
		node = node.get_parent()
	return null
