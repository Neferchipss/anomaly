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
	var enemy: Node = get_parent()
	if enemy != null and enemy.has_method(&"_override_damage_for"):
		var override: float = float(enemy.call(&"_override_damage_for", amount, is_weakpoint))
		if override >= 0.0:
			return override
	var mult: float = Tune.data.weakpoint_multiplier if is_weakpoint else 1.0
	if enemy != null:
		if is_weakpoint and enemy.has_method(&"get_weakpoint_multiplier"):
			mult = float(enemy.call(&"get_weakpoint_multiplier"))
		elif not is_weakpoint and &"body_damage_scale" in enemy:
			mult = maxf(float(enemy.get(&"body_damage_scale")), 0.0)
	return clampf(amount * mult, 0.0, health)


func apply_damage(amount: float, source: Node, is_weakpoint := false) -> float:
	var enemy: Node = get_parent()
	if enemy != null and enemy.has_method(&"_should_defer_death_on_hit") \
			and bool(enemy.call(&"_should_defer_death_on_hit", amount, source, is_weakpoint)):
		var dealt: float = damage_for(amount, is_weakpoint)
		if dealt <= 0.0:
			return 0.0
		var health_before: float = health
		var raw: float = raw_damage_for(amount, is_weakpoint)
		health = maxf(health - dealt, 0.0)
		# same order as the base class: the pre-clamp number first, then `damaged`
		damaged_raw.emit(raw, dealt, health_before, source, is_weakpoint)
		damaged.emit(dealt, source, is_weakpoint)
		return dealt
	return super.apply_damage(amount, source, is_weakpoint)


## Completes a deferred death (e.g. Jackal Pouncer corkscrew explosion), emitting `died`
## and `Events.enemy_killed` once per contract `damage`.
func force_kill(source: Node = null, by_weakpoint := false) -> void:
	if _dead:
		return
	health = 0.0
	_dead = true
	died.emit(source, by_weakpoint)
	Events.enemy_killed.emit(get_parent(), by_weakpoint)
