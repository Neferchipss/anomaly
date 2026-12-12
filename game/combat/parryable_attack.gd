class_name ParryableAttack
extends Node
## One parryable attack (contract `parryable`): a melee swing or a projectile. Put it under the thing
## that attacks. `arm()` when the cyan tell starts, `strike(target)` at the moment the hit reaches the
## target (instead of calling its `apply_damage`), `disarm()` if the attack is cancelled.

## The player parried it: do no damage, and react (stagger is already applied to a melee attacker).
signal parried(by: Node)
## It was not parried and the damage has been applied.
signal landed(target: Node)

enum Kind { MELEE, PROJECTILE }

## Every live attack is in this group.
const GROUP := &"parryable_attack"
## Meta flags on an enemy that `SatchelDrops` reads: staggered by a parry / hit by a reflected shot.
const PARRY_STAGGER_META := &"parry_staggered"
const REFLECTED_HIT_META := &"reflected_hit"
## Child of a player that decides what happens to a strike.
const DEFENDER_PATH := ^"Abilities/Parry"

@export var kind: Kind = Kind.MELEE
@export_range(0.0, 1000.0, 1.0) var damage: float = 0.0
## Stagger a parried melee attacker takes; 0 uses `Tune.data.parry_stagger_s` (the Brute sets 1.0).
@export_range(0.0, 10.0, 0.05) var stagger_s: float = 0.0

## Who gets staggered, or shot back at. Empty = the parent.
var attacker: Node3D


func _ready() -> void:
	if attacker == null:
		attacker = get_parent() as Node3D


func arm() -> void:
	add_to_group(GROUP)


func disarm() -> void:
	if is_in_group(GROUP):
		remove_from_group(GROUP)


func is_live() -> bool:
	return is_in_group(GROUP)


## True while any live attack belongs to `node`.
static func is_attacking(node: Node) -> bool:
	if node == null or not node.is_inside_tree():
		return false
	for entry: Node in node.get_tree().get_nodes_in_group(GROUP):
		if entry.get(&"attacker") == node:
			return true
	return false


## The hit reaches `target`, coming from `from` (default: where the attacker stands).
## The answer arrives as `parried` or `landed`, possibly a few frames later.
func strike(target: Node, from := Vector3.INF) -> void:
	var origin: Vector3 = from
	if not origin.is_finite() and is_instance_valid(attacker):
		origin = attacker.global_position
	var defender: Node = target.get_node_or_null(DEFENDER_PATH)
	if defender != null:
		defender.call(&"receive_attack", self, target, origin)
	else:
		land(target, damage, attacker)


## Applies the hit. Only the defender (or `strike` on something that can't parry) calls this.
func land(target: Node, amount: float, source: Node) -> void:
	disarm()
	if is_instance_valid(target) and target.has_method(&"apply_damage"):
		target.call(&"apply_damage", amount, source if is_instance_valid(source) else null)
	landed.emit(target)
