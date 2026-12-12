class_name EnemyWeakpoint
extends Area3D
## Reusable glowing weakpoint (`#ffb21f` hot amber) for any `EnemyBase` subclass.
## Stays a concrete `Area3D` (so `EnemyWeakpoint.new()` and existing scene nodes work directly),
## while hosting an internal `EnemyWeakpointHurtbox` (`extends Hurtbox`, contract `damage`) so
## hitscan weapons (`MultiF`) and controller aim assist pass through the movement capsule onto
## the weakpoint with single `Events.hit_landed` / `Events.enemy_killed` emission.

const DamageableScript := preload("res://combat/damageable.gd")
const WeakpointHurtboxScript := preload("res://enemies/base/enemy_weakpoint_hurtbox.gd")

const WEAKPOINT_AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const FLASH_HOT := Color(1.0, 0.92, 0.62, 1.0)
const DEFAULT_BASE_EMISSION := 0.65
const INK_DARK := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012

signal weakpoint_hit(amount: float, source: Node)
signal weakpoint_broken(weakpoint_id: StringName)

@export var damageable: DamageableScript:
	set(value):
		damageable = value
		if _hurtbox != null and is_instance_valid(_hurtbox):
			_hurtbox.damageable = value
@export var is_weakpoint: bool = true:
	set(value):
		is_weakpoint = value
		if _hurtbox != null and is_instance_valid(_hurtbox):
			_hurtbox.is_weakpoint = value
@export var weakpoint_id: StringName = &"weakpoint"
## Optional explicit meshes to glow amber `#ffb21f`. If empty, child `MeshInstance3D` nodes are used.
@export var visual_meshes: Array[MeshInstance3D] = []
## Cumulative weakpoint damage needed to break this part (`0.0` = unbreakable).
@export_range(0.0, 5000.0, 1.0) var break_health: float = 0.0
## Keeps `is_weakpoint = true` after breaking (e.g. Brute's destroyed drum/tank stumps per D-001).
@export var stays_weakpoint_when_broken: bool = true
@export var apply_amber_material: bool = true
@export_range(0.0, 8.0, 0.1) var base_emission: float = DEFAULT_BASE_EMISSION
@export_range(1.0, 10.0, 0.1) var flash_emission: float = 3.8

## The resting amber every weakpoint shares. Never mutated: a weakpoint that lights up switches to
## its own copy, so one enemy's flash does not light the others.
static var _shared_amber: StandardMaterial3D

var weakpoint_damage_taken: float = 0.0
var is_broken: bool = false

var _enemy: Node
var _hurtbox: WeakpointHurtboxScript
var _hurtbox_layer: int = 4
var _mirrored_shapes: Dictionary = {} # CollisionShape3D -> CollisionShape3D
var _amber_material: StandardMaterial3D
var _own_amber: StandardMaterial3D
var _flash_left: float = 0.0
var _flash_total: float = 0.0
var _stagger_boost: bool = false
var _highlight_locked: bool = false
var _pulse_time: float = 0.0
var _flash_light: OmniLight3D


## Convenience factory returning a new `EnemyWeakpoint` (`Area3D`).
static func create_area() -> EnemyWeakpoint:
	return EnemyWeakpoint.new()


## Convenience factory creating a `StaticBody3D` with `EnemyWeakpointHurtbox` on layer 3 (bit 4).
static func create_static_body() -> WeakpointHurtboxScript:
	var body := StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.set_script(WeakpointHurtboxScript)
	var wp: Variant = body
	wp.is_weakpoint = true
	return wp as WeakpointHurtboxScript


func _ready() -> void:
	_hurtbox_layer = collision_layer if collision_layer != 0 else 4
	_resolve_damageable()
	_discover_enemy()
	_ensure_hurtbox()
	_sync_existing_shapes()
	# Route all physics/hitscan queries exclusively through the child `Hurtbox`.
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	if not child_entered_tree.is_connected(_on_child_entered_tree):
		child_entered_tree.connect(_on_child_entered_tree)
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


## Returns the internal contract-`damage` `Hurtbox` child that shooters raycast against.
func get_hurtbox() -> WeakpointHurtboxScript:
	_ensure_hurtbox()
	return _hurtbox


## Explicitly binds this weakpoint to an owning `EnemyBase`.
func bind_enemy(enemy: Node) -> void:
	_enemy = enemy
	if damageable == null and enemy != null:
		var found: DamageableScript = DamageableScript.find_on(enemy)
		if found != null:
			damageable = found
			damageable.has_hurtboxes = true
	if _hurtbox != null and is_instance_valid(_hurtbox):
		_hurtbox.bind_enemy(enemy)


## Registers a mesh to receive the persistent amber `#ffb21f` glow and hit flash.
func add_visual_mesh(mesh: MeshInstance3D) -> void:
	if mesh == null or visual_meshes.has(mesh):
		return
	visual_meshes.append(mesh)
	if apply_amber_material:
		_ensure_amber_material()
		mesh.material_override = _amber_material


## Direct weakpoint hit entry point (used by reflected projectiles and non-gun callers).
## Emits `Events.hit_landed` once before damage lands (matching contract `damage`), then
## delegates to the internal `Hurtbox` so `Damageable`, hit-stop, and `Events.enemy_killed`
## run through one path. Gun shots hit the child `Hurtbox` directly so `hit_landed` never doubles.
func hit(
	amount: float,
	source: Node = null,
	hit_point: Vector3 = Vector3.INF,
	hit_normal: Vector3 = Vector3.UP,
) -> float:
	if damageable == null:
		_resolve_damageable()
	if damageable == null:
		return 0.0
	_ensure_hurtbox()
	var preview: float = damageable.damage_for(amount, is_weakpoint)
	if preview > 0.0:
		var target_node: Node = damageable.get_parent() if damageable.get_parent() != null else _enemy
		var point: Vector3 = hit_point if hit_point.is_finite() else global_position
		Events.hit_landed.emit(target_node, point, hit_normal, preview, is_weakpoint, false)
	return _hurtbox.hit(amount, source)


## Compatibility alias for callers using `apply_damage()` directly on an `EnemyWeakpoint`.
func apply_damage(
	amount: float,
	source: Node = null,
	hit_point: Vector3 = Vector3.INF,
	hit_normal: Vector3 = Vector3.UP,
) -> float:
	return hit(amount, source, hit_point, hit_normal)


## Internal callback invoked by `_hurtbox` after `Damageable.apply_damage()` deals damage.
func _on_hurtbox_dealt(dealt: float, source: Node) -> void:
	if dealt <= 0.0:
		return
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


## Disables collision cleanly on death on both this node and its internal `Hurtbox`.
func disable_collision() -> void:
	set_deferred(&"monitoring", false)
	set_deferred(&"monitorable", false)
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0
	for child: Node in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true
	if _hurtbox != null and is_instance_valid(_hurtbox):
		_hurtbox.disable_collision()


func _ensure_hurtbox() -> void:
	if _hurtbox != null and is_instance_valid(_hurtbox):
		_hurtbox.damageable = damageable
		_hurtbox.is_weakpoint = is_weakpoint
		_hurtbox.weakpoint_id = weakpoint_id
		_hurtbox.owner_weakpoint = self
		return
	var area := Area3D.new()
	area.name = "WeakpointHurtbox"
	area.collision_layer = _hurtbox_layer
	area.collision_mask = 0
	area.set_script(WeakpointHurtboxScript)
	var area_obj: Object = area
	var hb: WeakpointHurtboxScript = area_obj as WeakpointHurtboxScript
	hb.damageable = damageable
	hb.is_weakpoint = is_weakpoint
	hb.weakpoint_id = weakpoint_id
	hb.owner_weakpoint = self
	_hurtbox = hb
	add_child(area)
	if damageable != null:
		damageable.has_hurtboxes = true


func _sync_existing_shapes() -> void:
	for child: Node in get_children():
		if child is CollisionShape3D:
			_mirror_shape(child as CollisionShape3D)


func _on_child_entered_tree(node: Node) -> void:
	if node is CollisionShape3D:
		_mirror_shape(node as CollisionShape3D)


func _mirror_shape(src: CollisionShape3D) -> void:
	if _hurtbox == null or not is_instance_valid(_hurtbox) or _mirrored_shapes.has(src):
		return
	var copy := CollisionShape3D.new()
	copy.name = "%s_Hurtbox" % src.name
	copy.shape = src.shape
	copy.transform = src.transform
	copy.disabled = src.disabled
	_hurtbox.add_child(copy)
	_mirrored_shapes[src] = copy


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
		if _shared_amber == null:
			_shared_amber = _new_amber_material()
		_amber_material = _shared_amber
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
		target_energy = lerpf(base_emission * 1.4, Tune.data.weakpoint_stagger_emission, pulse)
	if flash_ratio > 0.0:
		target_energy = maxf(target_energy, lerpf(base_emission, flash_emission, flash_ratio))

	var at_rest: bool = flash_ratio <= 0.0 and not _stagger_boost
	if at_rest and is_equal_approx(target_energy, _shared_amber.emission_energy_multiplier):
		_use_amber(_shared_amber)
		_hide_flash_light()
		return
	if _own_amber == null:
		_own_amber = _new_amber_material()
	_use_amber(_own_amber)
	_amber_material.emission_energy_multiplier = target_energy
	_amber_material.albedo_color = WEAKPOINT_AMBER.lerp(FLASH_HOT, flash_ratio * 0.65)
	_amber_material.emission = WEAKPOINT_AMBER.lerp(FLASH_HOT, flash_ratio * 0.35)

	if _flash_light != null:
		var glow_active: bool = flash_ratio > 0.05 or _stagger_boost
		_flash_light.visible = glow_active
		if glow_active:
			_flash_light.light_energy = 2.6 * flash_ratio if flash_ratio > 0.05 else 1.4


func _new_amber_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = WEAKPOINT_AMBER
	material.roughness = 0.85
	material.emission_enabled = true
	material.emission = WEAKPOINT_AMBER
	# The class default of `base_emission`; a weakpoint with another value uses its own copy.
	material.emission_energy_multiplier = DEFAULT_BASE_EMISSION
	return material


## Makes `material` this weakpoint's amber, on every mesh that was showing the previous one.
func _use_amber(material: StandardMaterial3D) -> void:
	if material == _amber_material:
		return
	for mesh: MeshInstance3D in visual_meshes:
		if is_instance_valid(mesh) and mesh.material_override == _amber_material:
			mesh.material_override = material
	_amber_material = material


func _hide_flash_light() -> void:
	if _flash_light != null:
		_flash_light.visible = false
