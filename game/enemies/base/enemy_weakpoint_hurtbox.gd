class_name EnemyWeakpointHurtbox
extends "res://combat/hurtbox.gd"
## `Hurtbox` (`CollisionObject3D`) subclass for `EnemyBase` weakpoints (contract `damage`).
## Attach directly to a `StaticBody3D` or `Area3D` weakpoint collider (e.g. `JackalClaw/MaskHitbox`),
## or let `EnemyWeakpoint` (`Area3D`) host one automatically as its internal shootable child.
##
## `MultiF` and other contract-`damage` shooters emit `Events.hit_landed` once and then call
## `hit(amount, source)`, which applies damage via `Damageable`, triggers weakpoint hit-stop,
## tracks breakable damage, and notifies the owning `EnemyWeakpoint` / `EnemyBase` without
## double-emitting `Events.hit_landed` or `Events.enemy_killed`.

signal weakpoint_hit(amount: float, source: Node)
signal weakpoint_broken(weakpoint_id: StringName)

@export var weakpoint_id: StringName = &"weakpoint"
## Cumulative weakpoint damage needed to break this part (`0.0` = unbreakable).
@export_range(0.0, 5000.0, 1.0) var break_health: float = 0.0
## Keeps `is_weakpoint = true` after breaking (e.g. Brute's destroyed drum/tank stumps per D-001).
@export var stays_weakpoint_when_broken: bool = true

var weakpoint_damage_taken: float = 0.0
var is_broken: bool = false
## Optional parent `EnemyWeakpoint` (`Area3D`) notified when a shooter hits this hurtbox directly.
var owner_weakpoint: Node

var _enemy: Node


func _init() -> void:
	is_weakpoint = true


func _ready() -> void:
	super._ready()
	_discover_enemy()


## Explicitly binds this hurtbox to an owning `EnemyBase`.
func bind_enemy(enemy: Node) -> void:
	_enemy = enemy
	if damageable == null and enemy != null:
		var found: DamageableScript = DamageableScript.find_on(enemy)
		if found != null:
			damageable = found
			damageable.has_hurtboxes = true


## Passes the hit through `Hurtbox.hit()` -> `Damageable.apply_damage()` (plus weakpoint hit-stop),
## then notifies `owner_weakpoint` (if hosted by `EnemyWeakpoint`) or updates break/enemy hooks.
func hit(amount: float, source: Node = null) -> float:
	if damageable == null:
		_resolve_damageable()
	var dealt: float = super.hit(amount, source)
	if dealt > 0.0:
		if owner_weakpoint != null and is_instance_valid(owner_weakpoint) \
				and owner_weakpoint.has_method(&"_on_hurtbox_dealt"):
			owner_weakpoint.call(&"_on_hurtbox_dealt", dealt, source)
		else:
			weakpoint_damage_taken += dealt
			weakpoint_hit.emit(dealt, source)
			if _enemy == null or not is_instance_valid(_enemy):
				_discover_enemy()
			if _enemy != null and _enemy.has_method(&"_notify_weakpoint_hit"):
				_enemy.call(&"_notify_weakpoint_hit", weakpoint_id, dealt, source)
			if break_health > 0.0 and not is_broken and weakpoint_damage_taken >= break_health:
				is_broken = true
				if not stays_weakpoint_when_broken:
					is_weakpoint = false
				weakpoint_broken.emit(weakpoint_id)
	return dealt


## Disables collision cleanly on death (supports both `Area3D` and physics body nodes).
func disable_collision() -> void:
	var self_obj: Object = self
	if self_obj is Area3D:
		var area: Area3D = self_obj as Area3D
		area.set_deferred(&"monitoring", false)
		area.set_deferred(&"monitorable", false)
		area.monitoring = false
		area.monitorable = false
	collision_layer = 0
	collision_mask = 0
	for child: Node in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true


func _resolve_damageable() -> void:
	var node: Node = get_parent()
	while damageable == null and node != null:
		damageable = DamageableScript.find_on(node)
		node = node.get_parent()
	if damageable != null:
		damageable.has_hurtboxes = true


func _discover_enemy() -> void:
	if damageable != null and is_instance_valid(damageable) and damageable.get_parent() != null:
		_enemy = damageable.get_parent()
		return
	var node: Node = get_parent()
	while node != null:
		if node.has_method(&"register_weakpoint") or DamageableScript.find_on(node) != null:
			_enemy = node
			return
		node = node.get_parent()
