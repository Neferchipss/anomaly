class_name GunfireVfx
extends Node3D
## Comic-book gunfire VFX manager: pooled muzzle flashes, ink-edged tracers,
## world spark/debris bursts + comic bullet holes, and meatier Damageable hit bursts.
## Driven strictly by `Events.weapon_fired` and `Events.hit_landed` with zero per-shot allocations.

const SHADER_MUZZLE := preload("res://shaders/vfx/spatial_vfx_muzzle_flash.gdshader")
const SHADER_TRACER := preload("res://shaders/vfx/spatial_vfx_tracer.gdshader")
const SHADER_IMPACT := preload("res://shaders/vfx/spatial_vfx_impact_burst.gdshader")
const SHADER_DECAL := preload("res://shaders/vfx/spatial_vfx_bullet_hole.gdshader")

const MODE_PISTOL := &"pistol"
const MODE_RIFLE := &"rifle"
const MODE_VOLLEY := &"volley"

const SHAPE_SPARK := 0.0
const SHAPE_DUST := 1.0
const SHAPE_SHARD := 2.0
const SHAPE_STARBURST := 3.0
const SHAPE_RING := 4.0

const WORLD_CULL_AABB := AABB(Vector3(-250.0, -100.0, -250.0), Vector3(500.0, 200.0, 500.0))
const INACTIVE_TRANSFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))
const INACTIVE_CUSTOM := Color(0.0, 0.0, 0.0, 0.0)

## Art-bible colours (`kb/art-bible.md`).
const COLOR_SPARK := Color(1.0, 0.72, 0.22, 1.0)
const COLOR_DUST := Color(0.757, 0.675, 0.569, 0.0)
const COLOR_HIT_BODY := Color(0.92, 0.28, 0.16, 1.0)
const COLOR_HIT_WEAKPOINT := Color(1.0, 0.698, 0.122, 1.0) # #ffb21f reserved amber
const COLOR_HIT_RAGE := Color(1.0, 0.176, 0.227, 1.0) # #ff2d3a reserved Rage red
const COLOR_FLASH_LIGHT := Color(1.0, 0.76, 0.36, 1.0)

@export_group("Quality")
## Halves ballistic spark/shard counts and skips secondary impact OmniLight3Ds for low-quality fallback.
@export var low_quality: bool = false

@export_group("Pool Sizes")
@export_range(8, 128, 1) var tracer_pool_size: int = 48
@export_range(8, 64, 1) var world_flash_pool_size: int = 24
@export_range(16, 256, 1) var spark_pool_size: int = 128
@export_range(16, 256, 1) var dust_pool_size: int = 96
@export_range(16, 256, 1) var shard_pool_size: int = 160
@export_range(8, 64, 1) var starburst_pool_size: int = 32
@export_range(8, 64, 1) var ring_pool_size: int = 32
@export_range(16, 256, 1) var decal_pool_size: int = 96
@export_range(1, 4, 1) var hit_light_pool_size: int = 2

@export_group("Muzzle")
## Optional explicit Muzzle marker. If null, resolves a `Marker3D` named `Muzzle` once from the scene.
@export var muzzle_node: Node3D = null
## Fallback forward offset from `Events.weapon_fired` origin when no `Muzzle` marker is present.
@export_range(0.0, 2.0, 0.05) var fallback_muzzle_forward_m: float = 0.55

@export_group("Lifetimes (Seconds)")
@export_range(0.015, 0.15, 0.005) var pistol_flash_s: float = 0.050
@export_range(0.015, 0.15, 0.005) var rifle_flash_s: float = 0.034
@export_range(0.015, 0.15, 0.005) var volley_flash_s: float = 0.058
@export_range(0.02, 0.2, 0.005) var tracer_lifetime_s: float = 0.055
@export_range(0.02, 0.15, 0.005) var world_flash_lifetime_s: float = 0.036
@export_range(0.05, 0.5, 0.01) var spark_lifetime_s: float = 0.15
@export_range(0.05, 0.6, 0.01) var dust_lifetime_s: float = 0.20
@export_range(0.05, 0.5, 0.01) var shard_lifetime_s: float = 0.18
@export_range(0.03, 0.25, 0.005) var starburst_lifetime_s: float = 0.068
@export_range(0.04, 0.25, 0.005) var ring_lifetime_s: float = 0.085
@export_range(2.0, 60.0, 0.5) var decal_lifetime_s: float = 14.0

@export_group("Motion")
@export_range(0.0, 40.0, 0.5) var spark_gravity_mps2: float = 18.0
@export_range(0.0, 30.0, 0.5) var shard_gravity_mps2: float = 11.0
@export_range(0.002, 0.03, 0.001) var decal_surface_offset_m: float = 0.008

# --- Muzzle flash rig (pre-built once) ---
var _muzzle_rig: Node3D
var _muzzle_front_mesh: MeshInstance3D
var _muzzle_axial_a: MeshInstance3D
var _muzzle_axial_b: MeshInstance3D
var _muzzle_axial_c: MeshInstance3D
var _muzzle_front_mat: ShaderMaterial
var _muzzle_axial_mat: ShaderMaterial
var _muzzle_light: OmniLight3D
var _muzzle_age: float = 0.0
var _muzzle_life: float = 0.0
var _muzzle_light_peak: float = 0.0
var _muzzle_active: bool = false
var _last_muzzle_mode: StringName = &""
var _last_muzzle_scale: Vector3 = Vector3.ZERO
var _muzzle_roll_index: int = 0
var _last_flash_frame: int = -1

# --- Cached muzzle marker & shot pairing (zero extra raycasts) ---
var _cached_muzzle: Node3D = null
var _muzzle_searched: bool = false
var _shot_frame: int = -1
var _shot_mode: StringName = MODE_PISTOL
var _shot_muzzle_pos: Vector3 = Vector3.ZERO
var _last_tracer_idx: int = -1
var _shot_hits_claimed: int = 0

# --- Tracers MultiMesh pool ---
var _tracer_mm: MultiMesh
var _tracer_cursor: int = 0
var _tracer_active_count: int = 0
var _tracer_age: PackedFloat32Array = PackedFloat32Array()
var _tracer_life: PackedFloat32Array = PackedFloat32Array()
var _tracer_mode_val: PackedFloat32Array = PackedFloat32Array()
var _tracer_width: PackedFloat32Array = PackedFloat32Array()
var _tracer_from: PackedVector3Array = PackedVector3Array()

# --- World impact flash stars MultiMesh pool ---
var _world_flash_mm: MultiMesh
var _world_flash_cursor: int = 0
var _world_flash_active_count: int = 0
var _world_flash_pos: PackedVector3Array = PackedVector3Array()
var _world_flash_age: PackedFloat32Array = PackedFloat32Array()
var _world_flash_life: PackedFloat32Array = PackedFloat32Array()
var _world_flash_size: PackedFloat32Array = PackedFloat32Array()
var _world_flash_seed: PackedFloat32Array = PackedFloat32Array()

# --- Ballistic particles MultiMesh pools (sparks, dust, shards) ---
var _spark_mm: MultiMesh
var _spark_cursor: int = 0
var _spark_active_count: int = 0
var _spark_pos: PackedVector3Array = PackedVector3Array()
var _spark_vel: PackedVector3Array = PackedVector3Array()
var _spark_age: PackedFloat32Array = PackedFloat32Array()
var _spark_life: PackedFloat32Array = PackedFloat32Array()
var _spark_size: PackedFloat32Array = PackedFloat32Array()
var _spark_seed: PackedFloat32Array = PackedFloat32Array()

var _dust_mm: MultiMesh
var _dust_cursor: int = 0
var _dust_active_count: int = 0
var _dust_pos: PackedVector3Array = PackedVector3Array()
var _dust_vel: PackedVector3Array = PackedVector3Array()
var _dust_age: PackedFloat32Array = PackedFloat32Array()
var _dust_life: PackedFloat32Array = PackedFloat32Array()
var _dust_size: PackedFloat32Array = PackedFloat32Array()
var _dust_seed: PackedFloat32Array = PackedFloat32Array()

var _shard_mm: MultiMesh
var _shard_cursor: int = 0
var _shard_active_count: int = 0
var _shard_pos: PackedVector3Array = PackedVector3Array()
var _shard_vel: PackedVector3Array = PackedVector3Array()
var _shard_age: PackedFloat32Array = PackedFloat32Array()
var _shard_life: PackedFloat32Array = PackedFloat32Array()
var _shard_size: PackedFloat32Array = PackedFloat32Array()
var _shard_seed: PackedFloat32Array = PackedFloat32Array()

# --- Damageable starbursts & shock rings MultiMesh pools ---
var _star_mm: MultiMesh
var _star_cursor: int = 0
var _star_active_count: int = 0
var _star_pos: PackedVector3Array = PackedVector3Array()
var _star_age: PackedFloat32Array = PackedFloat32Array()
var _star_life: PackedFloat32Array = PackedFloat32Array()
var _star_size: PackedFloat32Array = PackedFloat32Array()
var _star_seed: PackedFloat32Array = PackedFloat32Array()

var _ring_mm: MultiMesh
var _ring_cursor: int = 0
var _ring_active_count: int = 0
var _ring_age: PackedFloat32Array = PackedFloat32Array()
var _ring_life: PackedFloat32Array = PackedFloat32Array()
var _ring_seed: PackedFloat32Array = PackedFloat32Array()

# --- World comic bullet hole decals MultiMesh pool ---
var _decal_mm: MultiMesh
var _decal_cursor: int = 0
var _decal_active_count: int = 0
var _decal_age: PackedFloat32Array = PackedFloat32Array()
var _decal_life: PackedFloat32Array = PackedFloat32Array()
var _decal_seed: PackedFloat32Array = PackedFloat32Array()

# --- Damageable hit light pool ---
var _hit_lights: Array[OmniLight3D] = []
var _hit_light_age: PackedFloat32Array = PackedFloat32Array()
var _hit_light_life: PackedFloat32Array = PackedFloat32Array()
var _hit_light_peak: PackedFloat32Array = PackedFloat32Array()
var _hit_light_cursor: int = 0
var _hit_light_active_count: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 0x414E4F4D
	_build_muzzle_rig()
	_build_pools()
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.hit_landed.connect(_on_hit_landed)
	set_process(false)
	_connect_level_reset()


func _exit_tree() -> void:
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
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
	var any_active: bool = false
	if _muzzle_active:
		_step_muzzle(delta)
		any_active = any_active or _muzzle_active
	if _tracer_active_count > 0:
		_step_tracers(delta)
		any_active = any_active or _tracer_active_count > 0
	if _world_flash_active_count > 0:
		_step_world_flashes(delta)
		any_active = any_active or _world_flash_active_count > 0
	if _spark_active_count > 0:
		_step_sparks(delta)
		any_active = any_active or _spark_active_count > 0
	if _dust_active_count > 0:
		_step_dust(delta)
		any_active = any_active or _dust_active_count > 0
	if _shard_active_count > 0:
		_step_shards(delta)
		any_active = any_active or _shard_active_count > 0
	if _star_active_count > 0:
		_step_starbursts(delta)
		any_active = any_active or _star_active_count > 0
	if _ring_active_count > 0:
		_step_rings(delta)
		any_active = any_active or _ring_active_count > 0
	if _decal_active_count > 0:
		_step_decals(delta)
		any_active = any_active or _decal_active_count > 0
	if _hit_light_active_count > 0:
		_step_hit_lights(delta)
		any_active = any_active or _hit_light_active_count > 0

	if not any_active:
		set_process(false)


## Explicitly binds a gun `Muzzle` marker (otherwise resolved once from the active scene).
func set_muzzle(marker: Node3D) -> void:
	muzzle_node = marker
	_cached_muzzle = marker
	_muzzle_searched = true


## Clears all active pooled effects immediately without freeing any pooled resources.
func clear_all() -> void:
	_muzzle_active = false
	_muzzle_rig.visible = false
	_muzzle_light.visible = false
	_muzzle_light.light_energy = 0.0
	_reset_pool(_tracer_mm, _tracer_life, tracer_pool_size)
	_tracer_active_count = 0
	_reset_pool(_world_flash_mm, _world_flash_life, world_flash_pool_size)
	_world_flash_active_count = 0
	_reset_pool(_spark_mm, _spark_life, spark_pool_size)
	_spark_active_count = 0
	_reset_pool(_dust_mm, _dust_life, dust_pool_size)
	_dust_active_count = 0
	_reset_pool(_shard_mm, _shard_life, shard_pool_size)
	_shard_active_count = 0
	_reset_pool(_star_mm, _star_life, starburst_pool_size)
	_star_active_count = 0
	_reset_pool(_ring_mm, _ring_life, ring_pool_size)
	_ring_active_count = 0
	_reset_pool(_decal_mm, _decal_life, decal_pool_size)
	_decal_active_count = 0
	for i: int in range(hit_light_pool_size):
		_hit_light_life[i] = 0.0
		_hit_lights[i].visible = false
		_hit_lights[i].light_energy = 0.0
	_hit_light_active_count = 0
	set_process(false)


func is_muzzle_flash_active() -> bool:
	return _muzzle_active


func get_last_muzzle_mode() -> StringName:
	return _last_muzzle_mode


func get_last_muzzle_scale() -> Vector3:
	return _last_muzzle_scale


func get_active_tracer_count() -> int:
	return _tracer_active_count


func get_active_decal_count() -> int:
	return _decal_active_count


func get_active_world_particle_count() -> int:
	return _world_flash_active_count + _spark_active_count + _dust_active_count


func get_active_damageable_burst_count() -> int:
	return _star_active_count + _ring_active_count + _shard_active_count


func get_total_pool_capacity() -> int:
	return tracer_pool_size + world_flash_pool_size + spark_pool_size + dust_pool_size \
			+ shard_pool_size + starburst_pool_size + ring_pool_size + decal_pool_size \
			+ hit_light_pool_size


# ---------------------------------------------------------------------------
# Initialization (all allocations happen once here)
# ---------------------------------------------------------------------------

func _build_muzzle_rig() -> void:
	_muzzle_rig = Node3D.new()
	_muzzle_rig.name = "MuzzleFlashRig"
	_muzzle_rig.visible = false
	add_child(_muzzle_rig)

	_muzzle_front_mat = ShaderMaterial.new()
	_muzzle_front_mat.shader = SHADER_MUZZLE
	_muzzle_front_mat.set_shader_parameter(&"is_axial", 0.0)

	_muzzle_axial_mat = ShaderMaterial.new()
	_muzzle_axial_mat.shader = SHADER_MUZZLE
	_muzzle_axial_mat.set_shader_parameter(&"is_axial", 1.0)

	var front_quad := QuadMesh.new()
	front_quad.size = Vector2(1.0, 1.0)
	front_quad.material = _muzzle_front_mat

	_muzzle_front_mesh = MeshInstance3D.new()
	_muzzle_front_mesh.name = "FrontStar"
	_muzzle_front_mesh.mesh = front_quad
	_muzzle_front_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_front_mesh.position = Vector3(0.0, 0.0, -0.04)
	_muzzle_rig.add_child(_muzzle_front_mesh)

	var axial_quad: ArrayMesh = _create_axial_quad_mesh()
	axial_quad.surface_set_material(0, _muzzle_axial_mat)

	_muzzle_axial_a = _create_fin_instance("AxialFinA", axial_quad, 0.0)
	_muzzle_axial_b = _create_fin_instance("AxialFinB", axial_quad, PI * 0.5)
	_muzzle_axial_c = _create_fin_instance("AxialFinC", axial_quad, PI * 0.25)
	_muzzle_rig.add_child(_muzzle_axial_a)
	_muzzle_rig.add_child(_muzzle_axial_b)
	_muzzle_rig.add_child(_muzzle_axial_c)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.shadow_enabled = false
	_muzzle_light.light_color = COLOR_FLASH_LIGHT
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 4.5
	_muzzle_light.omni_attenuation = 1.6
	_muzzle_light.visible = false
	_muzzle_rig.add_child(_muzzle_light)


func _create_fin_instance(fin_name: String, mesh: Mesh, roll_rad: float) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = fin_name
	inst.mesh = mesh
	inst.rotation.z = roll_rad
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


func _build_pools() -> void:
	var tracer_mat := ShaderMaterial.new()
	tracer_mat.shader = SHADER_TRACER
	var tracer_mesh: ArrayMesh = _create_crossed_ribbon_mesh()
	tracer_mesh.surface_set_material(0, tracer_mat)
	_tracer_mm = _create_multimesh_pool("Tracers", tracer_mesh, tracer_pool_size, false)
	_tracer_age.resize(tracer_pool_size)
	_tracer_life.resize(tracer_pool_size)
	_tracer_mode_val.resize(tracer_pool_size)
	_tracer_width.resize(tracer_pool_size)
	_tracer_from.resize(tracer_pool_size)
	_tracer_life.fill(0.0)

	var impact_mat := ShaderMaterial.new()
	impact_mat.shader = SHADER_IMPACT

	var crossed_y_mesh: ArrayMesh = _create_crossed_y_mesh()
	crossed_y_mesh.surface_set_material(0, impact_mat)

	var unit_quad := QuadMesh.new()
	unit_quad.size = Vector2(1.0, 1.0)
	unit_quad.material = impact_mat

	_world_flash_mm = _create_multimesh_pool("WorldFlashes", unit_quad, world_flash_pool_size, true)
	_world_flash_pos.resize(world_flash_pool_size)
	_world_flash_age.resize(world_flash_pool_size)
	_world_flash_life.resize(world_flash_pool_size)
	_world_flash_size.resize(world_flash_pool_size)
	_world_flash_seed.resize(world_flash_pool_size)
	_world_flash_life.fill(0.0)

	_spark_mm = _create_multimesh_pool("WorldSparks", crossed_y_mesh, spark_pool_size, true)
	_spark_pos.resize(spark_pool_size)
	_spark_vel.resize(spark_pool_size)
	_spark_age.resize(spark_pool_size)
	_spark_life.resize(spark_pool_size)
	_spark_size.resize(spark_pool_size)
	_spark_seed.resize(spark_pool_size)
	_spark_life.fill(0.0)

	_dust_mm = _create_multimesh_pool("WorldDust", unit_quad, dust_pool_size, true)
	_dust_pos.resize(dust_pool_size)
	_dust_vel.resize(dust_pool_size)
	_dust_age.resize(dust_pool_size)
	_dust_life.resize(dust_pool_size)
	_dust_size.resize(dust_pool_size)
	_dust_seed.resize(dust_pool_size)
	_dust_life.fill(0.0)

	_shard_mm = _create_multimesh_pool("DamageShards", crossed_y_mesh, shard_pool_size, true)
	_shard_pos.resize(shard_pool_size)
	_shard_vel.resize(shard_pool_size)
	_shard_age.resize(shard_pool_size)
	_shard_life.resize(shard_pool_size)
	_shard_size.resize(shard_pool_size)
	_shard_seed.resize(shard_pool_size)
	_shard_life.fill(0.0)

	_star_mm = _create_multimesh_pool("DamageStarbursts", unit_quad, starburst_pool_size, true)
	_star_pos.resize(starburst_pool_size)
	_star_age.resize(starburst_pool_size)
	_star_life.resize(starburst_pool_size)
	_star_size.resize(starburst_pool_size)
	_star_seed.resize(starburst_pool_size)
	_star_life.fill(0.0)

	_ring_mm = _create_multimesh_pool("DamageRings", unit_quad, ring_pool_size, true)
	_ring_age.resize(ring_pool_size)
	_ring_life.resize(ring_pool_size)
	_ring_seed.resize(ring_pool_size)
	_ring_life.fill(0.0)

	var decal_mat := ShaderMaterial.new()
	decal_mat.shader = SHADER_DECAL
	var decal_quad := QuadMesh.new()
	decal_quad.size = Vector2(1.0, 1.0)
	decal_quad.material = decal_mat
	_decal_mm = _create_multimesh_pool("BulletHoles", decal_quad, decal_pool_size, false)
	_decal_age.resize(decal_pool_size)
	_decal_life.resize(decal_pool_size)
	_decal_seed.resize(decal_pool_size)
	_decal_life.fill(0.0)

	_hit_light_age.resize(hit_light_pool_size)
	_hit_light_life.resize(hit_light_pool_size)
	_hit_light_peak.resize(hit_light_pool_size)
	_hit_light_life.fill(0.0)
	for i: int in range(hit_light_pool_size):
		var light := OmniLight3D.new()
		light.name = "HitLight%d" % i
		light.shadow_enabled = false
		light.omni_range = 3.2
		light.omni_attenuation = 1.8
		light.light_energy = 0.0
		light.visible = false
		add_child(light)
		_hit_lights.append(light)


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


func _reset_pool(mm: MultiMesh, life_arr: PackedFloat32Array, capacity: int) -> void:
	life_arr.fill(0.0)
	for i: int in range(capacity):
		mm.set_instance_transform(i, INACTIVE_TRANSFORM)
		mm.set_instance_custom_data(i, INACTIVE_CUSTOM)


## Single quad extending along -Z from z=0 (UV.y=0) to z=-1 (UV.y=1), width x=-0.5..0.5.
func _create_axial_quad_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([
		Vector3(-0.5, 0.0, 0.0),
		Vector3(0.5, 0.0, 0.0),
		Vector3(0.5, 0.0, -1.0),
		Vector3(-0.5, 0.0, 0.0),
		Vector3(0.5, 0.0, -1.0),
		Vector3(-0.5, 0.0, -1.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Two orthogonal quads along -Z from z=0 (UV.y=0) to z=-1 (UV.y=1) for 360-degree tracer visibility.
func _create_crossed_ribbon_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([
		# Horizontal ribbon (XZ)
		Vector3(-0.5, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), Vector3(0.5, 0.0, -1.0),
		Vector3(-0.5, 0.0, 0.0), Vector3(0.5, 0.0, -1.0), Vector3(-0.5, 0.0, -1.0),
		# Vertical ribbon (YZ)
		Vector3(0.0, -0.5, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.5, -1.0),
		Vector3(0.0, -0.5, 0.0), Vector3(0.0, 0.5, -1.0), Vector3(0.0, -0.5, -1.0),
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


## Two orthogonal quads along +Y from y=-0.5 (UV.y=0) to y=+0.5 (UV.y=1) for velocity-aligned sparks/shards.
func _create_crossed_y_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([
		# XY plane
		Vector3(-0.5, -0.5, 0.0), Vector3(0.5, -0.5, 0.0), Vector3(0.5, 0.5, 0.0),
		Vector3(-0.5, -0.5, 0.0), Vector3(0.5, 0.5, 0.0), Vector3(-0.5, 0.5, 0.0),
		# ZY plane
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
# Event handlers (zero heap allocations)
# ---------------------------------------------------------------------------

func _on_weapon_fired(mode: StringName, origin: Vector3, direction: Vector3) -> void:
	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD

	var muzzle_xf: Transform3D = _resolve_muzzle_transform(origin, dir)
	var muzzle_pos: Vector3 = muzzle_xf.origin
	var phys_frame: int = Engine.get_physics_frames()

	# Coalesce multiple same-frame weapon_fired calls (e.g., volley pellets) into 1 wide muzzle flash.
	if phys_frame != _last_flash_frame or mode != _last_muzzle_mode:
		_trigger_muzzle_flash(mode, muzzle_xf)
		_last_flash_frame = phys_frame

	var reach: float = Tune.data.weapon_range_m if Tune.data != null else 200.0
	var fallback_end: Vector3 = origin + dir * reach
	var tracer_idx: int = _spawn_tracer(mode, muzzle_pos, fallback_end)

	_shot_frame = phys_frame
	_shot_mode = mode
	_shot_muzzle_pos = muzzle_pos
	_last_tracer_idx = tracer_idx
	_shot_hits_claimed = 0
	set_process(true)


func _on_hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	var hit_normal: Vector3 = normal.normalized()
	if hit_normal.length_squared() < 0.001:
		hit_normal = Vector3.UP

	# Clamp the tracer spawned on this frame to the exact impact point (no extra raycast).
	if _shot_frame == Engine.get_physics_frames():
		if _shot_hits_claimed == 0 and _last_tracer_idx >= 0:
			_update_tracer_endpoint(_last_tracer_idx, point)
		else:
			# Additional pellets in the same frame (volley gun) each get their own tracer from Muzzle.
			_spawn_tracer(_shot_mode, _shot_muzzle_pos, point)
		_shot_hits_claimed += 1

	var is_damageable: bool = _is_damageable_target(target, damage, is_weakpoint)
	if is_damageable:
		_spawn_damageable_impact(point, hit_normal, is_weakpoint, is_rage_shot)
	else:
		_spawn_world_impact(point, hit_normal)

	set_process(true)


func _is_damageable_target(target: Node, damage: float, is_weakpoint: bool) -> bool:
	if damage > 0.0 or is_weakpoint:
		return true
	if target == null:
		return false
	if target.has_method(&"apply_damage"):
		return true
	var dmg_child: Node = target.get_node_or_null(^"Damageable")
	return dmg_child != null and dmg_child.has_method(&"apply_damage")


# ---------------------------------------------------------------------------
# Muzzle flash
# ---------------------------------------------------------------------------

func _resolve_muzzle_transform(origin: Vector3, direction: Vector3) -> Transform3D:
	if muzzle_node != null and is_instance_valid(muzzle_node) and muzzle_node.is_inside_tree():
		return muzzle_node.global_transform
	# The autoload instance outlives levels: search again once the cached Muzzle was freed.
	if _cached_muzzle != null and not is_instance_valid(_cached_muzzle):
		_cached_muzzle = null
		_muzzle_searched = false
	if not _muzzle_searched:
		_muzzle_searched = true
		var root: Node = get_tree().current_scene if get_tree() != null else null
		if root == null:
			root = get_parent()
		if root != null:
			var found: Node = root.find_child("Muzzle", true, false)
			if found is Node3D:
				_cached_muzzle = found as Node3D
	if _cached_muzzle != null and is_instance_valid(_cached_muzzle) and _cached_muzzle.is_inside_tree():
		return _cached_muzzle.global_transform
	var z_axis: Vector3 = -direction
	var up_ref: Vector3 = Vector3.UP if absf(z_axis.y) < 0.99 else Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(z_axis).normalized()
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	return Transform3D(Basis(x_axis, y_axis, z_axis), origin + direction * fallback_muzzle_forward_m)


func _trigger_muzzle_flash(mode: StringName, muzzle_xf: Transform3D) -> void:
	_last_muzzle_mode = mode
	_muzzle_roll_index = (_muzzle_roll_index + 1) % 16

	var front_scale: float = 0.33
	var axial_width: float = 0.24
	var axial_length: float = 0.48
	var spikes: float = 5.0
	var sharpness: float = 0.64
	var inner_r: float = 0.22
	var flash_life: float = pistol_flash_s
	var light_energy: float = 3.0
	var light_range: float = 5.0
	var mid_col := Color(1.0, 0.72, 0.20)
	var rim_col := Color(0.92, 0.36, 0.12)
	var show_third_fin: bool = false

	match mode:
		MODE_RIFLE:
			# Smaller, crisper, rapid-fire 4-point cross-star with aggressive roll alternation.
			front_scale = 0.21
			axial_width = 0.16
			axial_length = 0.34
			spikes = 4.0
			sharpness = 0.56
			inner_r = 0.18
			flash_life = rifle_flash_s
			light_energy = 2.1
			light_range = 4.0
			mid_col = Color(1.0, 0.64, 0.16)
			rim_col = Color(0.88, 0.30, 0.10)
			show_third_fin = false
		MODE_VOLLEY:
			# Wide, aggressive 8-spike comic shotgun starburst + extra diagonal axial fin.
			front_scale = 0.56
			axial_width = 0.44
			axial_length = 0.66
			spikes = 8.0
			sharpness = 0.78
			inner_r = 0.28
			flash_life = volley_flash_s
			light_energy = 4.8
			light_range = 7.5
			mid_col = Color(1.0, 0.58, 0.14)
			rim_col = Color(0.95, 0.24, 0.08)
			show_third_fin = true
		_:
			# Pistol (default): tight, punchy 5-point comic star + clean forward lance.
			pass

	var jitter: float = _rng.randf_range(0.92, 1.08)
	front_scale *= jitter
	axial_width *= jitter
	axial_length *= _rng.randf_range(0.94, 1.08)

	_muzzle_rig.global_transform = muzzle_xf
	# Rotate around barrel Z each shot so rapid rifle fire never looks static.
	var roll: float = (_muzzle_roll_index * 1.17) + _rng.randf_range(-0.25, 0.25)
	_muzzle_front_mesh.rotation.z = roll
	_muzzle_front_mesh.scale = Vector3(front_scale, front_scale, 1.0)

	var axial_scale := Vector3(axial_width, axial_width, axial_length)
	_muzzle_axial_a.scale = axial_scale
	_muzzle_axial_b.scale = axial_scale
	_muzzle_axial_c.scale = axial_scale
	_muzzle_axial_a.rotation.z = roll
	_muzzle_axial_b.rotation.z = roll + PI * 0.5
	_muzzle_axial_c.rotation.z = roll + PI * 0.25
	_muzzle_axial_c.visible = show_third_fin

	_last_muzzle_scale = Vector3(front_scale, axial_width, axial_length)

	var seed_val: float = _rng.randf_range(0.0, 50.0)
	_muzzle_front_mat.set_shader_parameter(&"spike_count", spikes)
	_muzzle_front_mat.set_shader_parameter(&"spike_sharpness", sharpness)
	_muzzle_front_mat.set_shader_parameter(&"inner_radius", inner_r)
	_muzzle_front_mat.set_shader_parameter(&"mid_color", mid_col)
	_muzzle_front_mat.set_shader_parameter(&"rim_color", rim_col)
	_muzzle_front_mat.set_shader_parameter(&"seed", seed_val)
	_muzzle_front_mat.set_shader_parameter(&"progress", 0.0)

	_muzzle_axial_mat.set_shader_parameter(&"spike_sharpness", sharpness)
	_muzzle_axial_mat.set_shader_parameter(&"mid_color", mid_col)
	_muzzle_axial_mat.set_shader_parameter(&"rim_color", rim_col)
	_muzzle_axial_mat.set_shader_parameter(&"seed", seed_val)
	_muzzle_axial_mat.set_shader_parameter(&"progress", 0.0)

	_muzzle_light.light_energy = light_energy
	_muzzle_light.omni_range = light_range
	_muzzle_light.visible = true
	_muzzle_light_peak = light_energy

	# Sentinel -1.0 guarantees frame 0 renders at full brightness even on a hitch frame.
	_muzzle_age = -1.0
	_muzzle_life = flash_life
	_muzzle_active = true
	_muzzle_rig.visible = true


func _step_muzzle(delta: float) -> void:
	# Keep the flash locked to the moving gun muzzle while active.
	var active_muzzle: Node3D = muzzle_node if (muzzle_node != null and is_instance_valid(muzzle_node) and muzzle_node.is_inside_tree()) else _cached_muzzle
	if active_muzzle != null and is_instance_valid(active_muzzle) and active_muzzle.is_inside_tree():
		_muzzle_rig.global_transform = active_muzzle.global_transform

	if _muzzle_age < 0.0:
		_muzzle_age = 0.0
		_muzzle_front_mat.set_shader_parameter(&"progress", 0.0)
		_muzzle_axial_mat.set_shader_parameter(&"progress", 0.0)
		_muzzle_light.light_energy = _muzzle_light_peak
		return

	_muzzle_age += delta
	if _muzzle_age >= _muzzle_life:
		_muzzle_active = false
		_muzzle_rig.visible = false
		_muzzle_light.visible = false
		_muzzle_light.light_energy = 0.0
		return

	var t: float = clampf(_muzzle_age / _muzzle_life, 0.0, 1.0)
	_muzzle_front_mat.set_shader_parameter(&"progress", t)
	_muzzle_axial_mat.set_shader_parameter(&"progress", t)
	_muzzle_light.light_energy = _muzzle_light_peak * (1.0 - t * t)


# ---------------------------------------------------------------------------
# Ink-edged tracers (pooled MultiMesh)
# ---------------------------------------------------------------------------

func _spawn_tracer(mode: StringName, from: Vector3, to: Vector3) -> int:
	var idx: int = _tracer_cursor
	_tracer_cursor = (_tracer_cursor + 1) % tracer_pool_size

	if _tracer_life[idx] <= 0.0:
		_tracer_active_count += 1

	var width: float = 0.062
	var mode_val: float = 0.0
	var life: float = tracer_lifetime_s
	match mode:
		MODE_RIFLE:
			width = 0.046
			mode_val = 0.5
			life = tracer_lifetime_s * 0.85
		MODE_VOLLEY:
			width = 0.056
			mode_val = 1.0
			life = tracer_lifetime_s * 1.15
		_:
			pass

	_tracer_from[idx] = from
	_tracer_width[idx] = width
	_tracer_mode_val[idx] = mode_val
	_tracer_age[idx] = -1.0
	_tracer_life[idx] = life

	_tracer_mm.set_instance_transform(idx, _make_ribbon_transform(from, to, width))
	_tracer_mm.set_instance_custom_data(idx, Color(0.0, mode_val, 1.0, 1.0))
	return idx


func _update_tracer_endpoint(idx: int, to: Vector3) -> void:
	if idx < 0 or idx >= tracer_pool_size or _tracer_life[idx] <= 0.0:
		return
	var from: Vector3 = _tracer_from[idx]
	_tracer_mm.set_instance_transform(idx, _make_ribbon_transform(from, to, _tracer_width[idx]))


func _step_tracers(delta: float) -> void:
	for i: int in range(tracer_pool_size):
		var life: float = _tracer_life[i]
		if life <= 0.0:
			continue
		if _tracer_age[i] < 0.0:
			_tracer_age[i] = 0.0
			_tracer_mm.set_instance_custom_data(i, Color(0.0, _tracer_mode_val[i], 1.0, 1.0))
			continue
		var age: float = _tracer_age[i] + delta
		if age >= life:
			_tracer_life[i] = 0.0
			_tracer_active_count -= 1
			_tracer_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_tracer_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_tracer_age[i] = age
			var t: float = age / life
			_tracer_mm.set_instance_custom_data(i, Color(t, _tracer_mode_val[i], 1.0, 1.0))


# ---------------------------------------------------------------------------
# World impacts: spark needles + angular dust chips + comic bullet hole decal
# ---------------------------------------------------------------------------

func _spawn_world_impact(point: Vector3, normal: Vector3) -> void:
	var spawn_origin: Vector3 = point + normal * 0.03

	# 1. Brief 2-frame warm gold comic hit flash at the contact point.
	_spawn_world_flash(point + normal * 0.04, _rng.randf_range(0.20, 0.25), world_flash_lifetime_s)

	# 2. Bold ink-edged spark needles spraying cleanly off the surface.
	var spark_count: int = 4 if low_quality else 8
	for _i: int in range(spark_count):
		var dir: Vector3 = _random_hemisphere_dir(normal, 0.92)
		var speed: float = _rng.randf_range(5.4, 11.8)
		_spawn_spark(spawn_origin, dir * speed, _rng.randf_range(0.11, 0.16), spark_lifetime_s * _rng.randf_range(0.8, 1.2))

	# 3. 3 angular comic dust/debris chips popping off the impact site.
	for _j: int in range(3):
		var dir: Vector3 = _random_hemisphere_dir(normal, 0.78)
		var speed: float = _rng.randf_range(1.6, 3.2)
		_spawn_dust(spawn_origin + dir * 0.14, dir * speed, _rng.randf_range(0.11, 0.17), dust_lifetime_s * _rng.randf_range(0.8, 1.2))

	# 4. Comic bullet-hole crater decal stamped onto the world surface.
	_spawn_decal(point, normal)


func _spawn_world_flash(pos: Vector3, size: float, life: float) -> void:
	var idx: int = _world_flash_cursor
	_world_flash_cursor = (_world_flash_cursor + 1) % world_flash_pool_size
	if _world_flash_life[idx] <= 0.0:
		_world_flash_active_count += 1
	var seed_ang: float = _rng.randf_range(0.0, TAU)
	_world_flash_pos[idx] = pos
	_world_flash_age[idx] = -1.0
	_world_flash_life[idx] = life
	_world_flash_size[idx] = size
	_world_flash_seed[idx] = seed_ang
	_world_flash_mm.set_instance_color(idx, COLOR_SPARK)
	_world_flash_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(size, size, size)), pos))
	_world_flash_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_STARBURST, seed_ang, 1.0))


func _spawn_spark(pos: Vector3, vel: Vector3, size: float, life: float) -> void:
	var idx: int = _spark_cursor
	_spark_cursor = (_spark_cursor + 1) % spark_pool_size
	if _spark_life[idx] <= 0.0:
		_spark_active_count += 1
	_spark_pos[idx] = pos
	_spark_vel[idx] = vel
	_spark_age[idx] = -1.0
	_spark_life[idx] = life
	_spark_size[idx] = size
	_spark_seed[idx] = _rng.randf_range(0.0, TAU)
	_spark_mm.set_instance_color(idx, COLOR_SPARK)
	_spark_mm.set_instance_transform(idx, _make_velocity_transform(pos, vel, size, size * 3.6))
	_spark_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_SPARK, _spark_seed[idx], 1.0))


func _spawn_dust(pos: Vector3, vel: Vector3, size: float, life: float) -> void:
	var idx: int = _dust_cursor
	_dust_cursor = (_dust_cursor + 1) % dust_pool_size
	if _dust_life[idx] <= 0.0:
		_dust_active_count += 1
	_dust_pos[idx] = pos
	_dust_vel[idx] = vel
	_dust_age[idx] = -1.0
	_dust_life[idx] = life
	_dust_size[idx] = size
	_dust_seed[idx] = _rng.randf_range(0.0, TAU)
	_dust_mm.set_instance_color(idx, COLOR_DUST)
	_dust_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(size, size, size)), pos))
	_dust_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_DUST, _dust_seed[idx], 1.0))


func _spawn_decal(point: Vector3, normal: Vector3) -> void:
	var idx: int = _decal_cursor
	_decal_cursor = (_decal_cursor + 1) % decal_pool_size
	if _decal_life[idx] <= 0.0:
		_decal_active_count += 1
	var size: float = _rng.randf_range(0.15, 0.21)
	var seed_ang: float = _rng.randf_range(0.0, TAU)
	_decal_age[idx] = 0.0
	_decal_life[idx] = decal_lifetime_s
	_decal_seed[idx] = seed_ang
	_decal_mm.set_instance_transform(idx, _make_normal_aligned_transform(point + normal * decal_surface_offset_m, normal, size))
	_decal_mm.set_instance_custom_data(idx, Color(1.0, seed_ang, size, 1.0))


func _step_world_flashes(delta: float) -> void:
	for i: int in range(world_flash_pool_size):
		var life: float = _world_flash_life[i]
		if life <= 0.0:
			continue
		if _world_flash_age[i] < 0.0:
			_world_flash_age[i] = 0.0
			_world_flash_mm.set_instance_custom_data(i, Color(0.0, SHAPE_STARBURST, _world_flash_seed[i], 1.0))
			continue
		var age: float = _world_flash_age[i] + delta
		if age >= life:
			_world_flash_life[i] = 0.0
			_world_flash_active_count -= 1
			_world_flash_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_world_flash_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_world_flash_age[i] = age
			var t: float = age / life
			var s: float = _world_flash_size[i] * lerpf(1.0, 0.72, t)
			_world_flash_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), _world_flash_pos[i]))
			_world_flash_mm.set_instance_custom_data(i, Color(t, SHAPE_STARBURST, _world_flash_seed[i], 1.0))


func _step_sparks(delta: float) -> void:
	for i: int in range(spark_pool_size):
		var life: float = _spark_life[i]
		if life <= 0.0:
			continue
		var dt: float = delta
		var age: float
		if _spark_age[i] < 0.0:
			dt = minf(delta, 0.0167)
			age = dt
		else:
			age = _spark_age[i] + dt
		if age >= life:
			_spark_life[i] = 0.0
			_spark_active_count -= 1
			_spark_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_spark_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_spark_age[i] = age
			var vel: Vector3 = _spark_vel[i]
			vel.y -= spark_gravity_mps2 * dt
			vel *= maxf(0.0, 1.0 - 2.2 * dt)
			var pos: Vector3 = _spark_pos[i] + vel * dt
			_spark_vel[i] = vel
			_spark_pos[i] = pos
			var t: float = age / life
			var s: float = _spark_size[i]
			_spark_mm.set_instance_transform(i, _make_velocity_transform(pos, vel, s, s * lerpf(3.6, 1.3, t)))
			_spark_mm.set_instance_custom_data(i, Color(t, SHAPE_SPARK, _spark_seed[i], 1.0))


func _step_dust(delta: float) -> void:
	for i: int in range(dust_pool_size):
		var life: float = _dust_life[i]
		if life <= 0.0:
			continue
		var dt: float = delta
		var age: float
		if _dust_age[i] < 0.0:
			dt = minf(delta, 0.0167)
			age = dt
		else:
			age = _dust_age[i] + dt
		if age >= life:
			_dust_life[i] = 0.0
			_dust_active_count -= 1
			_dust_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_dust_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_dust_age[i] = age
			var vel: Vector3 = _dust_vel[i] * maxf(0.0, 1.0 - 6.0 * dt)
			vel.y += 0.6 * dt
			var pos: Vector3 = _dust_pos[i] + vel * dt
			_dust_vel[i] = vel
			_dust_pos[i] = pos
			var t: float = age / life
			var s: float = _dust_size[i] * lerpf(0.8, 1.45, t)
			_dust_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), pos))
			_dust_mm.set_instance_custom_data(i, Color(t, SHAPE_DUST, _dust_seed[i], 1.0))


func _step_decals(delta: float) -> void:
	var dt: float = minf(delta, 1.0)
	for i: int in range(decal_pool_size):
		var life: float = _decal_life[i]
		if life <= 0.0:
			continue
		var age: float = _decal_age[i] + dt
		if age >= life:
			_decal_life[i] = 0.0
			_decal_active_count -= 1
			_decal_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_decal_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_decal_age[i] = age
			var remaining: float = life - age
			var fade: float = clampf(remaining / 1.0, 0.0, 1.0)
			_decal_mm.set_instance_custom_data(i, Color(fade, _decal_seed[i], 1.0, 1.0))


# ---------------------------------------------------------------------------
# Damageable impacts: meatier comic starburst + shock ring + chunky shards + hit light
# ---------------------------------------------------------------------------

func _spawn_damageable_impact(point: Vector3, normal: Vector3, is_weakpoint: bool, is_rage_shot: bool) -> void:
	var accent: Color = COLOR_HIT_BODY
	var scale_mult: float = 1.0
	if is_rage_shot:
		accent = COLOR_HIT_RAGE
		scale_mult = 1.45
	elif is_weakpoint:
		accent = COLOR_HIT_WEAKPOINT
		scale_mult = 1.32

	var burst_pos: Vector3 = point + normal * 0.07

	# 1. Bold comic starburst (reads cleanly at 5 m and 20 m).
	_spawn_starburst(burst_pos, 0.52 * scale_mult, starburst_lifetime_s, accent)

	# 2. Expanding ink-edged comic shock-ring framing the starburst along the hit normal.
	_spawn_ring(point + normal * 0.05, normal, 0.96 * scale_mult, ring_lifetime_s, accent)

	# 3. Meaty chunky shards spraying outward from the impact.
	var shard_count: int = 4 if low_quality else 9
	for _i: int in range(shard_count):
		var dir: Vector3 = _random_hemisphere_dir(normal, 0.92)
		var speed: float = _rng.randf_range(4.0, 9.0) * scale_mult
		_spawn_shard(
			burst_pos,
			dir * speed,
			_rng.randf_range(0.14, 0.22) * scale_mult,
			shard_lifetime_s * _rng.randf_range(0.8, 1.15),
			accent,
		)

	# 4. Brief warm impact light flash.
	if not low_quality:
		_spawn_hit_light(burst_pos, accent, 2.6 * scale_mult, 0.055)


func _spawn_starburst(pos: Vector3, size: float, life: float, accent: Color) -> void:
	var idx: int = _star_cursor
	_star_cursor = (_star_cursor + 1) % starburst_pool_size
	if _star_life[idx] <= 0.0:
		_star_active_count += 1
	var seed_ang: float = _rng.randf_range(0.0, TAU)
	_star_pos[idx] = pos
	_star_age[idx] = -1.0
	_star_life[idx] = life
	_star_size[idx] = size
	_star_seed[idx] = seed_ang
	_star_mm.set_instance_color(idx, accent)
	_star_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(size, size, size)), pos))
	_star_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_STARBURST, seed_ang, 1.0))


func _spawn_ring(pos: Vector3, normal: Vector3, size: float, life: float, accent: Color) -> void:
	var idx: int = _ring_cursor
	_ring_cursor = (_ring_cursor + 1) % ring_pool_size
	if _ring_life[idx] <= 0.0:
		_ring_active_count += 1
	var seed_ang: float = _rng.randf_range(0.0, TAU)
	_ring_age[idx] = -1.0
	_ring_life[idx] = life
	_ring_seed[idx] = seed_ang
	_ring_mm.set_instance_color(idx, accent)
	_ring_mm.set_instance_transform(idx, _make_normal_aligned_transform(pos, normal, size))
	_ring_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_RING, seed_ang, 1.0))


func _spawn_shard(pos: Vector3, vel: Vector3, size: float, life: float, accent: Color) -> void:
	var idx: int = _shard_cursor
	_shard_cursor = (_shard_cursor + 1) % shard_pool_size
	if _shard_life[idx] <= 0.0:
		_shard_active_count += 1
	_shard_pos[idx] = pos
	_shard_vel[idx] = vel
	_shard_age[idx] = -1.0
	_shard_life[idx] = life
	_shard_size[idx] = size
	_shard_seed[idx] = _rng.randf_range(0.0, TAU)
	_shard_mm.set_instance_color(idx, accent)
	_shard_mm.set_instance_transform(idx, _make_velocity_transform(pos, vel, size, size * 2.2))
	_shard_mm.set_instance_custom_data(idx, Color(0.0, SHAPE_SHARD, _shard_seed[idx], 1.0))


func _spawn_hit_light(pos: Vector3, color: Color, peak_energy: float, life: float) -> void:
	var idx: int = _hit_light_cursor
	_hit_light_cursor = (_hit_light_cursor + 1) % hit_light_pool_size
	if _hit_light_life[idx] <= 0.0:
		_hit_light_active_count += 1
	_hit_light_age[idx] = -1.0
	_hit_light_life[idx] = life
	_hit_light_peak[idx] = peak_energy
	var light: OmniLight3D = _hit_lights[idx]
	light.global_position = pos
	light.light_color = color
	light.light_energy = peak_energy
	light.visible = true


func _step_starbursts(delta: float) -> void:
	for i: int in range(starburst_pool_size):
		var life: float = _star_life[i]
		if life <= 0.0:
			continue
		if _star_age[i] < 0.0:
			_star_age[i] = 0.0
			_star_mm.set_instance_custom_data(i, Color(0.0, SHAPE_STARBURST, _star_seed[i], 1.0))
			continue
		var age: float = _star_age[i] + delta
		if age >= life:
			_star_life[i] = 0.0
			_star_active_count -= 1
			_star_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_star_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_star_age[i] = age
			var t: float = age / life
			var s: float = _star_size[i] * lerpf(1.0, 1.24, t)
			_star_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), _star_pos[i]))
			_star_mm.set_instance_custom_data(i, Color(t, SHAPE_STARBURST, _star_seed[i], 1.0))


func _step_rings(delta: float) -> void:
	for i: int in range(ring_pool_size):
		var life: float = _ring_life[i]
		if life <= 0.0:
			continue
		if _ring_age[i] < 0.0:
			_ring_age[i] = 0.0
			_ring_mm.set_instance_custom_data(i, Color(0.0, SHAPE_RING, _ring_seed[i], 1.0))
			continue
		var age: float = _ring_age[i] + delta
		if age >= life:
			_ring_life[i] = 0.0
			_ring_active_count -= 1
			_ring_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_ring_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_ring_age[i] = age
			var t: float = age / life
			_ring_mm.set_instance_custom_data(i, Color(t, SHAPE_RING, _ring_seed[i], 1.0))


func _step_shards(delta: float) -> void:
	for i: int in range(shard_pool_size):
		var life: float = _shard_life[i]
		if life <= 0.0:
			continue
		var dt: float = delta
		var age: float
		if _shard_age[i] < 0.0:
			dt = minf(delta, 0.0167)
			age = dt
		else:
			age = _shard_age[i] + dt
		if age >= life:
			_shard_life[i] = 0.0
			_shard_active_count -= 1
			_shard_mm.set_instance_transform(i, INACTIVE_TRANSFORM)
			_shard_mm.set_instance_custom_data(i, INACTIVE_CUSTOM)
		else:
			_shard_age[i] = age
			var vel: Vector3 = _shard_vel[i]
			vel.y -= shard_gravity_mps2 * dt
			vel *= maxf(0.0, 1.0 - 4.2 * dt)
			var pos: Vector3 = _shard_pos[i] + vel * dt
			_shard_vel[i] = vel
			_shard_pos[i] = pos
			var t: float = age / life
			var s: float = _shard_size[i]
			_shard_mm.set_instance_transform(i, _make_velocity_transform(pos, vel, s, s * lerpf(2.2, 0.9, t)))
			_shard_mm.set_instance_custom_data(i, Color(t, SHAPE_SHARD, _shard_seed[i], 1.0))


func _step_hit_lights(delta: float) -> void:
	for i: int in range(hit_light_pool_size):
		var life: float = _hit_light_life[i]
		if life <= 0.0:
			continue
		if _hit_light_age[i] < 0.0:
			_hit_light_age[i] = 0.0
			_hit_lights[i].light_energy = _hit_light_peak[i]
			continue
		var age: float = _hit_light_age[i] + delta
		var light: OmniLight3D = _hit_lights[i]
		if age >= life:
			_hit_light_life[i] = 0.0
			_hit_light_active_count -= 1
			light.visible = false
			light.light_energy = 0.0
		else:
			_hit_light_age[i] = age
			var t: float = age / life
			light.light_energy = _hit_light_peak[i] * (1.0 - t * t)


# ---------------------------------------------------------------------------
# Allocation-free math helpers
# ---------------------------------------------------------------------------

func _make_ribbon_transform(from: Vector3, to: Vector3, width: float) -> Transform3D:
	var delta_vec: Vector3 = to - from
	var dist: float = delta_vec.length()
	if dist < 0.001:
		return INACTIVE_TRANSFORM
	var z_axis: Vector3 = -delta_vec / dist
	var up_ref: Vector3 = Vector3.UP if absf(z_axis.y) < 0.99 else Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(z_axis).normalized()
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	return Transform3D(Basis(x_axis * width, y_axis * width, z_axis * dist), from)


func _make_velocity_transform(pos: Vector3, vel: Vector3, width: float, length: float) -> Transform3D:
	var y_axis: Vector3 = vel.normalized()
	if y_axis.length_squared() < 0.001:
		y_axis = Vector3.UP
	var ref: Vector3 = Vector3.UP if absf(y_axis.y) < 0.99 else Vector3.RIGHT
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	return Transform3D(Basis(x_axis * width, y_axis * length, z_axis * width), pos)


func _make_normal_aligned_transform(pos: Vector3, normal: Vector3, size: float) -> Transform3D:
	var z_axis: Vector3 = normal.normalized()
	var up_ref: Vector3 = Vector3.UP if absf(z_axis.y) < 0.99 else Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(z_axis).normalized()
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	return Transform3D(Basis(x_axis * size, y_axis * size, z_axis * size), pos)


func _random_hemisphere_dir(normal: Vector3, spread: float) -> Vector3:
	var up_ref: Vector3 = Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT
	var tangent: Vector3 = up_ref.cross(normal).normalized()
	var bitangent: Vector3 = normal.cross(tangent).normalized()
	var angle: float = _rng.randf_range(0.0, TAU)
	var radial: float = _rng.randf_range(0.15, spread)
	return (normal + (tangent * cos(angle) + bitangent * sin(angle)) * radial).normalized()
