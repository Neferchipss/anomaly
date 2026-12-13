class_name Breakable
extends StaticBody3D
## A prop that breaks when shot or blasted (D-006 proposal C, "Smash everything"). Drop it in any
## scene: set `kind` (the art kit models already wear the bone rivet mark). Shots reach it through
## `apply_damage(amount, source)` (the plain-target path of the Multi-F Gun); blasts through
## `Events.explosion`. Every number is in `Tune.data.fun_*`.
##
## Breaking: swaps to the `_broken` art if the kit has one, else hides the prop; throws debris
## (planks, bone chips, ink flecks, never body parts); drops by kind; a marked prop reports to
## `Ledger.report_salvage` once. Cover crates (`kind = "cover_crate"`) take 2 hits, drop ammo only
## and at most `fun_arena_cover_drop_cap` per arena, and count nothing toward Salvage.

signal broken(prop: Breakable)
## A cover crate came back whole (arena restart): whoever hid level geometry on `broken` shows it again.
signal restored
## A shot landed and the prop held (#887).
signal hit_held(prop: Breakable)

const PROP_ART := preload("res://art/props/breakables/breakable_prop.gd")
const AmmoDropsScript := preload("res://pickups/ammo_drops.gd")
const DamageTargetsScript := preload("res://combat/damage_targets.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const RIFLE_PICKUP := preload("res://pickups/ammo_rifle_pickup.tscn")
const VOLLEY_PICKUP := preload("res://pickups/ammo_volley_pickup.tscn")
const HEALTH_PICKUP := preload("res://pickups/health_small.tscn")

const KIND_COVER := "cover_crate"
## Hit volume (m) per kind: the intact hull of the art kit (kb/references/breakables.md).
const SIZES := {
	"crate": Vector3(0.9, 0.9, 0.9),
	"cover_crate": Vector3(1.1, 1.1, 1.1),
	"drum": Vector3(0.6, 0.88, 0.6),
	"lamp": Vector3(0.7, 0.7, 0.7),
	"jar": Vector3(0.78, 0.38, 0.4),
	"junk": Vector3(1.3, 0.8, 1.0),
}
## Pieces thrown by kind: [colour, size m]. Bone white and ink black are not reserved colours.
const DEBRIS := {
	"wood": [Color("9a8062"), 0.14],
	"raw": [Color("c4ab82"), 0.1],
	"bone": [Color("efe8d6"), 0.07],
	"ink": [Color("141012"), 0.05],
}
## Height of a burst's damage number above an enemy's feet (as `rage_burst.gd`).
const CHEST_M := 1.0
const FIRE_COLOR := Color("e07a2a")
const INK_COLOR := Color("141012")
## A burst's line of sight tries the target's centre, then this far above its feet (as `rage_burst.gd`).
const LOS_FEET_LIFT_M := 0.25
## Most props and characters one burst ray steps past before giving up.
const LOS_MAX_STEPS := 16

@export_enum("crate", "drum", "lamp", "jar", "junk", "cover_crate") var kind: String = "crate"
## Bone rivet mark: counts toward Salvage. Cover crates are never marked.
@export var marked: bool = true
## Unique within its level; the node name when empty.
@export var prop_id: StringName = &""
## Empty = a `level_id` on the scene root, else a `level_N` ancestor.
@export var level_id: StringName = &""
## The arena a cover crate belongs to (its drop cap is per arena).
@export var arena_id: StringName = &""
## 0 = from tuning (marked 1, cover crate 2).
@export var hits_to_break: int = 0
## Build the art kit model as the visual when the scene has no child named `Visual`.
@export var use_kit_art: bool = true

## Injected by tests; the `Ledger` autoload when null.
var ledger: Node = null
var is_broken: bool = false

static var _arena_drops: Dictionary = {}

var _hits_left: int = 1
var _start_layer: int = 1
var _last_hit_frame: int = -1
var _visual: Node3D
var _broken_visual: Node3D


## Drop budgets are per arena and per run of that arena.
static func reset_arena_budget(arena: StringName = &"") -> void:
	if arena == &"":
		_arena_drops.clear()
	else:
		_arena_drops.erase(arena)


## What a break leaves, by kind: `&"supply"` (crate, jar, cover crate), `&"fire"` (drum),
## `&"ink"` (lamp) or `&"none"` (junk: Salvage tally only).
static func drop_type(prop_kind: String) -> StringName:
	match prop_kind:
		"crate", "jar", KIND_COVER:
			return &"supply"
		"drum":
			return &"fire"
		"lamp":
			return &"ink"
	return &"none"


## The supply drop: `&"health"` (under the HP threshold and under `max_hp`, never in an arena), `&"ammo_rifle"`,
## `&"ammo_volley"` (the emptier gun, the pistol weakpoint rule) or `&""` when nothing is needed.
static func choose_supply(player_hp: float, gun: Node, cover_only_ammo: bool,
		max_hp: float = 100.0) -> StringName:
	if not cover_only_ammo and player_hp < Tune.data.fun_drop_health_below_hp and player_hp < max_hp:
		return &"health"
	if gun == null:
		return &""
	var rule: Node = AmmoDropsScript.new()
	var mode: StringName = rule.call(&"_emptier_mode", gun)
	rule.free()
	if mode == &"volley":
		return &"ammo_volley"
	if mode == &"rifle":
		return &"ammo_rifle"
	return &""


func _ready() -> void:
	_hits_left = hits_to_break if hits_to_break > 0 else (
			Tune.data.fun_cover_hits if kind == KIND_COVER else Tune.data.fun_marked_hits)
	_start_layer = collision_layer
	if kind == KIND_COVER:
		marked = false
		add_to_group(&"cover_crate")
	if marked:
		add_to_group(&"marked_prop")
	if get_child_count() == 0 or find_child("CollisionShape3D", false, false) == null:
		_add_collision()
	_visual = get_node_or_null(^"Visual") as Node3D
	if _visual == null and use_kit_art:
		_build_art()
	_broken_visual = get_node_or_null(^"BrokenVisual") as Node3D
	if _broken_visual != null:
		_broken_visual.visible = false
	Events.explosion.connect(_on_explosion)
	Events.arena_started.connect(_on_arena_started)


## The Multi-F Gun's plain-target path. One hit per physics frame, so a volley's pellets count once.
func apply_damage(amount: float, source: Node, _is_weakpoint := false) -> float:
	if is_broken or amount <= 0.0:
		return 0.0
	var frame: int = Engine.get_physics_frames()
	if frame == _last_hit_frame:
		return 0.0
	_last_hit_frame = frame
	_hits_left -= 1
	if _hits_left <= 0:
		_break(source)
	else:
		hit_held.emit(self)
	return amount


func hits_left() -> int:
	return _hits_left


func _on_explosion(origin: Vector3, radius: float, _force: float, source: Node) -> void:
	if is_broken or not is_inside_tree():
		return
	if global_position.distance_to(origin) <= radius + Tune.data.fun_blast_reach_m:
		if BlastSight.has_clear_line(origin, self, global_position):
			_break(source)


func _on_arena_started(id: StringName) -> void:
	if id == arena_id:
		reset_arena_budget(id)


## An arena restart: every cover crate of `arena` comes back whole, its drop budget resets and the
## crate drops still on the floor go. Marked props (a Salvage tally) and other arenas stay as they are.
static func restore_arena(tree: SceneTree, arena: StringName) -> void:
	reset_arena_budget(arena)
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(&"cover_drop"):
		if StringName(node.get_meta(&"arena_id", &"")) == arena:
			node.queue_free()
	for node: Node in tree.get_nodes_in_group(&"cover_crate"):
		var crate := node as Breakable
		if crate != null and crate.arena_id == arena:
			crate.restore()


## Whole again: visible, collidable, full hits.
func restore() -> void:
	if kind != KIND_COVER:
		return
	is_broken = false
	_hits_left = hits_to_break if hits_to_break > 0 else Tune.data.fun_cover_hits
	_last_hit_frame = -1
	set_deferred(&"collision_layer", _start_layer)  # after any break's own deferred zeroing
	if _visual != null:
		_visual.visible = true
	if _broken_visual != null:
		_broken_visual.visible = false
	restored.emit()


func _break(source: Node) -> void:
	if is_broken:
		return
	is_broken = true
	_hits_left = 0
	set_deferred(&"collision_layer", 0)
	if _visual != null:
		_visual.visible = false
	if _broken_visual != null:
		_broken_visual.visible = true
	_throw_debris()
	match drop_type(kind):
		&"supply":
			_drop_supply(source)
		&"fire":
			_burst(FIRE_COLOR)
		&"ink":
			_burst(INK_COLOR)
	_report_salvage()
	broken.emit(self)


func _report_salvage() -> void:
	if not marked:
		return
	var level: StringName = _level_id()
	if level == &"":
		return
	var book: Node = ledger if ledger != null else get_node_or_null(^"/root/Ledger")
	if book == null:
		return
	book.call(&"report_salvage", level, prop_id if prop_id != &"" else StringName(name))


func _level_id() -> StringName:
	if level_id != &"":
		return level_id
	var node: Node = self
	while node != null:
		var declared: Variant = node.get(&"level_id")
		if declared != null and StringName(declared) != &"":
			return StringName(declared)
		if node.name.begins_with("level_") or node.name.begins_with("Level"):
			var text: String = node.name.to_snake_case()
			if text.begins_with("level_") and text.substr(6).is_valid_int():
				return StringName(text)
		node = node.get_parent()
	return &""


# --- drops -----------------------------------------------------------------

func _drop_supply(source: Node) -> void:
	var ideas: Node = get_node_or_null(^"/root/BadIdeas")
	if ideas != null and ideas.has_method(&"applies") and ideas.call(&"applies", &"dead_weight"):
		return  # Dead Weight: still breaks and still counts Salvage, drops nothing
	var player: Node = _find_player(source)
	var gun: Node = player.get_node_or_null(^"Camera/MultiF") if player != null else null
	var hp: float = 1.0e9
	var max_hp: float = 100.0
	if player != null:
		var health: Node = player.get_node_or_null(^"Health")
		if health != null and health.get(&"health") != null:
			hp = float(health.get(&"health"))
			max_hp = float(health.call(&"max_health"))
	var cover: bool = kind == KIND_COVER
	var choice: StringName = choose_supply(hp, gun, cover, max_hp)
	if choice == &"":
		return
	if cover:
		var used: int = _arena_drops.get(arena_id, 0)
		if used >= Tune.data.fun_arena_cover_drop_cap:
			return
		_arena_drops[arena_id] = used + 1
	_spawn_pickup.call_deferred(choice)


func _spawn_pickup(choice: StringName) -> void:
	if not is_inside_tree():
		return
	var pickup: Node3D
	match choice:
		&"ammo_volley":
			pickup = VOLLEY_PICKUP.instantiate()
			pickup.set(&"amount_field", &"ammo_drop_volley_shells")
		&"ammo_rifle":
			pickup = RIFLE_PICKUP.instantiate()
			pickup.set(&"amount_field", &"ammo_drop_rifle_rounds")
		_:
			pickup = HEALTH_PICKUP.instantiate()
	# The parent may be an arena placed far from the origin, so convert into its space (#1595).
	var drop_at: Vector3 = global_position + Vector3.UP * 0.05
	var parent_3d := get_parent() as Node3D
	pickup.position = parent_3d.to_local(drop_at) if parent_3d != null else drop_at
	# a drop is collected from `fun_drop_collect_m` away
	var shape_node := pickup.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape_node != null:
		var sphere := SphereShape3D.new()
		sphere.radius = Tune.data.fun_drop_collect_m
		shape_node.shape = sphere
		shape_node.position.y = 0.0
	if kind == KIND_COVER:
		pickup.add_to_group(&"cover_drop")
		pickup.set_meta(&"arena_id", arena_id)
	get_parent().add_child(pickup)


func _find_player(source: Node) -> Node:
	if source != null and source.get_node_or_null(^"Camera/MultiF") != null:
		return source
	var tree := get_tree()
	var gun: Node = tree.root.find_child("MultiF", true, false) if tree != null else null
	return gun.get_parent().get_parent() if gun != null else null


## Fire or ink burst: hurts enemies only (group `enemy`) that it can see, never the player or props.
func _burst(color: Color) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = Tune.data.fun_burst_radius_m
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	var centre: Vector3 = global_position + Vector3.UP * 0.4
	query.transform = Transform3D(Basis.IDENTITY, centre)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var seen: Dictionary = {}
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 64):
		var target: Node = DamageTargetsScript.of(hit["collider"])
		if target == null or seen.has(target) or not target.is_in_group(&"enemy"):
			continue
		seen[target] = true
		if not _has_line_of_sight(centre, target as Node3D):
			continue
		# taken before the damage, which may kill the enemy
		var point: Vector3 = (target as Node3D).global_position + Vector3.UP * CHEST_M
		var dealt: float = 0.0
		if target.has_method(&"apply_damage"):
			# some targets (the arena stand-in) return nothing: no amount, no number
			var result: Variant = target.call(&"apply_damage", Tune.data.fun_burst_damage, self)
			if result is float:
				dealt = result
		else:
			var health: DamageableScript = DamageableScript.find_on(target)
			if health != null:
				dealt = health.apply_damage(Tune.data.fun_burst_damage, self)
		if dealt > 0.0:
			var normal: Vector3 = point.direction_to(centre)
			Events.hit_landed.emit(target, point, normal, dealt, false, false)
	_puff(color)


## Clear sight from the burst centre to the target's hit centre, or failing that just above its feet.
func _has_line_of_sight(from: Vector3, target: Node3D) -> bool:
	var centre: Vector3 = target.call(&"get_hit_center") if target.has_method(&"get_hit_center") \
			else target.global_position + Vector3.UP
	return _ray_clear(from, centre, target) \
			or _ray_clear(from, target.global_position + Vector3.UP * LOS_FEET_LIFT_M, target)


## Only level geometry blocks. Props, characters and weakpoint plates are stepped past.
func _ray_clear(from: Vector3, to: Vector3, target: Node3D) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var exclude: Array[RID] = [get_rid()]
	for _i: int in LOS_MAX_STEPS:
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return true
		var node := hit["collider"] as Node
		var level: bool = node is StaticBody3D or node is CSGShape3D or node is GridMap
		var owner_of_hit: Node = DamageTargetsScript.of(node)
		if level and node != target and not target.is_ancestor_of(node) \
				and not node is Breakable and not node is EnemyWeakpointHurtbox \
				and not (owner_of_hit != null and owner_of_hit.is_in_group(&"enemy")):
			return false
		exclude.append(hit["rid"] as RID)
	return true


# --- looks -----------------------------------------------------------------

func _add_collision() -> void:
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	var size: Vector3 = SIZES.get(kind, Vector3.ONE)
	box.size = size
	shape.shape = box
	# art origin is the bottom centre; the lamp hangs from its origin
	shape.position.y = -size.y * 0.5 - 0.1 if kind == "lamp" else size.y * 0.5
	add_child(shape)


func _build_art() -> void:
	var art_kind: String = "crate" if kind == KIND_COVER else kind
	_visual = _kit_model(art_kind, false)
	_visual.name = "Visual"
	add_child(_visual)
	_broken_visual = _kit_model(art_kind, true)
	_broken_visual.name = "BrokenVisual"
	add_child(_broken_visual)
	if kind == KIND_COVER:
		# the 0.9 m kit crate stands in for the 1.1 m cover crate
		var scale_by: float = (SIZES[KIND_COVER] as Vector3).y / (SIZES["crate"] as Vector3).y
		_visual.scale = Vector3.ONE * scale_by
		_broken_visual.scale = Vector3.ONE * scale_by


func _kit_model(art_kind: String, is_broken_model: bool) -> Node3D:
	var model: Node3D = PROP_ART.new()
	model.kind = art_kind
	model.broken = is_broken_model
	return model


func _throw_debris() -> void:
	var count: int = Tune.data.fun_debris_count
	if count <= 0 or not is_inside_tree():
		return
	var parts := CPUParticles3D.new()
	parts.emitting = false
	parts.one_shot = true
	parts.explosiveness = 1.0
	parts.amount = count
	parts.lifetime = Tune.data.fun_debris_life_s
	parts.direction = Vector3.UP
	parts.spread = 70.0
	parts.initial_velocity_min = 2.0
	parts.initial_velocity_max = 5.0
	parts.gravity = Vector3(0, -12.0, 0)
	parts.angular_velocity_min = -360.0
	parts.angular_velocity_max = 360.0
	var kinds: Array = ["wood", "raw", "bone", "ink"]
	var piece: Array = DEBRIS[kinds[absi(hash(name)) % kinds.size()]]
	var mesh := BoxMesh.new()
	mesh.size = Vector3(piece[1] * 2.2, piece[1] * 0.5, piece[1])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = piece[0]
	mesh.material = mat
	parts.mesh = mesh
	parts.color_ramp = null
	_finish_particles(parts, Vector3.UP * 0.4)


func _puff(color: Color) -> void:
	if not is_inside_tree():
		return
	var parts := CPUParticles3D.new()
	parts.one_shot = true
	parts.explosiveness = 1.0
	parts.amount = maxi(8, Tune.data.fun_debris_count)
	parts.lifetime = Tune.data.fun_debris_life_s * 0.6
	parts.direction = Vector3.UP
	parts.spread = 180.0
	parts.initial_velocity_min = 1.5
	parts.initial_velocity_max = 4.0
	parts.gravity = Vector3(0, 1.5, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	parts.mesh = mesh
	_finish_particles(parts, Vector3.UP * 0.4)


func _finish_particles(parts: CPUParticles3D, lift: Vector3) -> void:
	# a sibling in world space, so it outlives this prop's hidden shell and needs no cleanup here
	var holder: Node = get_parent()
	if holder == null:
		return
	holder.add_child(parts)
	parts.global_position = global_position + lift
	parts.emitting = true
	var timer := get_tree().create_timer(parts.lifetime + 0.2)
	timer.timeout.connect(parts.queue_free)
