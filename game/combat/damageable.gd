class_name Damageable
extends Node
## Health for any enemy or prop (contract `damage`). Add it as a direct child of the thing it protects:
## that parent is what `hit_landed` and `Events.enemy_killed` report.

## Stand-in for "no health limit" while `raw_damage_for` asks for the unclamped damage.
const UNCLAMPED_HEALTH := 1.0e30

## Set by a weapon around a hit that kills whatever the health is (Hot Volley): its huge amount is no real
## damage number, so the raw damage is the health it took.
var instant_kill_hit: bool = false

signal damaged(amount: float, source: Node, is_weakpoint: bool)
signal died(source: Node, by_weakpoint: bool)
## Same hit as `damaged`, with the damage before it was clamped to the health left (`raw_amount`)
## and the health left before the hit. Listeners that only want the dealt amount keep `damaged`.
signal damaged_raw(raw_amount: float, dealt: float, health_before: float, source: Node, is_weakpoint: bool)

## Setting it refills `health`. Left at 0, it starts at `Tune.data.damageable_default_health`.
@export_range(0.0, 100000.0, 1.0) var max_health: float = 0.0:
	set(value):
		max_health = value
		health = value
		_dead = false

var health: float = 0.0
## True once a Hurtbox points here: shots then pass through the parent's own collision body.
var has_hurtboxes: bool = false

var _dead: bool = false


## The Damageable that is a direct child of `node`, or null.
static func find_on(node: Node) -> Damageable:
	for child: Node in node.get_children():
		if child is Damageable:
			return child
	return null


func _ready() -> void:
	if max_health <= 0.0:
		max_health = Tune.data.damageable_default_health


## What `apply_damage` would deal right now.
func damage_for(amount: float, is_weakpoint := false) -> float:
	if _dead:
		return 0.0
	var scaled: float = amount * (Tune.data.weakpoint_multiplier if is_weakpoint else 1.0)
	return clampf(scaled, 0.0, health)


## The damage of this hit before it is clamped to the health left (a 200 Rage shot on 60 HP: 200).
## Asks `damage_for()` (so subclass multipliers count) with the health clamp lifted.
func raw_damage_for(amount: float, is_weakpoint := false) -> float:
	if instant_kill_hit:
		return damage_for(amount, is_weakpoint)
	var saved: float = health
	health = UNCLAMPED_HEALTH
	var raw: float = damage_for(amount, is_weakpoint)
	health = saved
	# a subclass that answers "all the health left" has no raw number
	return saved if raw >= UNCLAMPED_HEALTH else raw


## `amount` is before the weakpoint multiplier. Returns the damage dealt.
func apply_damage(amount: float, source: Node, is_weakpoint := false) -> float:
	var dealt: float = damage_for(amount, is_weakpoint)
	if dealt <= 0.0:
		return 0.0
	var health_before: float = health
	var raw: float = raw_damage_for(amount, is_weakpoint)
	health -= dealt
	# settled before `damaged`, so a listener that hits again can't kill twice
	var killed: bool = health <= 0.0
	if killed:
		_dead = true
	damaged_raw.emit(raw, dealt, health_before, source, is_weakpoint)
	damaged.emit(dealt, source, is_weakpoint)
	if killed:
		died.emit(source, is_weakpoint)
		Events.enemy_killed.emit(get_parent(), is_weakpoint)
	return dealt
