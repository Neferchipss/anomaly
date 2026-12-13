class_name ExplosionVfx
extends Node3D
## Pooled comic-book explosion controller (Hi-Fi RUSH / Borderlands 3 / FMF2 style).
##
## Driven strictly by `Events.explosion(origin, radius, force, source)` (#5).
## Each pooled blast layers:
##   1. Frame-0 jagged comic starburst flash (`MultiMeshInstance3D`)
##   2. Multi-lobe 3D ink-outlined billowing fireball with 45-deg halftone dissolve (`MultiMeshInstance3D`)
##   3. Dual expanding comic shock rings sized to `radius` (`MultiMeshInstance3D`)
##   4. Tumbling 3D ink-outlined debris chunks with gravity + bounce (`MultiMeshInstance3D`)
##   5. Velocity-stretched comic ember/spark needles (`MultiMeshInstance3D`)
##   6. Warm transient `OmniLight3D` flash + 3D spatialized blast SFX (`AudioStreamPlayer3D`)
##
## Zero per-blast node/resource allocations; every visual element completes within <= 0.8 s.

const SHADER_FIREBALL := preload("res://shaders/vfx/spatial_vfx_comic_fireball.gdshader")
const SHADER_FIREBALL_OUTLINE := preload("res://shaders/vfx/spatial_vfx_comic_fireball_outline.gdshader")
const SHADER_SHOCKRING := preload("res://shaders/vfx/spatial_vfx_comic_shockring.gdshader")
const SHADER_STAR := preload("res://shaders/vfx/spatial_vfx_comic_blast_star.gdshader")
const SHADER_DEBRIS := preload("res://shaders/vfx/spatial_vfx_comic_gib.gdshader")
const SHADER_DEBRIS_OUTLINE := preload("res://shaders/vfx/spatial_vfx_comic_gib_outline.gdshader")
const SHADER_EMBER := preload("res://shaders/vfx/spatial_vfx_impact_burst.gdshader")
const SatchelBlastSynthScript := preload("res://audio/sfx/satchel_blast_synth.gd")

const MoveSfx := preload("res://audio/sfx/move_sfx.gd")
const BLAST_ID := &"sfx_satchel_blast"
const BLAST_WAV_PATH := "res://audio/sfx/satchel_blast.wav"
const MAX_VISUAL_DURATION_S := 0.78
const LOBES_PER_BLAST := 9
const LOBES_PER_BLAST_LOW := 5
const RINGS_PER_BLAST := 2
const MAX_DEBRIS_PER_BLAST := 16
const MAX_EMBERS_PER_BLAST := 24
const SHAPE_EMBER_SPARK := 0.0

const WORLD_CULL_AABB := AABB(Vector3(-250.0, -100.0, -250.0), Vector3(500.0, 200.0, 500.0))
const INACTIVE_TRANSFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))
const INACTIVE_CUSTOM := Color(0.0, 0.0, 0.0, 0.0)

const COLOR_BLAST_LIGHT := Color(1.0, 0.59, 0.20, 1.0)
const COLOR_SOOT_SHADOW := Color(0.16, 0.13, 0.14, 1.0)
const COLOR_EMBER_HOT := Color(1.0, 0.76, 0.22, 1.0)
const COLOR_EMBER_ORANGE := Color(0.98, 0.42, 0.12, 1.0)
const COLOR_DEBRIS_PALETTE: Array[Color] = [
	Color(0.68, 0.31, 0.14, 1.0), # rusted orange-steel scrap
	Color(0.82, 0.65, 0.44, 1.0), # dusty wasteland concrete/ochre
	Color(0.24, 0.21, 0.23, 1.0), # charred iron plate
	Color(0.95, 0.38, 0.12, 1.0), # glowing hot slag chunk
]

@export_group("Quality")
## Reduces fireball lobe, debris, and ember counts and disables dynamic blast lights on low-end GPUs.
@export var low_quality: bool = false

# --- Pooled blast slots ---
var _pool_size: int = 8
var _slot_cursor: int = 0
var _active_slot_count: int = 0
var _slot_active: PackedByteArray = PackedByteArray()
var _slot_origin: PackedVector3Array = PackedVector3Array()
var _slot_radius: PackedFloat32Array = PackedFloat32Array()
var _slot_age: PackedFloat32Array = PackedFloat32Array()
var _slot_duration: PackedFloat32Array = PackedFloat32Array()
var _slot_flash_life: PackedFloat32Array = PackedFloat32Array()
var _slot_ring_life: PackedFloat32Array = PackedFloat32Array()
var _slot_light_life: PackedFloat32Array = PackedFloat32Array()
var _slot_light_peak: PackedFloat32Array = PackedFloat32Array()
var _slot_star_seed: PackedFloat32Array = PackedFloat32Array()
var _slot_lobe_count: PackedInt32Array = PackedInt32Array()
var _slot_debris_count: PackedInt32Array = PackedInt32Array()
var _slot_ember_count: PackedInt32Array = PackedInt32Array()
var _slot_floor_y: PackedFloat32Array = PackedFloat32Array()

# --- Starburst flash pool (1 per slot) ---
var _star_mm: MultiMesh

# --- Multi-lobe 3D ink-outlined fireball pool (LOBES_PER_BLAST per slot) ---
var _fireball_mm: MultiMesh
var _lobe_dir: PackedVector3Array = PackedVector3Array()
var _lobe_start_dist: PackedFloat32Array = PackedFloat32Array()
var _lobe_end_dist: PackedFloat32Array = PackedFloat32Array()
var _lobe_rise: PackedFloat32Array = PackedFloat32Array()
var _lobe_scale: PackedFloat32Array = PackedFloat32Array()
var _lobe_heat_bias: PackedFloat32Array = PackedFloat32Array()
var _lobe_seed: PackedFloat32Array = PackedFloat32Array()
var _lobe_rot: Array[Basis] = []

# --- Dual comic shock ring pool (RINGS_PER_BLAST per slot) ---
var _ring_mm: MultiMesh
var _ring_basis: Array[Basis] = []
var _ring_seed: PackedFloat32Array = PackedFloat32Array()

# --- Chunky 3D ink-outlined debris shards pool (MAX_DEBRIS_PER_BLAST per slot) ---
var _debris_mm: MultiMesh
var _debris_pos: PackedVector3Array = PackedVector3Array()
var _debris_vel: PackedVector3Array = PackedVector3Array()
var _debris_rot: Array[Basis] = []
var _debris_ang_axis: PackedVector3Array = PackedVector3Array()
var _debris_ang_speed: PackedFloat32Array = PackedFloat32Array()
var _debris_scale: PackedFloat32Array = PackedFloat32Array()
var _debris_seed: PackedFloat32Array = PackedFloat32Array()

# --- Velocity-aligned comic ember streaks pool (MAX_EMBERS_PER_BLAST per slot) ---
var _ember_mm: MultiMesh
var _ember_pos: PackedVector3Array = PackedVector3Array()
var _ember_vel: PackedVector3Array = PackedVector3Array()
var _ember_scale: PackedFloat32Array = PackedFloat32Array()
var _ember_life: PackedFloat32Array = PackedFloat32Array()
var _ember_seed: PackedFloat32Array = PackedFloat32Array()

# --- Pooled lights & 3D spatialized audio players ---
var _lights: Array[OmniLight3D] = []
var _audio_players: Array[AudioStreamPlayer3D] = []
var _blast_stream: AudioStream = null

# --- Inspection fields for headless tests ---
var _last_explosion_origin: Vector3 = Vector3.ZERO
var _last_explosion_radius: float = 0.0
var _last_fireball_core_scale: float = 0.0
var _last_shockring_diameter: float = 0.0
var _last_debris_avg_scale: float = 0.0
var _last_audio_played: bool = false
var _last_audio_bus: StringName = &"Master"
var _total_triggered: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 0xB00B241
	_blast_stream = _load_blast_stream()
	_build_pools()
	set_process(false)


## Not `_ready`: `CombatFx` parks this node and adds it back, and `_ready` does not run again (#1821).
func _enter_tree() -> void:
	if not Events.explosion.is_connected(_on_explosion):
		Events.explosion.connect(_on_explosion)
	if not Events.rage_burst.is_connected(_on_rage_burst):
		Events.rage_burst.connect(_on_rage_burst)
	_connect_level_reset()


func _exit_tree() -> void:
	if Events.explosion.is_connected(_on_explosion):
		Events.explosion.disconnect(_on_explosion)
	if Events.rage_burst.is_connected(_on_rage_burst):
		Events.rage_burst.disconnect(_on_rage_burst)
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
	if _active_slot_count <= 0:
		set_process(false)
		return

	var gravity: float = Tune.data.explosion_vfx_debris_gravity_mps2 if Tune.data != null else 22.0
	for s: int in range(_pool_size):
		if _slot_active[s] == 0:
			continue
		var dt: float = delta
		var age: float
		if _slot_age[s] < 0.0:
			# Hitch-frame guard: frame 0 always renders near t=0 at peak flash brightness.
			dt = minf(delta, 0.0167)
			age = dt
		else:
			age = _slot_age[s] + dt

		var duration: float = _slot_duration[s]
		if age >= duration:
			_deactivate_slot(s)
		else:
			_slot_age[s] = age
			_update_slot_visuals(s, age, dt, gravity)

	if _active_slot_count <= 0:
		set_process(false)


## The voice of blast slot `s`.
func get_audio_player(s: int) -> AudioStreamPlayer3D:
	return _audio_players[s]


## Clears all active pooled explosions immediately without freeing any pre-allocated resources.
func clear_all() -> void:
	for s: int in range(_pool_size):
		_deactivate_slot(s)
		if s < _audio_players.size() and _audio_players[s].playing:
			_audio_players[s].stop()
	_active_slot_count = 0
	_last_audio_played = false
	set_process(false)


func get_pool_size() -> int:
	return _pool_size


func get_active_explosion_count() -> int:
	return _active_slot_count


func get_active_fireball_lobe_count() -> int:
	var total: int = 0
	for s: int in range(_pool_size):
		if _slot_active[s] != 0:
			total += _slot_lobe_count[s]
	return total


func get_active_ring_count() -> int:
	var total: int = 0
	for s: int in range(_pool_size):
		if _slot_active[s] != 0 and _slot_age[s] < _slot_ring_life[s]:
			total += RINGS_PER_BLAST
	return total


func get_active_debris_count() -> int:
	var total: int = 0
	for s: int in range(_pool_size):
		if _slot_active[s] != 0:
			total += _slot_debris_count[s]
	return total


func get_active_ember_count() -> int:
	var total: int = 0
	for s: int in range(_pool_size):
		if _slot_active[s] != 0:
			var base: int = s * MAX_EMBERS_PER_BLAST
			var cnt: int = _slot_ember_count[s]
			for i: int in range(cnt):
				if _slot_age[s] < _ember_life[base + i]:
					total += 1
	return total


func get_last_explosion_origin() -> Vector3:
	return _last_explosion_origin


func get_last_explosion_radius() -> float:
	return _last_explosion_radius


func get_last_fireball_core_scale() -> float:
	return _last_fireball_core_scale


func get_last_shockring_diameter() -> float:
	return _last_shockring_diameter


func get_last_debris_avg_scale() -> float:
	return _last_debris_avg_scale


func get_last_audio_played() -> bool:
	return _last_audio_played


func get_last_audio_bus() -> StringName:
	return _last_audio_bus


func get_total_triggered() -> int:
	return _total_triggered


func get_blast_stream() -> AudioStream:
	return _blast_stream


# ---------------------------------------------------------------------------
# Initialization (all pools allocated once in _ready)
# ---------------------------------------------------------------------------

func _load_blast_stream() -> AudioStream:
	var takes: Array = MoveSfx.takes(BLAST_ID)
	if not takes.is_empty():
		return takes[0]
	if ResourceLoader.exists(BLAST_WAV_PATH):
		var loaded: Resource = load(BLAST_WAV_PATH)
		if loaded is AudioStream:
			return loaded as AudioStream
	return SatchelBlastSynthScript.get_cached_stream()


func _resolve_sfx_bus() -> StringName:
	if AudioServer.get_bus_index(&"SFX") >= 0:
		return &"SFX"
	if AudioServer.get_bus_index(&"sfx") >= 0:
		return &"sfx"
	return &"Master"


func _build_pools() -> void:
	_pool_size = clampi(Tune.data.explosion_vfx_pool_size if Tune.data != null else 8, 2, 32)

	_slot_active.resize(_pool_size)
	_slot_origin.resize(_pool_size)
	_slot_radius.resize(_pool_size)
	_slot_age.resize(_pool_size)
	_slot_duration.resize(_pool_size)
	_slot_flash_life.resize(_pool_size)
	_slot_ring_life.resize(_pool_size)
	_slot_light_life.resize(_pool_size)
	_slot_light_peak.resize(_pool_size)
	_slot_star_seed.resize(_pool_size)
	_slot_lobe_count.resize(_pool_size)
	_slot_debris_count.resize(_pool_size)
	_slot_ember_count.resize(_pool_size)
	_slot_floor_y.resize(_pool_size)
	_slot_active.fill(0)
	_slot_age.fill(0.0)
	_slot_duration.fill(0.0)
	_slot_lobe_count.fill(0)
	_slot_debris_count.fill(0)
	_slot_ember_count.fill(0)

	# 1. Frame-0 comic starburst flash quad pool.
	var star_mat := ShaderMaterial.new()
	star_mat.shader = SHADER_STAR
	var star_quad := QuadMesh.new()
	star_quad.size = Vector2(1.0, 1.0)
	star_quad.material = star_mat
	_star_mm = _create_multimesh_pool("BlastStarbursts", star_quad, _pool_size, false)

	# 2. Multi-lobe 3D ink-outlined billowing fireball pool.
	var fb_outline_mat := ShaderMaterial.new()
	fb_outline_mat.shader = SHADER_FIREBALL_OUTLINE
	var fb_mat := ShaderMaterial.new()
	fb_mat.shader = SHADER_FIREBALL
	fb_mat.next_pass = fb_outline_mat

	var fb_sphere := SphereMesh.new()
	fb_sphere.radius = 0.5
	fb_sphere.height = 1.0
	fb_sphere.radial_segments = 16
	fb_sphere.rings = 10
	fb_sphere.material = fb_mat

	var total_lobes: int = _pool_size * LOBES_PER_BLAST
	_fireball_mm = _create_multimesh_pool("FireballLobes", fb_sphere, total_lobes, false)
	_lobe_dir.resize(total_lobes)
	_lobe_start_dist.resize(total_lobes)
	_lobe_end_dist.resize(total_lobes)
	_lobe_rise.resize(total_lobes)
	_lobe_scale.resize(total_lobes)
	_lobe_heat_bias.resize(total_lobes)
	_lobe_seed.resize(total_lobes)
	_lobe_rot.resize(total_lobes)
	for i: int in range(total_lobes):
		_lobe_rot[i] = Basis.IDENTITY

	# 3. Dual expanding comic shock rings pool.
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = SHADER_SHOCKRING
	var ring_quad := QuadMesh.new()
	ring_quad.size = Vector2(1.0, 1.0)
	ring_quad.material = ring_mat

	var total_rings: int = _pool_size * RINGS_PER_BLAST
	_ring_mm = _create_multimesh_pool("ShockRings", ring_quad, total_rings, false)
	_ring_basis.resize(total_rings)
	_ring_seed.resize(total_rings)
	for i: int in range(total_rings):
		_ring_basis[i] = Basis.IDENTITY

	# 4. Chunky 3D ink-outlined debris shards pool.
	var debris_outline_mat := ShaderMaterial.new()
	debris_outline_mat.shader = SHADER_DEBRIS_OUTLINE
	debris_outline_mat.set_shader_parameter(&"outline_width", 0.025)
	debris_outline_mat.set_shader_parameter(&"distance_scale", 0.0028)

	var debris_mat := ShaderMaterial.new()
	debris_mat.shader = SHADER_DEBRIS
	debris_mat.set_shader_parameter(&"shadow_tint", COLOR_SOOT_SHADOW)
	debris_mat.next_pass = debris_outline_mat

	var debris_mesh: ArrayMesh = _create_debris_chunk_mesh()
	debris_mesh.surface_set_material(0, debris_mat)

	var total_debris: int = _pool_size * MAX_DEBRIS_PER_BLAST
	_debris_mm = _create_multimesh_pool("BlastDebris", debris_mesh, total_debris, true)
	_debris_pos.resize(total_debris)
	_debris_vel.resize(total_debris)
	_debris_rot.resize(total_debris)
	_debris_ang_axis.resize(total_debris)
	_debris_ang_speed.resize(total_debris)
	_debris_scale.resize(total_debris)
	_debris_seed.resize(total_debris)
	for i: int in range(total_debris):
		_debris_rot[i] = Basis.IDENTITY

	# 5. Velocity-stretched comic ember needles pool.
	var ember_mat := ShaderMaterial.new()
	ember_mat.shader = SHADER_EMBER
	var ember_mesh: ArrayMesh = _create_crossed_y_mesh()
	ember_mesh.surface_set_material(0, ember_mat)

	var total_embers: int = _pool_size * MAX_EMBERS_PER_BLAST
	_ember_mm = _create_multimesh_pool("BlastEmbers", ember_mesh, total_embers, true)
	_ember_pos.resize(total_embers)
	_ember_vel.resize(total_embers)
	_ember_scale.resize(total_embers)
	_ember_life.resize(total_embers)
	_ember_seed.resize(total_embers)

	# 6. Pooled OmniLight3D + AudioStreamPlayer3D slots.
	var bus_name: StringName = _resolve_sfx_bus()
	_lights.clear()
	_audio_players.clear()
	for s: int in range(_pool_size):
		var light := OmniLight3D.new()
		light.name = "BlastLight%d" % s
		light.shadow_enabled = false
		light.light_color = COLOR_BLAST_LIGHT
		light.light_energy = 0.0
		light.omni_range = 12.0
		light.omni_attenuation = 1.6
		light.visible = false
		add_child(light)
		_lights.append(light)

		var player := AudioStreamPlayer3D.new()
		player.name = "BlastAudio%d" % s
		player.stream = _blast_stream
		player.bus = bus_name
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.unit_size = 12.0
		player.max_distance = 75.0
		player.max_db = 3.0
		add_child(player)
		_audio_players.append(player)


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


# ---------------------------------------------------------------------------
# Event handler (strictly decoupled via Events.explosion)
# ---------------------------------------------------------------------------

func _on_explosion(origin: Vector3, radius: float, force: float, _source: Node) -> void:
	var safe_radius: float = clampf(radius if radius > 0.0 else 5.0, 0.5, 25.0)
	var slot: int = _acquire_slot()
	_activate_slot(slot, origin, safe_radius, maxf(force, 1.0))
	set_process(true)


## The Rage Burst sends `explosion` and then `rage_burst` from the same spot: it has its own sound
## (`MoveSfx` director), so the satchel blast just started there is cut.
func _on_rage_burst(origin: Vector3, _radius: float) -> void:
	for player: AudioStreamPlayer3D in _audio_players:
		if player.playing and player.global_position.distance_to(origin) < 0.01:
			player.stop()


func _acquire_slot() -> int:
	# Prefer a free inactive slot first so simultaneous explosions never stomp active ones prematurely.
	for offset: int in range(_pool_size):
		var candidate: int = (_slot_cursor + offset) % _pool_size
		if _slot_active[candidate] == 0:
			_slot_cursor = (candidate + 1) % _pool_size
			return candidate
	# Pool full: recycle oldest/cursor slot cleanly.
	var recycled: int = _slot_cursor
	_slot_cursor = (_slot_cursor + 1) % _pool_size
	_deactivate_slot(recycled)
	return recycled


func _activate_slot(s: int, origin: Vector3, radius: float, force: float) -> void:
	var tune_dur: float = Tune.data.explosion_vfx_duration_s if Tune.data != null else 0.72
	var duration: float = clampf(tune_dur, 0.20, MAX_VISUAL_DURATION_S)
	var flash_life: float = clampf(Tune.data.explosion_vfx_flash_s if Tune.data != null else 0.11, 0.03, duration * 0.45)
	var ring_life: float = clampf(Tune.data.explosion_vfx_shockring_s if Tune.data != null else 0.38, 0.10, duration)
	var light_life: float = clampf(Tune.data.explosion_vfx_light_s if Tune.data != null else 0.22, 0.05, duration)
	var base_debris: int = Tune.data.explosion_vfx_debris_count if Tune.data != null else 12
	var base_embers: int = Tune.data.explosion_vfx_ember_count if Tune.data != null else 16

	var lobe_count: int = LOBES_PER_BLAST_LOW if low_quality else LOBES_PER_BLAST
	var debris_count: int = clampi(maxi(3, base_debris / 2) if low_quality else base_debris, 2, MAX_DEBRIS_PER_BLAST)
	var ember_count: int = clampi(maxi(4, base_embers / 2) if low_quality else base_embers, 4, MAX_EMBERS_PER_BLAST)

	_slot_active[s] = 1
	_active_slot_count += 1
	_total_triggered += 1
	_last_explosion_origin = origin
	_last_explosion_radius = radius

	_slot_origin[s] = origin
	_slot_radius[s] = radius
	_slot_age[s] = -1.0
	_slot_duration[s] = duration
	_slot_flash_life[s] = flash_life
	_slot_ring_life[s] = ring_life
	_slot_light_life[s] = light_life
	_slot_star_seed[s] = _rng.randf_range(0.0, TAU)
	_slot_lobe_count[s] = lobe_count
	_slot_debris_count[s] = debris_count
	_slot_ember_count[s] = ember_count
	_slot_floor_y[s] = _estimate_floor_y(origin, radius)

	# 1. Configure starburst flash at frame 0.
	var star_size: float = radius * 1.15
	_star_mm.set_instance_transform(s, Transform3D(Basis.from_scale(Vector3(star_size, star_size, star_size)), origin + Vector3(0.0, radius * 0.14, 0.0)))
	_star_mm.set_instance_custom_data(s, Color(0.0, 0.0, _slot_star_seed[s], 1.0))

	# 2. Configure multi-lobe 3D ink-outlined fireball cluster scaled directly by `radius`.
	var lobe_base: int = s * LOBES_PER_BLAST
	var base_yaw: float = _rng.randf_range(0.0, TAU)
	for i: int in range(LOBES_PER_BLAST):
		var idx: int = lobe_base + i
		if i >= lobe_count:
			_fireball_mm.set_instance_transform(idx, INACTIVE_TRANSFORM)
			_fireball_mm.set_instance_custom_data(idx, INACTIVE_CUSTOM)
			continue
		if i == 0:
			# Central hero incandescent fireball core.
			_lobe_dir[idx] = Vector3.UP
			_lobe_start_dist[idx] = 0.0
			_lobe_end_dist[idx] = 0.0
			_lobe_rise[idx] = radius * 0.24
			_lobe_scale[idx] = radius * 0.66
			_lobe_heat_bias[idx] = 1.0
		elif i <= lobe_count - 2:
			# Radial billowing ring lobes filling the blast envelope.
			var ring_n: int = maxi(1, lobe_count - 2)
			var ang: float = base_yaw + TAU * float(i - 1) / float(ring_n) + _rng.randf_range(-0.22, 0.22)
			var elev: float = _rng.randf_range(0.10, 0.55)
			var dir := Vector3(cos(ang), elev, sin(ang)).normalized()
			_lobe_dir[idx] = dir
			_lobe_start_dist[idx] = radius * _rng.randf_range(0.10, 0.18)
			_lobe_end_dist[idx] = radius * _rng.randf_range(0.42, 0.60)
			_lobe_rise[idx] = radius * _rng.randf_range(0.18, 0.42)
			_lobe_scale[idx] = radius * _rng.randf_range(0.36, 0.50)
			_lobe_heat_bias[idx] = _rng.randf_range(0.32, 0.68)
		else:
			# Rising top comic mushroom/smoke crown lobe (kept tight to core so silhouette stays cohesive).
			var cap_ang: float = _rng.randf_range(0.0, TAU)
			_lobe_dir[idx] = Vector3(cos(cap_ang) * 0.22, 0.97, sin(cap_ang) * 0.22).normalized()
			_lobe_start_dist[idx] = radius * 0.08
			_lobe_end_dist[idx] = radius * 0.32
			_lobe_rise[idx] = radius * _rng.randf_range(0.24, 0.36)
			_lobe_scale[idx] = radius * _rng.randf_range(0.44, 0.54)
			_lobe_heat_bias[idx] = _rng.randf_range(0.16, 0.36)

		_lobe_seed[idx] = _rng.randf_range(0.0, TAU)
		_lobe_rot[idx] = Basis.from_euler(Vector3(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
		))

	# 3. Configure dual expanding comic shock rings sized directly by `radius`.
	var ring_base: int = s * RINGS_PER_BLAST
	var ground_yaw: float = _rng.randf_range(0.0, TAU)
	# Ring 0: horizontal ground shockwave ring (`diameter = 2.12 * radius`).
	var ground_diam: float = radius * 2.12
	_last_fireball_core_scale = _lobe_scale[lobe_base]
	_last_shockring_diameter = ground_diam
	_ring_basis[ring_base] = Basis(Vector3.UP, ground_yaw) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(ground_diam, ground_diam, 1.0))
	_ring_seed[ring_base] = _rng.randf_range(0.0, TAU)
	# Ring 1: tilted kinetic blast ring crossing the fireball in 3D space.
	var tilt_diam: float = radius * 1.62
	_ring_basis[ring_base + 1] = Basis(Vector3.UP, ground_yaw + 0.9) * Basis(Vector3.RIGHT, deg_to_rad(-34.0)) * Basis.from_scale(Vector3(tilt_diam, tilt_diam, 1.0))
	_ring_seed[ring_base + 1] = _rng.randf_range(0.0, TAU)

	# 4. Configure chunky 3D ink-outlined debris shards scaled by `radius`.
	var debris_base: int = s * MAX_DEBRIS_PER_BLAST
	var speed_scale: float = sqrt(radius / 5.0) * clampf(0.85 + force * 0.008, 0.85, 1.35)
	var chunk_size_scale: float = clampf(radius / 5.0, 0.55, 1.85)
	var debris_scale_sum: float = 0.0
	for i: int in range(MAX_DEBRIS_PER_BLAST):
		var idx: int = debris_base + i
		if i >= debris_count:
			_debris_mm.set_instance_transform(idx, INACTIVE_TRANSFORM)
			_debris_mm.set_instance_custom_data(idx, INACTIVE_CUSTOM)
			continue
		var dir: Vector3 = _random_hemisphere_dir(0.24, 0.90)
		var spd: float = _rng.randf_range(6.8, 13.5) * speed_scale
		var vel: Vector3 = dir * spd
		vel.y += _rng.randf_range(3.8, 7.6) * speed_scale
		_debris_pos[idx] = origin + dir * (radius * _rng.randf_range(0.26, 0.48)) + Vector3(0.0, 0.22, 0.0)
		_debris_vel[idx] = vel
		_debris_rot[idx] = Basis.from_euler(Vector3(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
		))
		_debris_ang_axis[idx] = _random_unit_vector()
		_debris_ang_speed[idx] = _rng.randf_range(7.0, 16.5)
		_debris_scale[idx] = _rng.randf_range(0.28, 0.48) * chunk_size_scale
		debris_scale_sum += _debris_scale[idx]
		_debris_seed[idx] = _rng.randf_range(0.0, TAU)
		var col: Color = COLOR_DEBRIS_PALETTE[i % COLOR_DEBRIS_PALETTE.size()]
		_debris_mm.set_instance_color(idx, _to_linear_rgb(col))
	_last_debris_avg_scale = debris_scale_sum / float(maxi(debris_count, 1))

	# 5. Configure high-speed velocity-stretched comic ember needles.
	var ember_base: int = s * MAX_EMBERS_PER_BLAST
	for i: int in range(MAX_EMBERS_PER_BLAST):
		var idx: int = ember_base + i
		if i >= ember_count:
			_ember_mm.set_instance_transform(idx, INACTIVE_TRANSFORM)
			_ember_mm.set_instance_custom_data(idx, INACTIVE_CUSTOM)
			continue
		var dir: Vector3 = _random_hemisphere_dir(0.08, 0.92)
		var spd: float = _rng.randf_range(10.5, 19.5) * speed_scale
		_ember_pos[idx] = origin + dir * (radius * _rng.randf_range(0.28, 0.50)) + Vector3(0.0, 0.18, 0.0)
		_ember_vel[idx] = dir * spd + Vector3(0.0, _rng.randf_range(1.6, 4.8) * speed_scale, 0.0)
		_ember_scale[idx] = _rng.randf_range(0.18, 0.30) * chunk_size_scale
		_ember_life[idx] = duration * _rng.randf_range(0.38, 0.62)
		_ember_seed[idx] = _rng.randf_range(0.0, TAU)
		var ember_col: Color = COLOR_EMBER_HOT if (i % 2 == 0) else COLOR_EMBER_ORANGE
		_ember_mm.set_instance_color(idx, _to_linear_rgb(ember_col))

	# 6. Dynamic blast OmniLight3D (skipped on low_quality).
	var light: OmniLight3D = _lights[s]
	if low_quality:
		light.visible = false
		light.light_energy = 0.0
		_slot_light_peak[s] = 0.0
	else:
		var peak: float = clampf(4.8 + radius * 0.48, 4.5, 9.5)
		_slot_light_peak[s] = peak
		light.global_position = origin + Vector3(0.0, radius * 0.28, 0.0)
		light.omni_range = clampf(radius * 2.6, 5.5, 28.0)
		light.light_energy = peak
		light.visible = true

	# 7. Spatialized 3D layered comic blast SFX.
	var player: AudioStreamPlayer3D = _audio_players[s]
	var bus_name: StringName = _resolve_sfx_bus()
	player.bus = bus_name
	player.global_position = origin
	player.unit_size = clampf(radius * 2.4, 6.0, 22.0)
	player.max_distance = clampf(radius * 15.0, 48.0, 120.0)
	player.volume_db = Tune.data.explosion_sfx_volume_db if Tune.data != null else -1.5
	var radius_pitch: float = lerpf(1.08, 0.88, clampf((radius - 2.0) / 8.0, 0.0, 1.0))
	player.pitch_scale = radius_pitch * MoveSfx.pitch()
	var take: AudioStream = MoveSfx.next(BLAST_ID)
	player.stream = take if take != null else _blast_stream
	if player.stream != null:
		player.play()
		_last_audio_played = true
		_last_audio_bus = bus_name
	else:
		_last_audio_played = false

	# Write initial frame-0 transforms immediately so inspection right after emit sees active visuals.
	_update_slot_visuals(s, 0.0, 0.0, 0.0)


func _update_slot_visuals(s: int, age: float, dt: float, gravity: float) -> void:
	var origin: Vector3 = _slot_origin[s]
	var radius: float = _slot_radius[s]
	var duration: float = _slot_duration[s]
	var t: float = clampf(age / duration, 0.0, 1.0)
	var ease_out_cubic: float = 1.0 - pow(1.0 - t, 3.0)
	var pop_curve: float = 1.0 - pow(1.0 - minf(t / 0.22, 1.0), 3.0)

	# 1. Starburst flash.
	var flash_life: float = _slot_flash_life[s]
	if age < flash_life:
		var tf: float = clampf(age / flash_life, 0.0, 1.0)
		var star_s: float = radius * lerpf(1.05, 1.38, 1.0 - pow(1.0 - tf, 2.0))
		_star_mm.set_instance_transform(s, Transform3D(Basis.from_scale(Vector3(star_s, star_s, star_s)), origin + Vector3(0.0, radius * 0.14, 0.0)))
		_star_mm.set_instance_custom_data(s, Color(tf, 0.0, _slot_star_seed[s], 1.0))
	else:
		_star_mm.set_instance_transform(s, INACTIVE_TRANSFORM)
		_star_mm.set_instance_custom_data(s, INACTIVE_CUSTOM)

	# 2. Multi-lobe 3D ink-outlined fireball.
	var lobe_base: int = s * LOBES_PER_BLAST
	var lobe_count: int = _slot_lobe_count[s]
	var tail_shrink: float = 1.0 - clampf((t - 0.65) / 0.35, 0.0, 1.0) * 0.45
	for i: int in range(lobe_count):
		var idx: int = lobe_base + i
		var dist: float = lerpf(_lobe_start_dist[idx], _lobe_end_dist[idx], ease_out_cubic)
		var pos: Vector3 = origin + _lobe_dir[idx] * dist + Vector3(0.0, _lobe_rise[idx] * ease_out_cubic + radius * 0.10, 0.0)
		var sc: float = _lobe_scale[idx] * lerpf(0.26, 1.0, pop_curve) * tail_shrink
		var xf := Transform3D(_lobe_rot[idx].scaled(Vector3(sc, sc, sc)), pos)
		_fireball_mm.set_instance_transform(idx, xf)
		_fireball_mm.set_instance_custom_data(idx, Color(t, _lobe_heat_bias[idx], _lobe_seed[idx], 1.0))

	# 3. Dual expanding shock rings.
	var ring_base: int = s * RINGS_PER_BLAST
	var ring_life: float = _slot_ring_life[s]
	if age < ring_life:
		var tr0: float = clampf(age / ring_life, 0.0, 1.0)
		var floor_pos := Vector3(origin.x, maxf(origin.y, _slot_floor_y[s]) + 0.10, origin.z)
		_ring_mm.set_instance_transform(ring_base, Transform3D(_ring_basis[ring_base], floor_pos))
		_ring_mm.set_instance_custom_data(ring_base, Color(tr0, 0.0, _ring_seed[ring_base], 1.0))
	else:
		_ring_mm.set_instance_transform(ring_base, INACTIVE_TRANSFORM)
		_ring_mm.set_instance_custom_data(ring_base, INACTIVE_CUSTOM)

	var ring1_life: float = ring_life * 0.58
	if age < ring1_life:
		var tr1: float = clampf(age / ring1_life, 0.0, 1.0)
		_ring_mm.set_instance_transform(ring_base + 1, Transform3D(_ring_basis[ring_base + 1], origin + Vector3(0.0, radius * 0.14, 0.0)))
		_ring_mm.set_instance_custom_data(ring_base + 1, Color(tr1, 1.0, _ring_seed[ring_base + 1], 1.0))
	else:
		_ring_mm.set_instance_transform(ring_base + 1, INACTIVE_TRANSFORM)
		_ring_mm.set_instance_custom_data(ring_base + 1, INACTIVE_CUSTOM)

	# 4. Chunky 3D ink-outlined debris shards with ballistic gravity & ground bounce.
	var debris_base: int = s * MAX_DEBRIS_PER_BLAST
	var debris_count: int = _slot_debris_count[s]
	var floor_y: float = _slot_floor_y[s]
	var debris_fade: float = 1.0 - clampf((t - 0.72) / 0.28, 0.0, 1.0)
	var debris_shrink: float = lerpf(0.35, 1.0, debris_fade)
	for i: int in range(debris_count):
		var idx: int = debris_base + i
		var pos: Vector3 = _debris_pos[idx]
		var vel: Vector3 = _debris_vel[idx]
		if dt > 0.0:
			vel.y -= gravity * dt
			vel *= maxf(0.0, 1.0 - 0.85 * dt)
			pos += vel * dt
			var half_h: float = _debris_scale[idx] * 0.45
			if pos.y < floor_y + half_h:
				pos.y = floor_y + half_h
				if vel.y < -0.6:
					vel.y = -vel.y * 0.36
					vel.x *= 0.72
					vel.z *= 0.72
					_debris_ang_speed[idx] *= 0.72
				else:
					vel.y = 0.0
					vel.x *= maxf(0.0, 1.0 - 5.0 * dt)
					vel.z *= maxf(0.0, 1.0 - 5.0 * dt)
			_debris_pos[idx] = pos
			_debris_vel[idx] = vel
			var spin_step: float = _debris_ang_speed[idx] * dt
			if spin_step > 0.0001:
				_debris_rot[idx] = _debris_rot[idx].rotated(_debris_ang_axis[idx], spin_step).orthonormalized()

		var sc: float = _debris_scale[idx] * debris_shrink
		_debris_mm.set_instance_transform(idx, Transform3D(_debris_rot[idx].scaled(Vector3(sc, sc, sc)), pos))
		_debris_mm.set_instance_custom_data(idx, Color(debris_fade, 0.0, _debris_seed[idx], 1.0))

	# 5. Velocity-stretched comic ember needles.
	var ember_base: int = s * MAX_EMBERS_PER_BLAST
	var ember_count: int = _slot_ember_count[s]
	for i: int in range(ember_count):
		var idx: int = ember_base + i
		var e_life: float = _ember_life[idx]
		if age >= e_life:
			_ember_mm.set_instance_transform(idx, INACTIVE_TRANSFORM)
			_ember_mm.set_instance_custom_data(idx, INACTIVE_CUSTOM)
			continue
		var pos: Vector3 = _ember_pos[idx]
		var vel: Vector3 = _ember_vel[idx]
		if dt > 0.0:
			vel.y -= gravity * 0.65 * dt
			vel *= maxf(0.0, 1.0 - 2.2 * dt)
			pos += vel * dt
			_ember_pos[idx] = pos
			_ember_vel[idx] = vel
		var te: float = clampf(age / e_life, 0.0, 1.0)
		var w: float = _ember_scale[idx]
		var length: float = w * lerpf(5.2, 2.0, te)
		_ember_mm.set_instance_transform(idx, _make_velocity_transform(pos, vel, w, length))
		_ember_mm.set_instance_custom_data(idx, Color(te, SHAPE_EMBER_SPARK, _ember_seed[idx], 1.0))

	# 6. Warm blast light decay.
	var light: OmniLight3D = _lights[s]
	var light_life: float = _slot_light_life[s]
	if not low_quality and age < light_life and _slot_light_peak[s] > 0.0:
		var tl: float = clampf(age / light_life, 0.0, 1.0)
		light.light_energy = _slot_light_peak[s] * pow(1.0 - tl, 2.0)
		light.visible = true
	else:
		light.light_energy = 0.0
		light.visible = false


func _deactivate_slot(s: int) -> void:
	if _slot_active[s] != 0:
		_slot_active[s] = 0
		_active_slot_count = maxi(0, _active_slot_count - 1)
	_slot_age[s] = 0.0
	_slot_duration[s] = 0.0
	_slot_lobe_count[s] = 0
	_slot_debris_count[s] = 0
	_slot_ember_count[s] = 0

	if _star_mm != null:
		_star_mm.set_instance_transform(s, INACTIVE_TRANSFORM)
		_star_mm.set_instance_custom_data(s, INACTIVE_CUSTOM)

	if _fireball_mm != null:
		var lobe_base: int = s * LOBES_PER_BLAST
		for i: int in range(LOBES_PER_BLAST):
			_fireball_mm.set_instance_transform(lobe_base + i, INACTIVE_TRANSFORM)
			_fireball_mm.set_instance_custom_data(lobe_base + i, INACTIVE_CUSTOM)

	if _ring_mm != null:
		var ring_base: int = s * RINGS_PER_BLAST
		for i: int in range(RINGS_PER_BLAST):
			_ring_mm.set_instance_transform(ring_base + i, INACTIVE_TRANSFORM)
			_ring_mm.set_instance_custom_data(ring_base + i, INACTIVE_CUSTOM)

	if _debris_mm != null:
		var debris_base: int = s * MAX_DEBRIS_PER_BLAST
		for i: int in range(MAX_DEBRIS_PER_BLAST):
			_debris_mm.set_instance_transform(debris_base + i, INACTIVE_TRANSFORM)
			_debris_mm.set_instance_custom_data(debris_base + i, INACTIVE_CUSTOM)

	if _ember_mm != null:
		var ember_base: int = s * MAX_EMBERS_PER_BLAST
		for i: int in range(MAX_EMBERS_PER_BLAST):
			_ember_mm.set_instance_transform(ember_base + i, INACTIVE_TRANSFORM)
			_ember_mm.set_instance_custom_data(ember_base + i, INACTIVE_CUSTOM)

	if s < _lights.size():
		_lights[s].light_energy = 0.0
		_lights[s].visible = false


func _estimate_floor_y(origin: Vector3, radius: float) -> float:
	if is_inside_tree() and get_world_3d() != null:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		if space != null:
			var from_pt: Vector3 = origin + Vector3(0.0, 0.35, 0.0)
			var to_pt: Vector3 = origin + Vector3.DOWN * maxf(radius * 1.5, 4.0)
			var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt)
			var hit: Dictionary = space.intersect_ray(query)
			if not hit.is_empty():
				return (hit["position"] as Vector3).y
	return minf(origin.y, 0.0)


# ---------------------------------------------------------------------------
# Procedural meshes & math helpers (allocated once)
# ---------------------------------------------------------------------------

## Chunky angular scrap/slag octa-prism mesh with smooth outward normals for crack-free ink outlines.
func _create_debris_chunk_mesh() -> ArrayMesh:
	var raw_pts: Array[Vector3] = [
		Vector3(0.0, 0.62, 0.05),
		Vector3(0.68, 0.14, 0.36),
		Vector3(-0.18, 0.22, 0.72),
		Vector3(-0.66, 0.08, 0.12),
		Vector3(-0.34, 0.18, -0.64),
		Vector3(0.48, 0.10, -0.52),
		Vector3(0.06, -0.58, -0.08),
	]
	var tris: Array[Vector3i] = [
		Vector3i(0, 2, 1), Vector3i(0, 3, 2), Vector3i(0, 4, 3), Vector3i(0, 5, 4), Vector3i(0, 1, 5),
		Vector3i(6, 1, 2), Vector3i(6, 2, 3), Vector3i(6, 3, 4), Vector3i(6, 4, 5), Vector3i(6, 5, 1),
	]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for tri: Vector3i in tris:
		var v0: Vector3 = raw_pts[tri.x]
		var v1: Vector3 = raw_pts[tri.y]
		var v2: Vector3 = raw_pts[tri.z]
		# Enforce Godot front-face clockwise outward winding: (v2 - v0) x (v1 - v0) aligns with outward centroid.
		var outward: Vector3 = v0 + v1 + v2
		if (v2 - v0).cross(v1 - v0).dot(outward) < 0.0:
			var tmp: Vector3 = v1
			v1 = v2
			v2 = tmp
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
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


## Two orthogonal quads along +Y from y=-0.5 to +0.5 for velocity-aligned comic ember needles.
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


func _random_hemisphere_dir(min_y: float, max_y: float) -> Vector3:
	var y: float = _rng.randf_range(min_y, max_y)
	var r: float = sqrt(maxf(0.0, 1.0 - y * y))
	var ang: float = _rng.randf_range(0.0, TAU)
	return Vector3(cos(ang) * r, y, sin(ang) * r).normalized()


func _random_unit_vector() -> Vector3:
	var z: float = _rng.randf_range(-1.0, 1.0)
	var r: float = sqrt(maxf(0.0, 1.0 - z * z))
	var ang: float = _rng.randf_range(0.0, TAU)
	return Vector3(cos(ang) * r, sin(ang) * r, z).normalized()


static func _make_velocity_transform(pos: Vector3, vel: Vector3, width: float, length: float) -> Transform3D:
	var y_axis: Vector3 = vel.normalized() if vel.length_squared() > 0.0001 else Vector3.UP
	var ref: Vector3 = Vector3.FORWARD if absf(y_axis.z) < 0.9 else Vector3.RIGHT
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	return Transform3D(Basis(x_axis * width, y_axis * length, z_axis * width), pos)


## Converts sRGB RGB channels to linear while preserving linear alpha (Godot 4.6 MultiMesh COLOR quirk).
static func _to_linear_rgb(col: Color) -> Color:
	var lin: Color = col.srgb_to_linear()
	return Color(lin.r, lin.g, lin.b, col.a)
