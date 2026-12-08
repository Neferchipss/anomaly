class_name EnemyDamageable
extends "res://combat/damageable.gd"
## `Damageable` subclass for `EnemyBase` (contract `damage`).
## Routes weakpoint stagger bonuses (`EnemyBase.get_weakpoint_multiplier()`) and
## non-weakpoint body scaling (`EnemyBase.body_damage_scale`, e.g. Herald cables)
## through `damage_for()`, so both `MultiF`'s `Events.hit_landed` readout and
## `apply_damage()` compute the exact same damage.


func _ready() -> void:
	if max_health <= 0.0:
		var parent_node: Node = get_parent()
		if parent_node != null and parent_node.has_method(&"get_effective_max_health"):
			max_health = float(parent_node.call(&"get_effective_max_health"))
		else:
			max_health = Tune.data.enemy_default_health


func damage_for(amount: float, is_weakpoint := false) -> float:
	if _dead or amount <= 0.0:
		return 0.0
	var mult: float = Tune.data.weakpoint_multiplier if is_weakpoint else 1.0
	var enemy: Node = get_parent()
	if enemy != null:
		if is_weakpoint and enemy.has_method(&"get_weakpoint_multiplier"):
			mult = float(enemy.call(&"get_weakpoint_multiplier"))
		elif not is_weakpoint and &"body_damage_scale" in enemy:
			mult = maxf(float(enemy.get(&"body_damage_scale")), 0.0)
	return clampf(amount * mult, 0.0, health)
