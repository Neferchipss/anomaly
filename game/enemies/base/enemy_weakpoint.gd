class_name EnemyWeakpoint
extends "res://combat/hurtbox.gd"
## Reusable glowing weakpoint `Hurtbox` (`#ffb21f` hot amber) for any `EnemyBase` subclass.
## Extends `Hurtbox` (contract `damage`) so hitscan weapons (`MultiF`) and controller
## aim assist recognise it directly on either an `Area3D` or `StaticBody3D` node, while
## adding amber hit flashes, stagger pulsing, and optional breakable weakpoints (D-001).

const WEAKPOINT_AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const FLASH_HOT := Color(1.0, 0.92, 0.62, 1.0)
const INK_DARK := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012
const SELF_SCRIPT_PATH := "res://enemies/base/enemy_weakpoint.gd"

signal weakpoint_hit(amount: float, source: Node)
signal weakpoint_broken(weakpoint_id: StringName)

@export var weakpoint_id: StringName = &"weakpoint"
## Optional explicit meshes to glow amber `#ffb21f`. If empty, child `MeshInstance3D` nodes are used.
@export var visual_meshes: Array[MeshInstance3D] = []
## Cumulative weakpoint damage needed to break this part (`0.0` = unbreakable).
@export_range(0.0, 5000.0, 1.0) var break_health: float = 0.0
## Keeps `is_weakpoint = true` after breaking (e.g. Brute's destroyed drum/tank stumps per D-001).
@export var stays_weakpoint_when_broken: bool = true
@export var apply_amber_material: bool = true
@export_range(0.0, 8.0, 0.1) var base_emission: float = 0.65
@export_range(1.0, 10.0, 0.1) var flash_emission: float = 3.8
@export_range(1.0, 8.0, 0.1) var stagger_emission: float = 2.1

var weakpoint_damage_taken: float = 0.0
var is_broken: bool = false

var _enemy: Node
var _amber_material: StandardMaterial3D
var _flash_left: float = 0.0
var _flash_total: float = 0.0
var _stagger_boost: bool = false
var _highlight_locked: bool = false
var _pulse_time: float = 0.0
var _flash_light: OmniLight3D


func _init() -> void:
	is_weakpoint = true


## Creates an `Area3D` with `EnemyWeakpoint` attached (use instead of `.new()`, since `Hurtbox`
## extends abstract `CollisionObject3D`).
static func create_area() -> EnemyWeakpoint:
	var area := Area3D.new()
	area.set_script(load(SELF_SCRIPT_PATH))
	var wp: Variant = area
	wp.is_weakpoint = true
	return wp as EnemyWeakpoint


## Creates a `StaticBody3D` with `EnemyWeakpoint` attached on layer 3 (bit 4), mask 0.
static func create_static_body() -> EnemyWeakpoint:
	var body := StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.set_script(load(SELF_SCRIPT_PATH))
	var wp: Variant = body
	wp.is_weakpoint = true
	return wp as EnemyWeakpoint


func _ready() -> void:
	super._ready()
	_discover_enemy()
	_discover_visual_meshes()
	if apply_amber_material:
		_apply_amber_look()
	set_process(false)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
	_refresh_material()
	if _flash_left <= 0.0 and not _stagger_boost and not _highlight_locked:
		set_process(false)


## Explicitly binds this weakpoint to an owning `EnemyBase`.
func bind_enemy(enemy: Node) -> void:
	_enemy = enemy
	if damageable == null and enemy != null:
		var found: DamageableScript = DamageableScript.find_on(enemy)
		if found != null:
			damageable = found
			damageable.has_hurtboxes = true


## Registers a mesh to receive the persistent amber `#ffb21f` glow and hit flash.
func add_visual_mesh(mesh: MeshInstance3D) -> void:
	if mesh == null or visual_meshes.has(mesh):
		return
	visual_meshes.append(mesh)
	if apply_amber_material:
		_ensure_amber_material()
		mesh.material_override = _amber_material


## Passes the hit through `Hurtbox.hit()` -> `Damageable.apply_damage()` (plus weakpoint hit-stop),
## then updates weakpoint flash, signals, and optional breakable threshold.
func hit(amount: float, source: Node = null) -> float:
	if damageable == null:
		_resolve_damageable()
	var dealt: float = super.hit(amount, source)
	if dealt > 0.0:
		weakpoint_damage_taken += dealt
		trigger_hit_flash()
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


## Triggers the hot amber `#ffb21f` hit flash for `Tune.data.enemy_weakpoint_flash_s` seconds.
func trigger_hit_flash(duration_s: float = -1.0) -> void:
	_ensure_amber_material()
	_flash_total = duration_s if duration_s > 0.0 else Tune.data.enemy_weakpoint_flash_s
	_flash_left = maxf(_flash_left, _flash_total)
	_refresh_material()
	set_process(true)


## Amplifies and pulses the amber glow while the owning enemy is staggered.
func set_stagger_boost(active: bool) -> void:
	_stagger_boost = active
	_ensure_amber_material()
	_refresh_material()
	set_process(active or _flash_left > 0.0 or _highlight_locked)


## Locks the hot amber hit-flash highlight on (for proof scenes and inspection).
func set_highlight_locked(active: bool) -> void:
	_highlight_locked = active
	_ensure_amber_material()
	_refresh_material()
	set_process(active or _flash_left > 0.0 or _stagger_boost)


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


func _discover_visual_meshes() -> void:
	if not visual_meshes.is_empty():
		return
	for child: Node in get_children():
		if child is MeshInstance3D:
			visual_meshes.append(child as MeshInstance3D)


func _ensure_amber_material() -> void:
	if _amber_material == null:
		_amber_material = StandardMaterial3D.new()
		_amber_material.albedo_color = WEAKPOINT_AMBER
		_amber_material.roughness = 0.85
		_amber_material.emission_enabled = true
		_amber_material.emission = WEAKPOINT_AMBER
		_amber_material.emission_energy_multiplier = base_emission
	if _flash_light == null and is_inside_tree():
		_flash_light = OmniLight3D.new()
		_flash_light.name = "WeakpointAmberLight"
		_flash_light.light_color = WEAKPOINT_AMBER
		_flash_light.omni_range = 2.4
		_flash_light.light_energy = 0.0
		_flash_light.shadow_enabled = false
		_flash_light.visible = false
		add_child(_flash_light)


func _apply_amber_look() -> void:
	_ensure_amber_material()
	for mesh: MeshInstance3D in visual_meshes:
		if is_instance_valid(mesh):
			mesh.material_override = _amber_material
	_refresh_material()


func _refresh_material() -> void:
	if _amber_material == null:
		return
	var flash_ratio: float = 0.0
	if _highlight_locked:
		flash_ratio = 0.85
	elif _flash_left > 0.0 and _flash_total > 0.0:
		flash_ratio = clampf(_flash_left / _flash_total, 0.0, 1.0)

	var target_energy: float = base_emission
	if _stagger_boost:
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 12.0)
		target_energy = lerpf(base_emission * 1.4, stagger_emission, pulse)
	if flash_ratio > 0.0:
		target_energy = maxf(target_energy, lerpf(base_emission, flash_emission, flash_ratio))

	_amber_material.emission_energy_multiplier = target_energy
	_amber_material.albedo_color = WEAKPOINT_AMBER.lerp(FLASH_HOT, flash_ratio * 0.65)
	_amber_material.emission = WEAKPOINT_AMBER.lerp(FLASH_HOT, flash_ratio * 0.35)

	if _flash_light != null:
		var glow_active: bool = flash_ratio > 0.05 or _stagger_boost
		_flash_light.visible = glow_active
		if glow_active:
			_flash_light.light_energy = 2.6 * flash_ratio if flash_ratio > 0.05 else 1.4
