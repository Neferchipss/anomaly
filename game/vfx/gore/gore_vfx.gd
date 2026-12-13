class_name GoreVfx
extends Node3D
## Comic-book gore manager: pooled ink-splat hit bursts (amber-tinted on weakpoints),
## pooled projected `Decal` blood stains on nearby surfaces on kill, and pooled chunky
## `#141012` ink-outlined 3D gibs on big kills: weakpoint, damage >= `gore_gib_damage_threshold`,
## Rage shot, volley within its full-damage range, or satchel blast.
##
## Driven strictly by `Events` (`weapon_fired`, `hit_landed`, `enemy_killed`, `explosion`); never touches
## enemies or weapons. Respects `Tune.data.gore_enabled` for every effect.

const SHADER_INK_SPLAT := preload("res://shaders/vfx/spatial_vfx_ink_splat.gdshader")
const SHADER_GIB := preload("res://shaders/vfx/spatial_vfx_comic_gib.gdshader")
const SHADER_GIB_OUTLINE := preload("res://shaders/vfx/spatial_vfx_comic_gib_outline.gdshader")
const BreakableScript := preload("res://systems/breakable/breakable.gd")
const SecretPadlockScript := preload("res://systems/secret/secret_padlock.gd")

const SHAPE_SPLAT_BURST := 0.0
const SHAPE_INK_DROPLET := 1.0
const GIB_VARIANT_COUNT := 4
const DECAL_TEX_SIZE := 192
const HIT_CACHE_MAX := 64
const HIT_CACHE_TTL_S := 1.25

const WORLD_CULL_AABB := AABB(Vector3(-250.0, -100.0, -250.0), Vector3(500.0, 200.0, 500.0))
const INACTIVE_TRANSFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))
const INACTIVE_CUSTOM := Color(0.0, 0.0, 0.0, 0.0)

## Art-bible colours (`kb/art-bible.md` & `kb/references/comic-gore.md`).
const COLOR_BLOOD_BODY := Color(0.76, 0.10, 0.18, 0.18)
const COLOR_BLOOD_WEAKPOINT := Color(1.0, 0.698, 0.122, 0.85) # #ffb21f reserved amber
const COLOR_BLOOD_RAGE := Color(1.0, 0.176, 0.227, 0.90) # #ff2d3a reserved Rage red
const COLOR_GIB_PALETTE: Array[Color] = [
	Color(0.72, 0.12, 0.21, 1.0), # comic crimson meat
	Color(0.85, 0.73, 0.54, 1.0), # torn bone / ochre
	Color(0.50, 0.13, 0.24, 1.0), # dark magenta-crimson flesh
	Color(0.32, 0.25, 0.27, 1.0), # scrap armour shard
]

## Shared procedural comic ink-splat decal textures (generated once per process).
static var _decal_textures_crimson: Array[ImageTexture] = []
static var _decal_textures_weakpoint: Array[ImageTexture] = []

@export_group("Quality")
## Halves droplet counts per hit for lower-end GPUs.
@export var low_quality: bool = false

# --- Splat burst MultiMesh pool ---
var _splat_mm: MultiMesh
var _splat_cap: int = 0
var _splat_cursor: int = 0
var _splat_active_count: int = 0
var _splat_pos: PackedVector3Array = PackedVector3Array()
var _splat_age: PackedFloat32Array = PackedFloat32Array()
var _splat_life: PackedFloat32Array = PackedFloat32Array()
var _splat_size: PackedFloat32Array = PackedFloat32Array()
var _splat_seed: PackedFloat32Array = PackedFloat32Array()

# --- Ballistic ink droplet MultiMesh pool ---
var _droplet_mm: MultiMesh
var _droplet_cap: int = 0
var _droplet_cursor: int = 0
var _droplet_active_count: int = 0
var _droplet_pos: PackedVector3Array = PackedVector3Array()
var _droplet_vel: PackedVector3Array = PackedVector3Array()
var _droplet_age: PackedFloat32Array = PackedFloat32Array()
var _droplet_life: PackedFloat32Array = PackedFloat32Array()
var _droplet_size: PackedFloat32Array = PackedFloat32Array()
var _droplet_seed: PackedFloat32Array = PackedFloat32Array()

# --- Pooled Decal nodes for kill blood stains ---
var _decal_root: Node3D
var _decals: Array[Decal] = []
## The web build (Compatibility renderer) does not draw Decal nodes, so each pooled Decal carries a flat alpha
## quad that stands in for it there. Desktop never builds the quads.
var use_quad_fallback: bool = OS.has_feature("web")
var _decal_quads: Array[MeshInstance3D] = []
var _decal_active: PackedByteArray = PackedByteArray()
var _decal_age: PackedFloat32Array = PackedFloat32Array()
var _decal_life: PackedFloat32Array = PackedFloat32Array()
var _decal_fade: PackedFloat32Array = PackedFloat32Array()
var _decal_spawn_seq: PackedInt64Array = PackedInt64Array()
var _decal_active_count: int = 0
var _decal_seq_counter: int = 0

# --- Pooled 3D comic ink-outlined gibs (4 faceted chunk variants) ---
var _gib_mms: Array[MultiMesh] = []
var _gib_cap: int = 0
var _gib_active: PackedByteArray = PackedByteArray()
var _gib_variant: PackedInt32Array = PackedInt32Array()
var _gib_pos: PackedVector3Array = PackedVector3Array()
var _gib_vel: PackedVector3Array = PackedVector3Array()
var _gib_rot: Array[Basis] = []
var _gib_ang_axis: PackedVector3Array = PackedVector3Array()
var _gib_ang_speed: PackedFloat32Array = PackedFloat32Array()
var _gib_scale: PackedFloat32Array = PackedFloat32Array()
var _gib_age: PackedFloat32Array = PackedFloat32Array()
var _gib_life: PackedFloat32Array = PackedFloat32Array()
var _gib_fade: PackedFloat32Array = PackedFloat32Array()
var _gib_resting: PackedByteArray = PackedByteArray()
var _gib_spawn_seq: PackedInt64Array = PackedInt64Array()
var _gib_active_count: int = 0
var _gib_seq_counter: int = 0

# --- Recent hit & explosion caches (keyed by instance_id; never holds Node refs) ---
var _recent_hits: Dictionary = {} # int -> Dictionary
var _last_explosion_frame: int = -1
var _last_explosion_origin: Vector3 = Vector3.ZERO
var _last_explosion_radius: float = 0.0
## The shot being resolved (`hit_landed` follows `weapon_fired` in the same physics frame).
var _shot_mode: StringName = &""
var _shot_origin: Vector3 = Vector3.ZERO
var _shot_frame: int = -1
## Kills that didn't gib yet, for a blast announced later in the same frame (the satchel damages first).
var _ungibbed_kills: Array[Dictionary] = []
var _clock_s: float = 0.0

# --- Inspection fields for headless tests ---
var _last_splat_color: Color = Color.TRANSPARENT
var _last_gib_burst_count: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 0x604E175
	_ensure_decal_textures()
	_build_pools()
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.hit_landed.connect(_on_hit_landed)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.explosion.connect(_on_explosion)
	set_process(false)
	set_physics_process(false)
	_connect_level_reset()


func _exit_tree() -> void:
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)
	if Events.explosion.is_connected(_on_explosion):
		Events.explosion.disconnect(_on_explosion)
	_disconnect_level_reset()


## A new or restarted level starts clean: no stains, holes or gibs from the last run (#1553).
func _connect_level_reset() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and not tree.scene_changed.is_connected(_on_level_reset):
		tree.scene_changed.connect(_on_level_reset)
	if not Events.restart_requested.is_connected(_on_level_reset):
		Events.restart_requested.connect(_on_level_reset)


func _disconnect_level_reset() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.scene_changed.is_connected(_on_level_reset):
		tree.scene_changed.disconnect(_on_level_reset)
	if Events.restart_requested.is_connected(_on_level_reset):
		Events.restart_requested.disconnect(_on_level_reset)


func _on_level_reset() -> void:
	clear_all()


func _process(delta: float) -> void:
	_clock_s += delta
	if not _is_gore_enabled():
		clear_all()
		return

	var any_visual: bool = false
	if _splat_active_count > 0:
		_step_splats(delta)
		any_visual = any_visual or _splat_active_count > 0
	if _droplet_active_count > 0:
		_step_droplets(delta)
		any_visual = any_visual or _droplet_active_count > 0
	if _decal_active_count > 0:
		_step_decals(delta)
		any_visual = any_visual or _decal_active_count > 0
	if _gib_active_count > 0:
		_step_gib_lifetimes(delta)
		any_visual = any_visual or _gib_active_count > 0

	if not any_visual:
		set_process(false)
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not _is_gore_enabled():
		clear_all()
		return
	if _gib_active_count > 0:
		_step_gib_physics(delta)
	else:
		set_physics_process(false)


## Clears all active gore effects without freeing any pre-allocated pool resources.
func clear_all() -> void:
	_splat_life.fill(0.0)
	_splat_active_count = 0
	if _splat_mm != null:
		for i: int in range(_splat_cap):
			_splat_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_splat_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)

	_droplet_life.fill(0.0)
	_droplet_active_count = 0
	if _droplet_mm != null:
		for i: int in range(_droplet_cap):
			_droplet_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_droplet_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)

	for i: int in range(_decals.size()):
		_decal_active[i] = 0
		_decal_age[i] = 0.0
		_decals[i].visible = false
		_decals[i].modulate = Color(1.0, 1.0, 1.0, 1.0)
		_sync_decal_quad(i)
	_decal_active_count = 0

	for i: int in range(_gib_cap):
		if _gib_active[i] != 0:
			var v: int = _gib_variant[i]
			_gib_mms[v].set_instance_transform(i, INACTIVE_TRANSFORM)
			_gib_mms[v].set_instance_custom_data(i, INACTIVE_CUSTOM)
		_gib_active[i] = 0
		_gib_resting[i] = 0
	_gib_active_count = 0

	_recent_hits.clear()
	_ungibbed_kills.clear()
	_last_splat_color = Color.TRANSPARENT
	_last_gib_burst_count = 0
	set_process(false)
	set_physics_process(false)


func get_active_splat_count() -> int:
	return _splat_active_count


func get_active_droplet_count() -> int:
	return _droplet_active_count


func get_active_decal_count() -> int:
	return _decal_active_count


func get_active_gib_count() -> int:
	return _gib_active_count


func get_decal_node_count() -> int:
	return _decals.size()


func get_last_splat_color() -> Color:
	return _last_splat_color


func get_last_gib_burst_count() -> int:
	return _last_gib_burst_count


func get_decal_max_alpha() -> float:
	var max_a: float = 0.0
	for i: int in range(_decals.size()):
		if _decal_active[i] != 0:
			max_a = maxf(max_a, _decals[i].modulate.a)
	return max_a


func get_any_active_gib_position() -> Vector3:
	for i: int in range(_gib_cap):
		if _gib_active[i] != 0:
			return _gib_pos[i]
	return Vector3.ZERO


# ---------------------------------------------------------------------------
# Initialization (pre-allocate all pools once)
# ---------------------------------------------------------------------------

func _build_pools() -> void:
	_splat_cap = maxi(4, Tune.data.gore_splat_pool_max if Tune.data != null else 48)
	_droplet_cap = maxi(16, Tune.data.gore_droplet_pool_max if Tune.data != null else 160)
	var decal_cap: int = maxi(1, Tune.data.gore_decal_max if Tune.data != null else 48)
	_gib_cap = maxi(4, Tune.data.gore_gib_pool_max if Tune.data != null else 48)

	var splat_mat := ShaderMaterial.new()
	splat_mat.shader = SHADER_INK_SPLAT

	var unit_quad := QuadMesh.new()
	unit_quad.size = Vector2(1.0, 1.0)
	unit_quad.material = splat_mat

	_splat_mm = _create_multimesh_pool("InkSplats", unit_quad, _splat_cap, true)
	_splat_pos.resize(_splat_cap)
	_splat_age.resize(_splat_cap)
	_splat_life.resize(_splat_cap)
	_splat_size.resize(_splat_cap)
	_splat_seed.resize(_splat_cap)
	_splat_life.fill(0.0)

	var crossed_y_mesh: ArrayMesh = _create_crossed_y_mesh()
	crossed_y_mesh.surface_set_material(0, splat_mat)
	_droplet_mm = _create_multimesh_pool("InkDroplets", crossed_y_mesh, _droplet_cap, true)
	_droplet_pos.resize(_droplet_cap)
	_droplet_vel.resize(_droplet_cap)
	_droplet_age.resize(_droplet_cap)
	_droplet_life.resize(_droplet_cap)
	_droplet_size.resize(_droplet_cap)
	_droplet_seed.resize(_droplet_cap)
	_droplet_life.fill(0.0)

	_decal_root = Node3D.new()
	_decal_root.name = "Decals"
	add_child(_decal_root)
	_ensure_decal_pool_capacity(decal_cap)

	var gib_outline_mat := ShaderMaterial.new()
	gib_outline_mat.shader = SHADER_GIB_OUTLINE

	var gib_mat := ShaderMaterial.new()
	gib_mat.shader = SHADER_GIB
	gib_mat.next_pass = gib_outline_mat

	_gib_mms.clear()
	for v: int in range(GIB_VARIANT_COUNT):
		var chunk_mesh: ArrayMesh = _create_gib_chunk_mesh(v)
		chunk_mesh.surface_set_material(0, gib_mat)
		var mm: MultiMesh = _create_multimesh_pool("GibChunks%d" % v, chunk_mesh, _gib_cap, true)
		_gib_mms.append(mm)

	_gib_active.resize(_gib_cap)
	_gib_variant.resize(_gib_cap)
	_gib_pos.resize(_gib_cap)
	_gib_vel.resize(_gib_cap)
	_gib_rot.resize(_gib_cap)
	_gib_ang_axis.resize(_gib_cap)
	_gib_ang_speed.resize(_gib_cap)
	_gib_scale.resize(_gib_cap)
	_gib_age.resize(_gib_cap)
	_gib_life.resize(_gib_cap)
	_gib_fade.resize(_gib_cap)
	_gib_resting.resize(_gib_cap)
	_gib_spawn_seq.resize(_gib_cap)
	_gib_active.fill(0)
	_gib_variant.fill(0)
	_gib_resting.fill(0)
	_gib_spawn_seq.fill(0)
	for i: int in range(_gib_cap):
		_gib_rot[i] = Basis.IDENTITY


func _create_multimesh_pool(pool_name: String, mesh: Mesh, capacity: int, use_colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = capacity
	for i: int in range(capacity):
		mm.set_instance_transform(i, INACTIVE_TRANSFORM)
		mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		if use_colors:
			mm.set_instance_color(i, Color.WHITE)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = pool_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = WORLD_CULL_AABB
	add_child(mmi)
	return mm


func _ensure_decal_pool_capacity(needed: int) -> void:
	var current: int = _decals.size()
	if needed <= current:
		return
	_decal_active.resize(needed)
	_decal_age.resize(needed)
	_decal_life.resize(needed)
	_decal_fade.resize(needed)
	_decal_spawn_seq.resize(needed)
	for i: int in range(current, needed):
		var decal := Decal.new()
		decal.name = "BloodDecal%d" % i
		decal.texture_albedo = _decal_textures_crimson[i % _decal_textures_crimson.size()]
		decal.albedo_mix = 1.0
		decal.upper_fade = 0.22
		decal.lower_fade = 0.22
		decal.normal_fade = 0.45
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = 45.0
		decal.distance_fade_length = 15.0
		decal.size = Vector3(1.2, 0.75, 1.2)
		decal.visible = false
		_decal_root.add_child(decal)
		_decals.append(decal)
		_decal_quads.append(_make_decal_quad(decal) if use_quad_fallback else null)
		_decal_active[i] = 0
		_decal_age[i] = 0.0
		_decal_life[i] = 0.0
		_decal_fade[i] = 1.0
		_decal_spawn_seq[i] = 0


# ---------------------------------------------------------------------------
# Event handlers (strictly decoupled from enemies and weapons)
# ---------------------------------------------------------------------------

func _on_explosion(origin: Vector3, radius: float, _force: float, _source: Node) -> void:
	_last_explosion_frame = Engine.get_physics_frames()
	_last_explosion_origin = origin
	_last_explosion_radius = radius

	for kill: Dictionary in _ungibbed_kills:
		var at: Vector3 = kill["origin"]
		if int(kill["frame"]) != _last_explosion_frame or at.distance_to(origin) > radius + 1.5:
			continue
		var away: Vector3 = (at - origin).normalized() if at.distance_squared_to(origin) > 0.001 else Vector3.UP
		_spawn_gib_burst(at, away, false)
		set_process(true)
		set_physics_process(true)
	_ungibbed_kills.clear()


func _on_weapon_fired(mode: StringName, origin: Vector3, _direction: Vector3) -> void:
	_shot_mode = mode
	_shot_origin = origin
	_shot_frame = Engine.get_physics_frames()


func _on_hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	if damage <= 0.0:
		return
	if not _is_gore_enabled():
		return
	if _is_prop(target):
		return

	var hit_normal: Vector3 = normal.normalized()
	if hit_normal.length_squared() < 0.001:
		hit_normal = Vector3.UP

	var close_volley: bool = _shot_mode == &"volley" and _shot_frame == Engine.get_physics_frames() \
			and _shot_origin.distance_to(point) <= Tune.data.volley_falloff_start_m
	_record_target_hit(target, point, hit_normal, damage, is_weakpoint, is_rage_shot, close_volley)
	_spawn_hit_splat_burst(point, hit_normal, damage, is_weakpoint, is_rage_shot)
	set_process(true)


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	if not _is_gore_enabled():
		return

	var hit_info: Dictionary = _pop_target_hit(enemy)
	var origin: Vector3 = Vector3.ZERO
	var has_origin: bool = false
	var hit_normal: Vector3 = Vector3.UP
	var kill_damage: float = 0.0
	var is_rage_shot: bool = false
	var close_volley: bool = false
	var has_hit_normal: bool = false

	if not hit_info.is_empty():
		origin = hit_info["point"]
		hit_normal = hit_info["normal"]
		kill_damage = float(hit_info["damage"])
		is_rage_shot = bool(hit_info["is_rage_shot"])
		close_volley = bool(hit_info["close_volley"])
		has_origin = true
		has_hit_normal = true

	var enemy_node3d: Node3D = enemy as Node3D if (enemy != null and is_instance_valid(enemy) and enemy is Node3D) else null
	if not has_origin and enemy_node3d != null:
		origin = enemy_node3d.global_position + Vector3(0.0, 1.0, 0.0)
		has_origin = true

	if not has_origin:
		return

	# Check whether a same-frame explosion caused this kill (e.g., satchel charge).
	var gib_threshold: float = Tune.data.gore_gib_damage_threshold if Tune.data != null else 60.0
	var phys_frame: int = Engine.get_physics_frames()
	if _last_explosion_frame == phys_frame and origin.distance_to(_last_explosion_origin) <= _last_explosion_radius + 1.5:
		kill_damage = maxf(kill_damage, gib_threshold)
		if not has_hit_normal:
			var from_blast: Vector3 = origin - _last_explosion_origin
			if from_blast.length_squared() > 0.001:
				hit_normal = -from_blast.normalized()
				has_hit_normal = true

	# 1. Stamp pooled ink-splat Decal(s) onto nearby arena surfaces (floor + nearest wall).
	_stamp_kill_decals(enemy, origin, hit_normal, has_hit_normal, by_weakpoint)

	# 2. Big comic rupture splat burst at the kill point.
	var burst_accent: Color = COLOR_BLOOD_RAGE if is_rage_shot else (COLOR_BLOOD_WEAKPOINT if by_weakpoint else COLOR_BLOOD_BODY)
	_spawn_splat_card(origin + Vector3(0.0, 0.05, 0.0), _rng.randf_range(0.72, 0.96), _splat_lifetime() * 1.25, burst_accent)
	var extra_drops: int = 5 if low_quality else 10
	for _i: int in range(extra_drops):
		var dir: Vector3 = _random_sphere_dir(0.35)
		var spd: float = _rng.randf_range(4.2, 9.4)
		_spawn_droplet(origin, dir * spd, _rng.randf_range(0.12, 0.21), _droplet_lifetime() * _rng.randf_range(0.9, 1.25), burst_accent)

	# 3. Big kill -> 4-8 chunky ink-outlined 3D gib pieces with simple physics!
	var is_big_kill: bool = by_weakpoint or kill_damage >= gib_threshold or is_rage_shot or close_volley
	if is_big_kill:
		var blast_dir: Vector3 = -hit_normal if has_hit_normal else Vector3.UP
		_spawn_gib_burst(origin, blast_dir, by_weakpoint)
	else:
		_last_gib_burst_count = 0
		if not _ungibbed_kills.is_empty() and int(_ungibbed_kills[0]["frame"]) != phys_frame:
			_ungibbed_kills.clear()
		_ungibbed_kills.append({"origin": origin, "frame": phys_frame})

	set_process(true)
	if _gib_active_count > 0:
		set_physics_process(true)


func _is_gore_enabled() -> bool:
	return Tune.data.gore_enabled if Tune.data != null else true


## Props (breakables, the secret padlock) don't bleed. The signal may carry the prop or a part of it.
func _is_prop(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	for node: Node in [target, target.get_parent(), target.owner]:
		if node is BreakableScript or node is SecretPadlockScript:
			return true
	return false


func _record_target_hit(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
	close_volley: bool,
) -> void:
	if target == null or not is_instance_valid(target):
		return
	var id: int = target.get_instance_id()
	var phys_frame: int = Engine.get_physics_frames()
	var total_dmg: float = damage
	var merged_weak: bool = is_weakpoint
	var merged_rage: bool = is_rage_shot
	var merged_volley: bool = close_volley
	if _recent_hits.has(id):
		var prev: Dictionary = _recent_hits[id]
		if int(prev["frame"]) == phys_frame:
			# Accumulate same-frame multi-pellet hits (e.g. close volley blast).
			total_dmg += float(prev["damage"])
			merged_weak = merged_weak or bool(prev["is_weakpoint"])
			merged_rage = merged_rage or bool(prev["is_rage_shot"])
			merged_volley = merged_volley or bool(prev["close_volley"])

	if _recent_hits.size() >= HIT_CACHE_MAX and not _recent_hits.has(id):
		_prune_hit_cache()

	_recent_hits[id] = {
		"point": point,
		"normal": normal,
		"damage": total_dmg,
		"is_weakpoint": merged_weak,
		"is_rage_shot": merged_rage,
		"close_volley": merged_volley,
		"frame": phys_frame,
		"time": _clock_s,
	}


func _pop_target_hit(target: Node) -> Dictionary:
	if target == null or not is_instance_valid(target):
		return {}
	var id: int = target.get_instance_id()
	if not _recent_hits.has(id):
		return {}
	var info: Dictionary = _recent_hits[id]
	_recent_hits.erase(id)
	if _clock_s - float(info["time"]) > HIT_CACHE_TTL_S:
		return {}
	return info


func _prune_hit_cache() -> void:
	var to_remove: Array = []
	for key: Variant in _recent_hits.keys():
		var info: Dictionary = _recent_hits[key]
		if _clock_s - float(info["time"]) > HIT_CACHE_TTL_S:
			to_remove.append(key)
	for key: Variant in to_remove:
		_recent_hits.erase(key)
	if _recent_hits.size() >= HIT_CACHE_MAX:
		_recent_hits.clear()


# ---------------------------------------------------------------------------
# Layer 1: Ink-splat hit burst + ballistic ink droplets
# ---------------------------------------------------------------------------

func _spawn_hit_splat_burst(
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	var accent: Color = COLOR_BLOOD_BODY
	var scale_mult: float = clampf(0.88 + damage * 0.004, 0.88, 1.35)
	if is_weakpoint:
		# Weakpoint hits get unmistakable amber-tinted comic ink-splat burst.
		accent = COLOR_BLOOD_WEAKPOINT
		scale_mult = maxf(scale_mult, 1.28)
	elif is_rage_shot:
		accent = COLOR_BLOOD_RAGE
		scale_mult = maxf(scale_mult, 1.40)

	_last_splat_color = accent
	var burst_origin: Vector3 = point + normal * 0.08
	var card_size: float = _rng.randf_range(0.46, 0.60) * scale_mult
	_spawn_splat_card(burst_origin, card_size, _splat_lifetime(), accent)

	var base_drops: int = Tune.data.gore_droplets_per_hit if Tune.data != null else 7
	var drop_count: int = maxi(2, base_drops / 2) if low_quality else base_drops
	if is_weakpoint:
		drop_count += 2
	for _i: int in range(drop_count):
		var dir: Vector3 = _random_hemisphere_dir(normal, 0.92)
		var spd: float = _rng.randf_range(3.8, 8.4) * scale_mult
		var drop_accent: Color = accent
		# On weakpoint hits, mix rich crimson and amber droplets so it reads clearly as amber-tinted gore.
		if is_weakpoint and _rng.randf() < 0.35:
			drop_accent = COLOR_BLOOD_BODY
		_spawn_droplet(
			burst_origin + dir * _rng.randf_range(0.14, 0.32),
			dir * spd,
			_rng.randf_range(0.09, 0.15) * scale_mult,
			_droplet_lifetime() * _rng.randf_range(0.75, 1.20),
			drop_accent,
		)


func _splat_lifetime() -> float:
	return Tune.data.gore_splat_life_s if Tune.data != null else 0.18


func _droplet_lifetime() -> float:
	return Tune.data.gore_droplet_life_s if Tune.data != null else 0.28


func _spawn_splat_card(pos: Vector3, size: float, life: float, accent: Color) -> void:
	var idx: int = _splat_cursor
	_splat_cursor = (_splat_cursor + 1) % _splat_cap
	if _splat_life[idx] <= 0.0:
		_splat_active_count += 1
	var seed_ang: float = _rng.randf_range(0.0, TAU)
	_splat_pos[idx] = pos
	_splat_age[idx] = -1.0 # Hitch-frame guard: frame 0 always renders at full visibility.
	_splat_life[idx] = life
	_splat_size[idx] = size
	_splat_seed[idx] = seed_ang
	_splat_mm.set_instance_color(idx, _to_linear_rgb(accent))
	_splat_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(size, size, size)), pos))
	_splat_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_SPLAT_BURST, seed_ang, 1.0))


func _spawn_droplet(pos: Vector3, vel: Vector3, size: float, life: float, accent: Color) -> void:
	var idx: int = _droplet_cursor
	_droplet_cursor = (_droplet_cursor + 1) % _droplet_cap
	if _droplet_life[idx] <= 0.0:
		_droplet_active_count += 1
	var seed_ang: float = _rng.randf_range(0.0, TAU)
	_droplet_pos[idx] = pos
	_droplet_vel[idx] = vel
	_droplet_age[idx] = -1.0
	_droplet_life[idx] = life
	_droplet_size[idx] = size
	_droplet_seed[idx] = seed_ang
	_droplet_mm.set_instance_color(idx, _to_linear_rgb(accent))
	_droplet_mm.set_instance_transform(idx, _make_velocity_transform(pos, vel, size, size * 2.4))
	_droplet_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_INK_DROPLET, seed_ang, 1.0))


func _step_splats(delta: float) -> void:
	for i: int in range(_splat_cap):
		var life: float = _splat_life[i]
		if life <= 0.0:
			continue
		if _splat_age[i] < 0.0:
			_splat_age[i] = 0.0
			_splat_mm.set_instance_custom_data(i, Color(0.0, SHAPE_SPLAT_BURST, _splat_seed[i], 1.0))
			continue
		var age: float = _splat_age[i] + delta
		if age >= life:
			_splat_life[i] = 0.0
			_splat_active_count -= 1
			_splat_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_splat_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_splat_age[i] = age
			var t: float = age / life
			var s: float = _splat_size[i] * lerpf(1.0, 1.22, t)
			_splat_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), _splat_pos[i]))
			_splat_mm.set_instance_custom_data(i, Color(t, SHAPE_SPLAT_BURST, _splat_seed[i], 1.0))


func _step_droplets(delta: float) -> void:
	var gravity: float = Tune.data.gore_gib_gravity_mps2 if Tune.data != null else 20.0
	for i: int in range(_droplet_cap):
		var life: float = _droplet_life[i]
		if life <= 0.0:
			continue
		var dt: float = delta
		var age: float
		if _droplet_age[i] < 0.0:
			dt = minf(delta, 0.0167)
			age = dt
		else:
			age = _droplet_age[i] + dt
		if age >= life:
			_droplet_life[i] = 0.0
			_droplet_active_count -= 1
			_droplet_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_droplet_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_droplet_age[i] = age
			var vel: Vector3 = _droplet_vel[i]
			vel.y -= gravity * dt
			vel *= maxf(0.0, 1.0 - 2.6 * dt)
			var pos: Vector3 = _droplet_pos[i] + vel * dt
			_droplet_vel[i] = vel
			_droplet_pos[i] = pos
			var t: float = age / life
			var s: float = _droplet_size[i]
			_droplet_mm.set_instance_transform(i, _make_velocity_transform(pos, vel, s, s * lerpf(2.4, 1.1, t)))
			_droplet_mm.set_instance_custom_data(i, Color(t, SHAPE_INK_DROPLET, _droplet_seed[i], 1.0))


# ---------------------------------------------------------------------------
# Layer 2: Pooled Decal nodes stamped onto nearby surfaces on enemy_killed
# ---------------------------------------------------------------------------

func _stamp_kill_decals(
	enemy: Node,
	origin: Vector3,
	hit_normal: Vector3,
	has_hit_normal: bool,
	by_weakpoint: bool,
) -> void:
	var max_decals: int = maxi(0, Tune.data.gore_decal_max if Tune.data != null else 48)
	if max_decals <= 0:
		return

	var radius: float = Tune.data.gore_decal_search_radius_m if Tune.data != null else 4.0
	var size_min: float = Tune.data.gore_decal_size_min_m if Tune.data != null else 0.9
	var size_max: float = Tune.data.gore_decal_size_max_m if Tune.data != null else 1.55
	var exclude_rids: Array[RID] = _collect_collision_rids(enemy)

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	var floor_stamped: bool = false

	# 1. Primary floor splatter pool directly under the killed enemy.
	if space != null:
		var down_start: Vector3 = origin + Vector3(0.0, 0.35, 0.0)
		var down_query := PhysicsRayQueryParameters3D.create(down_start, down_start + Vector3.DOWN * radius)
		down_query.exclude = exclude_rids
		var down_hit: Dictionary = space.intersect_ray(down_query)
		if not down_hit.is_empty():
			var sz: float = _rng.randf_range(size_min, size_max)
			_place_decal(down_hit["position"], down_hit["normal"], sz, false, by_weakpoint)
			floor_stamped = true

	if not floor_stamped:
		# Fallback ground projection when no floor collider is mounted (e.g. isolated tests).
		var ground_y: float = maxf(0.0, origin.y - 1.0)
		if enemy != null and is_instance_valid(enemy) and enemy is Node3D:
			ground_y = (enemy as Node3D).global_position.y
		var sz: float = _rng.randf_range(size_min, size_max)
		_place_decal(Vector3(origin.x, ground_y, origin.z), Vector3.UP, sz, false, by_weakpoint)

	# 2. Optional directional wall splatter behind the enemy if a surface sits within reach.
	if space != null and max_decals > 1:
		var wall_dirs: Array[Vector3] = []
		if has_hit_normal:
			var behind := Vector3(-hit_normal.x, 0.0, -hit_normal.z)
			if behind.length_squared() > 0.01:
				wall_dirs.append(behind.normalized())
		wall_dirs.append(Vector3.FORWARD)
		wall_dirs.append(Vector3.BACK)
		wall_dirs.append(Vector3.LEFT)
		wall_dirs.append(Vector3.RIGHT)

		var best_hit: Dictionary = {}
		var best_dist_sq: float = radius * radius + 1.0
		for dir: Vector3 in wall_dirs:
			var wq := PhysicsRayQueryParameters3D.create(origin, origin + dir * radius)
			wq.exclude = exclude_rids
			var wh: Dictionary = space.intersect_ray(wq)
			if not wh.is_empty():
				var d_sq: float = origin.distance_squared_to(wh["position"])
				# Prioritize the exit-wound wall direction first when within reach.
				if best_hit.is_empty() or d_sq < best_dist_sq:
					best_hit = wh
					best_dist_sq = d_sq
					if has_hit_normal and dir == wall_dirs[0]:
						break
		if not best_hit.is_empty():
			var wall_sz: float = _rng.randf_range(size_min * 0.9, size_max * 1.1)
			_place_decal(best_hit["position"], best_hit["normal"], wall_sz, true, by_weakpoint)


func _place_decal(
	pos: Vector3,
	normal: Vector3,
	size_m: float,
	is_wall: bool,
	by_weakpoint: bool,
) -> void:
	var max_decals: int = maxi(0, Tune.data.gore_decal_max if Tune.data != null else 48)
	if max_decals <= 0:
		return
	_ensure_decal_pool_capacity(max_decals)
	_enforce_decal_limit(max_decals)

	var slot: int = _acquire_decal_slot(max_decals)
	var decal: Decal = _decals[slot]

	var tex_pool: Array[ImageTexture] = _decal_textures_weakpoint if by_weakpoint else _decal_textures_crimson
	var tex_idx: int = 0
	if by_weakpoint:
		tex_idx = 1 if (is_wall and tex_pool.size() > 1) else (_rng.randi() % tex_pool.size())
	else:
		# Variants 0..1 are radial floor pools, variants 2..3 are directional wall slashes.
		tex_idx = (2 + (_rng.randi() % 2)) if is_wall else (_rng.randi() % 2)
	decal.texture_albedo = tex_pool[tex_idx % tex_pool.size()]

	var surf_n: Vector3 = normal.normalized()
	if surf_n.length_squared() < 0.001:
		surf_n = Vector3.UP
	var roll: float = _rng.randf_range(0.0, TAU)
	decal.global_transform = Transform3D(_make_y_aligned_basis(surf_n, roll), pos)

	var aspect: float = _rng.randf_range(1.1, 1.38) if is_wall else _rng.randf_range(0.92, 1.12)
	decal.size = Vector3(size_m, 0.78, size_m * aspect)
	decal.modulate = Color(1.0, 1.0, 1.0, 1.0)
	decal.visible = true
	_sync_decal_quad(slot)

	var life_s: float = Tune.data.gore_decal_life_s if Tune.data != null else 18.0
	var fade_s: float = Tune.data.gore_decal_fade_s if Tune.data != null else 1.5
	if _decal_active[slot] == 0:
		_decal_active[slot] = 1
		_decal_active_count += 1
	_decal_age[slot] = 0.0
	_decal_life[slot] = life_s
	_decal_fade[slot] = maxf(fade_s, 0.05)
	_decal_seq_counter += 1
	_decal_spawn_seq[slot] = _decal_seq_counter


func _acquire_decal_slot(max_decals: int) -> int:
	# Use a free slot if under the active cap.
	if _decal_active_count < max_decals:
		for i: int in range(mini(max_decals, _decals.size())):
			if _decal_active[i] == 0:
				return i
	# Otherwise recycle the oldest active decal so total alive never exceeds `gore_decal_max`.
	var oldest_idx: int = 0
	var oldest_seq: int = 1 << 62
	for i: int in range(_decals.size()):
		if _decal_active[i] != 0 and _decal_spawn_seq[i] < oldest_seq:
			oldest_seq = _decal_spawn_seq[i]
			oldest_idx = i
	return oldest_idx


func _enforce_decal_limit(max_decals: int) -> void:
	while _decal_active_count > max_decals:
		var oldest_idx: int = -1
		var oldest_seq: int = 1 << 62
		for i: int in range(_decals.size()):
			if _decal_active[i] != 0 and _decal_spawn_seq[i] < oldest_seq:
				oldest_seq = _decal_spawn_seq[i]
				oldest_idx = i
		if oldest_idx < 0:
			break
		_decal_active[oldest_idx] = 0
		_decals[oldest_idx].visible = false
		_decal_active_count -= 1


func _step_decals(delta: float) -> void:
	var max_decals: int = maxi(0, Tune.data.gore_decal_max if Tune.data != null else 48)
	_enforce_decal_limit(max_decals)
	for i: int in range(_decals.size()):
		if _decal_active[i] == 0:
			continue
		var age: float = _decal_age[i] + delta
		_decal_age[i] = age
		var life: float = _decal_life[i]
		var fade_s: float = _decal_fade[i]
		if age <= life:
			_decals[i].modulate.a = 1.0
		elif age >= life + fade_s:
			_decal_active[i] = 0
			_decal_active_count -= 1
			_decals[i].visible = false
			_decals[i].modulate.a = 1.0
		else:
			var t: float = clampf((age - life) / fade_s, 0.0, 1.0)
			_decals[i].modulate.a = 1.0 - t
		_sync_decal_quad(i)


## A unit quad lying in the decal's XZ plane, lifted a little off the surface: the web stand-in for a Decal.
func _make_decal_quad(decal: Decal) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = decal.texture_albedo
	var mi := MeshInstance3D.new()
	mi.name = "WebQuad"
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.03, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal.add_child(mi)
	return mi


## Copies the decal's texture, footprint and fade onto its web quad (no-op on desktop).
func _sync_decal_quad(i: int) -> void:
	if i >= _decal_quads.size() or _decal_quads[i] == null:
		return
	var decal: Decal = _decals[i]
	var mi: MeshInstance3D = _decal_quads[i]
	var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
	mat.albedo_texture = decal.texture_albedo
	mat.albedo_color = Color(1.0, 1.0, 1.0, decal.modulate.a)
	mi.scale = Vector3(decal.size.x, 1.0, decal.size.z)


# ---------------------------------------------------------------------------
# Layer 3: Pooled chunky ink-outlined 3D gibs with simple ballistic physics
# ---------------------------------------------------------------------------

func _spawn_gib_burst(origin: Vector3, blast_dir: Vector3, by_weakpoint: bool) -> void:
	var max_pool: int = maxi(0, Tune.data.gore_gib_pool_max if Tune.data != null else 48)
	if max_pool <= 0:
		_last_gib_burst_count = 0
		return

	var min_c: int = maxi(1, Tune.data.gore_gib_min_count if Tune.data != null else 4)
	var max_c: int = maxi(min_c, Tune.data.gore_gib_max_count if Tune.data != null else 8)
	var count: int = _rng.randi_range(min_c, max_c)
	_last_gib_burst_count = count

	var spd_min: float = Tune.data.gore_gib_speed_min if Tune.data != null else 4.5
	var spd_max: float = Tune.data.gore_gib_speed_max if Tune.data != null else 9.0
	var up_boost: float = Tune.data.gore_gib_upward_boost if Tune.data != null else 4.2
	var life_s: float = Tune.data.gore_gib_life_s if Tune.data != null else 6.0
	var fade_s: float = Tune.data.gore_gib_fade_s if Tune.data != null else 1.0

	var dir_bias: Vector3 = blast_dir.normalized() if blast_dir.length_squared() > 0.001 else Vector3.UP

	for i: int in range(count):
		var slot: int = _acquire_gib_slot(max_pool)
		# Hide previous variant instance if recycling a live slot.
		if _gib_active[slot] != 0:
			var old_v: int = _gib_variant[slot]
			_gib_mms[old_v].set_instance_transform(slot, INACTIVE_TRANSFORM)
			_gib_mms[old_v].set_instance_custom_data(slot, INACTIVE_CUSTOM)
		else:
			_gib_active[slot] = 1
			_gib_active_count += 1

		var variant: int = (i + _rng.randi_range(0, GIB_VARIANT_COUNT - 1)) % GIB_VARIANT_COUNT
		var spread_dir: Vector3 = (_random_sphere_dir(0.25) + dir_bias * 0.45).normalized()
		var speed: float = _rng.randf_range(spd_min, spd_max)
		var vel: Vector3 = spread_dir * speed
		vel.y = maxf(vel.y, 0.8) + up_boost * _rng.randf_range(0.55, 1.15)

		var start_pos: Vector3 = origin + Vector3(
			_rng.randf_range(-0.22, 0.22),
			_rng.randf_range(-0.15, 0.28),
			_rng.randf_range(-0.22, 0.22),
		)
		var chunk_scale: float = _rng.randf_range(0.85, 1.32)
		var rot := Basis.from_euler(Vector3(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
		))

		var col: Color = COLOR_GIB_PALETTE[variant % COLOR_GIB_PALETTE.size()]
		if by_weakpoint and i == 0:
			# Give one fractured weakpoint chunk the hot amber weakpoint accent!
			col = COLOR_BLOOD_WEAKPOINT

		_gib_variant[slot] = variant
		_gib_pos[slot] = start_pos
		_gib_vel[slot] = vel
		_gib_rot[slot] = rot
		_gib_ang_axis[slot] = _random_sphere_dir(0.0)
		_gib_ang_speed[slot] = _rng.randf_range(6.5, 14.0)
		_gib_scale[slot] = chunk_scale
		_gib_age[slot] = 0.0
		_gib_life[slot] = life_s * _rng.randf_range(0.88, 1.12)
		_gib_fade[slot] = maxf(fade_s, 0.1)
		_gib_resting[slot] = 0
		_gib_seq_counter += 1
		_gib_spawn_seq[slot] = _gib_seq_counter

		var mm: MultiMesh = _gib_mms[variant]
		mm.set_instance_color(slot, _to_linear_rgb(col))
		mm.set_instance_transform(slot, Transform3D(rot.scaled(Vector3.ONE * chunk_scale), start_pos))
		mm.set_instance_custom_data(slot, Color(1.0, 0.0, _rng.randf_range(0.0, TAU), 1.0))


func _acquire_gib_slot(max_pool: int) -> int:
	var cap: int = mini(max_pool, _gib_cap)
	_enforce_gib_limit(cap)
	if _gib_active_count < cap:
		for i: int in range(cap):
			if _gib_active[i] == 0:
				return i
	var oldest_idx: int = 0
	var oldest_seq: int = 1 << 62
	for i: int in range(_gib_cap):
		if _gib_active[i] != 0 and _gib_spawn_seq[i] < oldest_seq:
			oldest_seq = _gib_spawn_seq[i]
			oldest_idx = i
	return oldest_idx


func _enforce_gib_limit(cap: int) -> void:
	while _gib_active_count > cap:
		var oldest_idx: int = -1
		var oldest_seq: int = 1 << 62
		for i: int in range(_gib_cap):
			if _gib_active[i] != 0 and _gib_spawn_seq[i] < oldest_seq:
				oldest_seq = _gib_spawn_seq[i]
				oldest_idx = i
		if oldest_idx < 0:
			break
		var v: int = _gib_variant[oldest_idx]
		_gib_mms[v].set_instance_transform(oldest_idx, INACTIVE_TRANSFORM)
		_gib_mms[v].set_instance_custom_data(oldest_idx, INACTIVE_CUSTOM)
		_gib_active[oldest_idx] = 0
		_gib_resting[oldest_idx] = 0
		_gib_active_count -= 1


func _step_gib_physics(delta: float) -> void:
	var gravity: float = Tune.data.gore_gib_gravity_mps2 if Tune.data != null else 20.0
	var bounce: float = Tune.data.gore_gib_bounce if Tune.data != null else 0.35
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	var dt: float = minf(delta, 0.05)

	for i: int in range(_gib_cap):
		if _gib_active[i] == 0 or _gib_resting[i] != 0:
			continue

		var pos: Vector3 = _gib_pos[i]
		var vel: Vector3 = _gib_vel[i]
		var radius: float = 0.095 * _gib_scale[i]

		vel.y -= gravity * dt
		vel *= maxf(0.0, 1.0 - 0.35 * dt)
		var next_pos: Vector3 = pos + vel * dt
		var collided: bool = false

		if space != null:
			var step_vec: Vector3 = next_pos - pos
			var step_len: float = step_vec.length()
			if step_len > 0.0001:
				var ray_end: Vector3 = next_pos + (step_vec / step_len) * radius
				var query := PhysicsRayQueryParameters3D.create(pos, ray_end)
				var hit: Dictionary = space.intersect_ray(query)
				if not hit.is_empty():
					var n: Vector3 = (hit["normal"] as Vector3).normalized()
					pos = (hit["position"] as Vector3) + n * radius
					vel = vel.bounce(n) * bounce
					# Tangential floor friction so chunks slide and settle crisply.
					if n.y > 0.65:
						vel.x *= 0.72
						vel.z *= 0.72
					_gib_ang_speed[i] *= 0.62
					collided = true
					if n.y > 0.65 and vel.length_squared() < 0.40:
						vel = Vector3.ZERO
						_gib_ang_speed[i] = 0.0
						_gib_resting[i] = 1

		if not collided:
			pos = next_pos
			# Fallback floor plane at y=0 for scenes without floor colliders.
			if space == null and pos.y < radius:
				pos.y = radius
				vel.y = absf(vel.y) * bounce
				vel.x *= 0.72
				vel.z *= 0.72
				_gib_ang_speed[i] *= 0.62
				if vel.length_squared() < 0.40:
					vel = Vector3.ZERO
					_gib_ang_speed[i] = 0.0
					_gib_resting[i] = 1

		var rot: Basis = _gib_rot[i]
		if _gib_ang_speed[i] > 0.01:
			rot = rot.rotated(_gib_ang_axis[i], _gib_ang_speed[i] * dt).orthonormalized()
			_gib_rot[i] = rot

		_gib_pos[i] = pos
		_gib_vel[i] = vel
		var fade_factor: float = _compute_gib_fade(i)
		var visual_scale: float = _gib_scale[i] * lerpf(0.35, 1.0, fade_factor)
		_gib_mms[_gib_variant[i]].set_instance_transform(
			i,
			Transform3D(rot.scaled(Vector3.ONE * visual_scale), pos),
		)


func _step_gib_lifetimes(delta: float) -> void:
	var max_pool: int = maxi(0, Tune.data.gore_gib_pool_max if Tune.data != null else 48)
	_enforce_gib_limit(mini(max_pool, _gib_cap))
	for i: int in range(_gib_cap):
		if _gib_active[i] == 0:
			continue
		var age: float = _gib_age[i] + delta
		_gib_age[i] = age
		var life: float = _gib_life[i]
		var fade_s: float = _gib_fade[i]
		var v: int = _gib_variant[i]
		if age >= life + fade_s:
			_gib_active[i] = 0
			_gib_resting[i] = 0
			_gib_active_count -= 1
			_gib_mms[v].set_instance_transform(i, INACTIVE_TRANSFORM)
			_gib_mms[v].set_instance_custom_data(i, INACTIVE_CUSTOM)
		elif age > life:
			var fade_val: float = 1.0 - clampf((age - life) / fade_s, 0.0, 1.0)
			var visual_scale: float = _gib_scale[i] * lerpf(0.35, 1.0, fade_val)
			_gib_mms[v].set_instance_transform(
				i,
				Transform3D(_gib_rot[i].scaled(Vector3.ONE * visual_scale), _gib_pos[i]),
			)
			_gib_mms[v].set_instance_custom_data(i, Color(fade_val, 0.0, 0.0, 1.0))


func _compute_gib_fade(idx: int) -> float:
	var age: float = _gib_age[idx]
	var life: float = _gib_life[idx]
	if age <= life:
		return 1.0
	return 1.0 - clampf((age - life) / maxf(_gib_fade[idx], 0.05), 0.0, 1.0)


# ---------------------------------------------------------------------------
# Procedural comic geometry & ink-splat decal texture generators (run once)
# ---------------------------------------------------------------------------

static func _ensure_decal_textures() -> void:
	if not _decal_textures_crimson.is_empty():
		return
	# 2 wide floor splatter pools + 2 directional wall slash splatters (crimson).
	_decal_textures_crimson.append(_generate_splat_decal_texture(101, false, false))
	_decal_textures_crimson.append(_generate_splat_decal_texture(202, false, false))
	_decal_textures_crimson.append(_generate_splat_decal_texture(303, true, false))
	_decal_textures_crimson.append(_generate_splat_decal_texture(404, true, false))
	# 2 weakpoint-kill splatter pools (crimson ink + hot amber #ffb21f flecks).
	_decal_textures_weakpoint.append(_generate_splat_decal_texture(505, false, true))
	_decal_textures_weakpoint.append(_generate_splat_decal_texture(606, true, true))


static func _generate_splat_decal_texture(seed_val: int, directional: bool, amber_flecks: bool) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var p1: float = rng.randf_range(0.0, TAU)
	var p2: float = rng.randf_range(0.0, TAU)
	var p3: float = rng.randf_range(0.0, TAU)
	var p4: float = rng.randf_range(0.0, TAU)
	var spike_k: float = 5.0 if directional else 6.0

	# Pre-generate satellite ink droplets: [x, y, radius, radius_ink_sq, radius_fill_sq]
	var drop_count: int = 12 if directional else 10
	var drop_x := PackedFloat32Array()
	var drop_y := PackedFloat32Array()
	var drop_r_sq := PackedFloat32Array()
	var drop_ink_sq := PackedFloat32Array()
	drop_x.resize(drop_count)
	drop_y.resize(drop_count)
	drop_r_sq.resize(drop_count)
	drop_ink_sq.resize(drop_count)
	for d: int in range(drop_count):
		var a: float = (float(d) / float(drop_count)) * TAU + rng.randf_range(-0.28, 0.28)
		var dist: float = rng.randf_range(0.56, 0.84)
		var dx: float = cos(a) * dist * (0.78 if directional else 1.0)
		var dy: float = sin(a) * dist * (1.12 if directional else 1.0)
		var rad: float = rng.randf_range(0.032, 0.088)
		var ink_rad: float = rad + 0.036
		drop_x[d] = clampf(dx, -0.88, 0.88)
		drop_y[d] = clampf(dy, -0.88, 0.88)
		drop_r_sq[d] = rad * rad
		drop_ink_sq[d] = ink_rad * ink_rad

	var size: int = DECAL_TEX_SIZE
	var inv_half: float = 2.0 / float(size)
	var bytes := PackedByteArray()
	bytes.resize(size * size * 4)

	# Palette bytes (RGBA8)
	const INK_R := 20
	const INK_G := 16
	const INK_B := 18
	const DARK_R := 118
	const DARK_G := 14
	const DARK_B := 29
	const MID_R := 196
	const MID_G := 25
	const MID_B := 46
	var hi_r: int = 255 if amber_flecks else 235
	var hi_g: int = 178 if amber_flecks else 68
	var hi_b: int = 31 if amber_flecks else 84

	var idx: int = 0
	for py: int in range(size):
		var y: float = (float(py) + 0.5) * inv_half - 1.0
		for px: int in range(size):
			var x: float = (float(px) + 0.5) * inv_half - 1.0
			var r_sq: float = x * x + y * y
			if r_sq > 0.96:
				idx += 4
				continue

			# Stretch space slightly for directional wall slashes.
			var sx: float = x * (1.28 if directional else 1.0)
			var sy: float = y * (0.86 if directional else 1.0)
			var r: float = sqrt(sx * sx + sy * sy)
			var ang: float = atan2(sy, sx)

			# Irregular hand-inked comic puddle + radiating splatter fingers.
			var lobes: float = 0.12 * sin(ang * 4.0 + p1) \
					+ 0.09 * cos(ang * 7.0 + p2) \
					+ 0.05 * sin(ang * 11.0 + p3)
			var c_spike: float = maxf(cos(ang * spike_k + p4), 0.0)
			var spike: float = (c_spike * c_spike * c_spike * c_spike * c_spike * c_spike) * 0.28
			var blob_r: float = clampf(0.42 + lobes + spike, 0.16, 0.80)
			var ink_r: float = blob_r + 0.055

			var in_fill: bool = r < blob_r
			var in_ink: bool = (not in_fill) and (r < ink_r)

			if not in_fill:
				for d: int in range(drop_count):
					var ddx: float = x - drop_x[d]
					var ddy: float = y - drop_y[d]
					var dist_sq: float = ddx * ddx + ddy * ddy
					if dist_sq < drop_r_sq[d]:
						in_fill = true
						in_ink = false
						break
					elif dist_sq < drop_ink_sq[d]:
						in_ink = true

			if in_fill:
				# 2-band flat comic blood fill + 45-deg halftone dots in the outer shadow rim.
				var outer_band: bool = (r > blob_r * 0.68) and (r < blob_r)
				if outer_band:
					var h_u: float = (float(px) + float(py)) * 0.11
					var h_v: float = (float(px) - float(py)) * 0.11
					var fu: float = h_u - floorf(h_u) - 0.5
					var fv: float = h_v - floorf(h_v) - 0.5
					if fu * fu + fv * fv < 0.075:
						bytes[idx] = INK_R
						bytes[idx + 1] = INK_G
						bytes[idx + 2] = INK_B
						bytes[idx + 3] = 255
					else:
						bytes[idx] = DARK_R
						bytes[idx + 1] = DARK_G
						bytes[idx + 2] = DARK_B
						bytes[idx + 3] = 255
				elif r < blob_r * 0.52 and (sy - sx * 0.55) > 0.10 and r > blob_r * 0.16:
					# Sharp comic highlight / weakpoint amber fleck.
					bytes[idx] = hi_r
					bytes[idx + 1] = hi_g
					bytes[idx + 2] = hi_b
					bytes[idx + 3] = 255
				else:
					bytes[idx] = MID_R
					bytes[idx + 1] = MID_G
					bytes[idx + 2] = MID_B
					bytes[idx + 3] = 255
			elif in_ink:
				bytes[idx] = INK_R
				bytes[idx + 1] = INK_G
				bytes[idx + 2] = INK_B
				bytes[idx + 3] = 255

			idx += 4

	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Generates one of 4 chunky, watertight low-poly comic gib meshes with smooth radial
## normals (crack-free Pass 2 inverted-hull ink outlines) and Godot CW outward winding.
func _create_gib_chunk_mesh(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x91B00 + variant * 131

	var phi: float = (1.0 + sqrt(5.0)) * 0.5
	var base_verts: Array[Vector3] = [
		Vector3(-1.0, phi, 0.0), Vector3(1.0, phi, 0.0), Vector3(-1.0, -phi, 0.0), Vector3(1.0, -phi, 0.0),
		Vector3(0.0, -1.0, phi), Vector3(0.0, 1.0, phi), Vector3(0.0, -1.0, -phi), Vector3(0.0, 1.0, -phi),
		Vector3(phi, 0.0, -1.0), Vector3(phi, 0.0, 1.0), Vector3(-phi, 0.0, -1.0), Vector3(-phi, 0.0, 1.0),
	]
	var tris: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
	]

	var shape_scale := Vector3(0.13, 0.095, 0.09)
	match variant:
		1:
			# Torn bone / rib shard
			shape_scale = Vector3(0.17, 0.068, 0.075)
		2:
			# Angular armour/scrap wedge
			shape_scale = Vector3(0.145, 0.058, 0.125)
		3:
			# Compact jagged gore lump
			shape_scale = Vector3(0.105, 0.098, 0.102)
		_:
			pass

	var deformed: Array[Vector3] = []
	deformed.resize(base_verts.size())
	for i: int in range(base_verts.size()):
		var v: Vector3 = base_verts[i].normalized()
		var jitter: float = rng.randf_range(0.76, 1.24)
		deformed[i] = Vector3(v.x * shape_scale.x, v.y * shape_scale.y, v.z * shape_scale.z) * jitter

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for tri: Vector3i in tris:
		var v0: Vector3 = deformed[tri.x]
		var v1: Vector3 = deformed[tri.y]
		var v2: Vector3 = deformed[tri.z]
		# Enforce Godot front-face clockwise outward winding: (v2 - v0) x (v1 - v0) aligns with outward centroid.
		var outward: Vector3 = v0 + v1 + v2
		if (v2 - v0).cross(v1 - v0).dot(outward) < 0.0:
			var tmp: Vector3 = v1
			v1 = v2
			v2 = tmp
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
		# Smooth outward radial normals ensure Pass 2 inverted-hull outline has zero cracks at corners.
		norms.append(v0.normalized())
		norms.append(v1.normalized())
		norms.append(v2.normalized())

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Two orthogonal quads along +Y from y=-0.5 to y=+0.5 for 360-degree velocity-aligned droplets.
func _create_crossed_y_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([
		Vector3(-0.5, -0.5, 0.0), Vector3(0.5, -0.5, 0.0), Vector3(0.5, 0.5, 0.0),
		Vector3(-0.5, -0.5, 0.0), Vector3(0.5, 0.5, 0.0), Vector3(-0.5, 0.5, 0.0),
		Vector3(0.0, -0.5, -0.5), Vector3(0.0, -0.5, 0.5), Vector3(0.0, 0.5, 0.5),
		Vector3(0.0, -0.5, -0.5), Vector3(0.0, 0.5, 0.5), Vector3(0.0, 0.5, -0.5),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0),
		Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0),
		Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
	])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ---------------------------------------------------------------------------
# Allocation-free math & query helpers
# ---------------------------------------------------------------------------

func _collect_collision_rids(node: Node) -> Array[RID]:
	var rids: Array[RID] = []
	if node == null or not is_instance_valid(node):
		return rids
	if node is CollisionObject3D:
		rids.append((node as CollisionObject3D).get_rid())
	for child: Node in node.get_children():
		if child is CollisionObject3D:
			rids.append((child as CollisionObject3D).get_rid())
	return rids


func _make_y_aligned_basis(up_normal: Vector3, roll_rad: float) -> Basis:
	var y_axis: Vector3 = up_normal.normalized()
	var ref: Vector3 = Vector3.FORWARD if absf(y_axis.z) < 0.9 else Vector3.RIGHT
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	return Basis(y_axis, roll_rad) * Basis(x_axis, y_axis, z_axis)


func _make_velocity_transform(pos: Vector3, vel: Vector3, width: float, length: float) -> Transform3D:
	var y_axis: Vector3 = vel.normalized()
	if y_axis.length_squared() < 0.001:
		y_axis = Vector3.UP
	var ref: Vector3 = Vector3.UP if absf(y_axis.y) < 0.99 else Vector3.RIGHT
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	return Transform3D(Basis(x_axis * width, y_axis * length, z_axis * width), pos)


func _random_hemisphere_dir(normal: Vector3, spread: float) -> Vector3:
	var up_ref: Vector3 = Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT
	var tangent: Vector3 = up_ref.cross(normal).normalized()
	var bitangent: Vector3 = normal.cross(tangent).normalized()
	var angle: float = _rng.randf_range(0.0, TAU)
	var radial: float = _rng.randf_range(0.18, spread)
	return (normal + (tangent * cos(angle) + bitangent * sin(angle)) * radial).normalized()


func _to_linear_rgb(c: Color) -> Color:
	var lin: Color = c.srgb_to_linear()
	return Color(lin.r, lin.g, lin.b, c.a)


func _random_sphere_dir(min_y: float) -> Vector3:
	var theta: float = _rng.randf_range(0.0, TAU)
	var y: float = _rng.randf_range(min_y, 1.0)
	var r: float = sqrt(maxf(0.0, 1.0 - y * y))
	return Vector3(cos(theta) * r, y, sin(theta) * r).normalized()
