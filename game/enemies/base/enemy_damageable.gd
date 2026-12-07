class_name EnemyDamageable
extends Node
## Reusable enemy health & weakpoint damage component.
## Mirrors the `damage` contract (`Damageable`) so enemies work cleanly now and align 1:1 with #68.

const DEAD_BELOW := 0.001

signal damaged(amount: float, source: Node, is_weakpoint: bool)
signal died(source: Node, by_weakpoint: bool)

@export_range(1.0, 10000.0, 1.0) var max_health: float = 60.0:
	set(value):
		max_health = maxf(value, 1.0)
		if not is_dead:
			health = max_health

var health: float = 60.0
var is_dead: bool = false
## Extra multiplier stacked on weakpoint hits (e.g., `Tune.data.parry_weakpoint_mult` while staggered).
var weakpoint_bonus_multiplier: float = 1.0


func _ready() -> void:
	health = max_health
	is_dead = false


## Resets health to `value` and revives the component (useful for pooling and tests).
func set_max_health_and_refill(value: float) -> void:
	is_dead = false
	weakpoint_bonus_multiplier = 1.0
	max_health = value
	health = max_health


## Computes how much damage a hit would deal, without modifying health.
func damage_for(amount: float, is_weakpoint: bool = false) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var mult: float = (Tune.data.weakpoint_multiplier * weakpoint_bonus_multiplier) \
			if is_weakpoint else 1.0
	return minf(amount * mult, health)


## Applies damage (`amount` is pre-multiplier) and returns damage actually dealt.
func apply_damage(amount: float, source: Node, is_weakpoint: bool = false) -> float:
	var dealt: float = damage_for(amount, is_weakpoint)
	if dealt <= 0.0:
		return 0.0
	health = maxf(health - dealt, 0.0)
	if health < DEAD_BELOW:
		health = 0.0
	damaged.emit(dealt, source, is_weakpoint)
	if health == 0.0 and not is_dead:
		is_dead = true
		died.emit(source, is_weakpoint)
		Events.enemy_killed.emit(get_parent(), is_weakpoint)
	return dealt
