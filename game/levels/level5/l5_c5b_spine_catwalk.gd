class_name L5C5BSpineCatwalk
extends Node3D
## Level 5 walk C5B (#446): the Spine Catwalk. A girder bridge rises from the Foundry exit to the boss
## hall entry; a landing halfway holds the last skill terminal (skill terminal, group `skill_terminal`)
## and a health/ammo/satchel cache (group `supply_cache`). Walking into `WakeTrigger` makes the rib
## arches ahead (group `shudder_rib`) shudder and emits `wreck_woke` once: the music lane drops the
## music on it (no music contract exists yet).

signal wreck_woke

var has_woken: bool = false
var _ribs: Array[Node3D] = []
var _rest: Dictionary = {}
var _t: float = 0.0


func _ready() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"shudder_rib"):
		if n is Node3D and is_ancestor_of(n):
			_ribs.append(n as Node3D)
			_rest[n] = (n as Node3D).position
	var trigger := get_node_or_null(^"WakeTrigger") as Area3D
	if trigger != null:
		trigger.body_entered.connect(_on_body_entered)
	var fall := get_node_or_null(^"FallReset") as Area3D
	if fall != null:
		fall.body_entered.connect(_on_fell)
	set_process(false)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		wake()


## #1997: the core floor is under `player_fall_death_depth_m` from the exit landing, so a fall from there left
## the player alive down with no way back. Reaching the core at all is a death.
func _on_fell(body: Node3D) -> void:
	if body is Player:
		var health: Node = body.get_node_or_null(^"Health")
		if health != null and not health.is_dead:
			health.apply_damage(health.health, null)


func wake() -> void:
	if has_woken:
		return
	has_woken = true
	set_process(true)
	wreck_woke.emit()


func _process(delta: float) -> void:
	shudder_step(delta)


## Advances the shudder by `delta` seconds (public so tests do not depend on idle frames).
func shudder_step(delta: float) -> void:
	_t += delta
	for i: int in _ribs.size():
		var r: Node3D = _ribs[i]
		var rest: Vector3 = _rest[r]
		var k: float = _t * 38.0 + i * 1.7
		r.position = rest + Vector3(sin(k) * 0.06, sin(k * 1.3) * 0.05, 0.0)
