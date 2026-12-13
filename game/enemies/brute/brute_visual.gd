class_name BruteVisual
extends Node3D
## The Brute (D-001 heavy gunner) wears the art lane's `brute.glb` (#396, optimised to <= 8k tris in #848)
## under `VisualRoot`, loaded through `glb_loader.gd` like the Jackal Claw (#341). Faces -Z. Rigid parts:
## `body` > `leg_*`, `rear_tank`, `rear_tank_burst`; `torso` > `head`, `gatling_arm` > `gatling_barrel`,
## `feed_drum`, `feed_drum_stump`. The feed drum and rear tank are the amber weakpoints; the stump and the
## burst tank are their broken versions (hidden until they break).
##
## Spin-up is white-hot (`#fff4e0` glow + light), never cyan: it cannot be parried.

const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const GLB_PATH := "res://art/enemies/brute/brute.glb"
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const PART_NAMES: Array[String] = [
	"body", "torso", "head", "leg_fl", "leg_fr", "leg_rl", "leg_rr", "gatling_arm", "gatling_barrel",
	"feed_drum", "feed_drum_stump", "rear_tank", "rear_tank_burst",
]
## Only these parts get the ink hull (each hull is one more draw; enemy draw budget, #1235). Legs and the broken
## variants go without; the hull still reads the silhouette at 20 m. `torso` includes `body` and `head`.
const INKED_PARTS: Array[String] = ["torso", "gatling_arm", "gatling_barrel", "feed_drum", "rear_tank"]
## These never move against each other, so at load their meshes are joined into `torso`'s (one draw, one hull).
const MERGED_INTO_TORSO: Array[String] = ["body", "head"]
const AMBER_MATERIAL_NAME := "brute_amber"
const OUTLINE_GROW_M := 0.025
const GLOW_IDLE := 0.06
const GLOW_FLASH := 1.1

const INK_COLOR := Color("#141012")
const STEEL := Color("#7c7f84")
const AMBER := Color("#ffb21f")
const AMBER_EMISSION := Color("#ff7b00")
const WHITE_HOT := Color("#fff4e0")

const DEATH_TOPPLE_DEG := 18.0
const DEATH_TOPPLE_S := 0.7
## The fade ends this long before the Brute is freed, so the last frames show nothing.
const DEATH_FADE_MARGIN_S := 0.1
## Fallbacks (the real values are read off the model in `_build_rig`).
const DRUM_POS := Vector3(-0.59, 2.8, -0.57)
const MUZZLE_POS := Vector3(-0.1, 1.85, -2.7)
const TANK_POS := Vector3(-0.09, 1.93, 0.2)
## Pivot of the gatling arm in the glb; `Brute` offsets its parry tell from it.
const ARM_PIVOT := Vector3(0.522, 2.744, -0.987)
## `Brute.MUZZLE_LOCAL`, which it uses for the tell offset.
const TELL_MUZZLE_LOCAL := Vector3(0.9, 2.45, -2.5)
const SCORCH := Color("#2a1f1a")
const STOMP_RING := Color("#ff4a1c")

var _model: Node3D
var _part_drum: MeshInstance3D
var _part_tank: MeshInstance3D
## The broken variants are not kept as nodes (a hidden mesh still costs a draw item): on break the drum / tank
## node takes over their mesh, transform and material.
var _stump_mesh: Mesh
var _stump_xform: Transform3D
var _mat_stump: ShaderMaterial
var _burst_mesh: Mesh
var _burst_xform: Transform3D
var _part_barrel: MeshInstance3D
var _arm_anchor: Node3D
var _drum_center: Vector3 = DRUM_POS
var _tank_center: Vector3 = TANK_POS
var _muzzle_pos: Vector3 = MUZZLE_POS
var _body_meshes: Array[MeshInstance3D] = []
var _legs: Array[Node3D] = []
var _barrels_pivot: Node3D
var _heat_light: OmniLight3D
const INK_DUST := Color(0.08, 0.063, 0.071)
var _tracer: Node3D
var _sparks: CPUParticles3D
var _mat_barrel: ShaderMaterial
var _mat_drum: ShaderMaterial
var _mat_tank: ShaderMaterial
var _mat_burst: ShaderMaterial
var _arm_pivot: Node3D
var _arm_meshes: Array[MeshInstance3D] = []
var _tank_blast: CPUParticles3D
var _tank_detonated: bool = false
var _tank_flash_left: float = 0.0
var _streak: MeshInstance3D
var _streak_mat: StandardMaterial3D
var _ring_group: Node3D
var _ring_edge: MeshInstance3D
var _ring_disk: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _slam_left: float = 0.0
var _pose_pitch: float = 0.0
var _scrape: float = 0.0

var _walk_phase: float = 0.0
var _spin_speed: float = 0.0
var _heat: float = 0.0
var _drum_broken: bool = false
var _dead: bool = false
var _drum_flash_left: float = 0.0


func _ready() -> void:
	_build_rig()


func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


## 0..1 spin-up glow level (white-hot barrels + light).
func get_heat() -> float:
	return _heat


func is_drum_broken() -> bool:
	return _drum_broken


func is_tracer_visible() -> bool:
	return _tracer != null and _tracer.visible


func update_pose(delta: float, speed_ratio: float) -> void:
	if _dead:
		return
	_walk_phase += delta * (1.5 + speed_ratio * 4.5)
	for i: int in _legs.size():
		var swing: float = sin(_walk_phase + (PI if i % 3 != 0 else 0.0)) * 0.35 * speed_ratio
		_legs[i].rotation.x = swing + (_scrape if i == 0 else (-_scrape if i == 2 else 0.0))
	if _barrels_pivot != null:
		_barrels_pivot.rotate_object_local(Vector3.BACK, _spin_speed * delta)
	if _drum_flash_left > 0.0:
		_drum_flash_left = maxf(_drum_flash_left - delta, 0.0)
		_refresh_drum_emission()
	if _tank_flash_left > 0.0:
		_tank_flash_left = maxf(_tank_flash_left - delta, 0.0)
		_refresh_tank_emission()
	if _slam_left > 0.0:
		_slam_left = maxf(_slam_left - delta, 0.0)
		rotation.x = lerpf(0.0, _pose_pitch, _slam_left / 0.15)


## `level` 0..1: barrels heat toward white-hot and spin faster as the gatling spools up.
func set_spinup(level: float) -> void:
	_heat = clampf(level, 0.0, 1.0)
	_spin_speed = lerpf(0.0, 22.0, _heat * _heat)
	_apply_heat()


## Spun up and firing: full heat, full spin. The tracer lies along `sweep_yaw` (radians off forward)
## and tilts by `pitch` (radians, positive is up) so it points at the height of what it is hitting.
func set_firing(active: bool, sweep_yaw: float = 0.0, pitch: float = 0.0) -> void:
	if active:
		_heat = 1.0
		_spin_speed = 30.0
		_apply_heat()
		_tracer.visible = true
		_tracer.position = _muzzle_pos
		_tracer.rotation = Vector3(pitch, sweep_yaw, 0.0)
	else:
		_tracer.visible = false


## Gatling off: heat drops and barrels spin down.
func cool_down() -> void:
	_tracer.visible = false
	_heat = 0.0
	_spin_speed = 4.0
	_apply_heat()


func break_drum() -> void:
	if _drum_broken:
		return
	_drum_broken = true
	_swap_part(_part_drum, _stump_mesh, _stump_xform, _mat_stump)
	_mat_drum = null
	_sparks.restart()
	_sparks.emitting = true
	_spin_speed = 0.0
	_tracer.visible = false
	_heat = 0.0
	_apply_heat()


func trigger_hit_flash(is_weakpoint: bool) -> void:
	if is_weakpoint and not _drum_broken:
		_drum_flash_left = 0.14
		_refresh_drum_emission()
	if is_weakpoint:
		_tank_flash_left = 0.14
		_refresh_tank_emission()


func is_tank_detonated() -> bool:
	return _tank_detonated


## Meshes of the barrel arm (the cyan backhand tell wraps these).
func get_barrel_arm_meshes() -> Array[MeshInstance3D]:
	return _arm_meshes


func get_arm_anchor() -> Node3D:
	return _arm_anchor


## 0..1 charge wind-up: head and shoulders drop, front hooves scrape the ground. Not cyan.
func set_charge_windup(progress: float) -> void:
	_pose_pitch = -0.26 * clampf(progress, 0.0, 1.0)
	rotation.x = _pose_pitch
	_scrape = sin(progress * 48.0) * 0.5 * clampf(progress * 3.0, 0.0, 1.0)


## Thin ink-dust quad on the floor along the charge line (wind-up only). Created on demand and
## freed when `active` goes false. `progress` 0..1 fades it in.
func set_charge_streak(active: bool, length_m: float, progress: float) -> void:
	if not active:
		if _streak != null:
			_streak.queue_free()
			_streak = null
			_streak_mat = null
		return
	if _streak == null:
		_streak_mat = StandardMaterial3D.new()
		_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_streak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_streak_mat.albedo_color = Color(INK_DUST.r, INK_DUST.g, INK_DUST.b, 0.0)
		var quad := QuadMesh.new()
		quad.orientation = PlaneMesh.FACE_Y
		quad.size = Vector2(1.6, maxf(length_m, 1.0))
		quad.material = _streak_mat
		_streak = MeshInstance3D.new()
		_streak.name = "ChargeStreak"
		_streak.mesh = quad
		_streak.top_level = true
		_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_streak)
	# Lay it flat on the floor under the Brute, running along its facing (unaffected by the head-drop pitch).
	var fwd := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var origin: Vector3 = global_position
	_streak.global_transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)),
			Vector3(origin.x, 0.05, origin.z) + fwd * (length_m * 0.5))
	_streak_mat.albedo_color.a = 0.3 + 0.45 * clampf(progress, 0.0, 1.0)


## Running flat out, head low.
func set_charging(active: bool) -> void:
	_pose_pitch = -0.12 if active else 0.0
	rotation.x = _pose_pitch


## Back to the neutral stance (after a charge, backhand or stomp).
func clear_attack_pose() -> void:
	set_charge_streak(false, 0.0, 0.0)
	_pose_pitch = 0.0
	_scrape = 0.0
	_slam_left = 0.0
	rotation.x = 0.0
	_arm_pivot.rotation = Vector3.ZERO
	set_stomp_ring(0.0, 0.0)


## 0..1 backhand wind-up: the barrel arm swings out and back.
func set_backhand_tell(progress: float) -> void:
	_arm_pivot.rotation.y = -0.9 * clampf(progress, 0.0, 1.0)


## The barrel arm whips across the front.
func backhand_strike() -> void:
	var tw := create_tween()
	tw.tween_property(_arm_pivot, "rotation:y", 1.0, 0.12)
	tw.tween_interval(0.12)
	tw.tween_property(_arm_pivot, "rotation:y", 0.0, 0.25)


## 0..1 stomp wind-up: the front rears up while a red ground ring grows out to `radius_m`.
func set_stomp_tell(progress: float, radius_m: float) -> void:
	_pose_pitch = 0.3 * clampf(progress, 0.0, 1.0)
	rotation.x = _pose_pitch
	set_stomp_ring(progress, radius_m)


func stomp_slam() -> void:
	_slam_left = 0.15
	_pose_pitch = 0.3


## `progress` 0 hides the ring; the edge sweeps outward and the disk marks the danger area.
func set_stomp_ring(progress: float, radius_m: float) -> void:
	if _ring_group == null:
		if progress <= 0.0:
			return
		_build_stomp_ring() # built on the first stomp: a ring that is never drawn costs no items at spawn
	_ring_group.visible = progress > 0.0
	if progress <= 0.0:
		return
	var r: float = maxf(radius_m, 0.1)
	_ring_edge.scale = Vector3(r * progress, 1.0, r * progress)
	_ring_disk.scale = Vector3(r, 1.0, r)
	_ring_mat.albedo_color.a = 0.15 + 0.2 * progress


## The rear tank goes up: blast, flash, and a scorched stump that is still a x2.5 weakpoint.
func detonate_tank() -> void:
	if _tank_detonated:
		return
	_tank_detonated = true
	_swap_part(_part_tank, _burst_mesh, _burst_xform, _mat_burst)
	_tank_flash_left = 0.0
	_tank_blast.restart()
	_tank_blast.emitting = true
	if _mat_burst != null: # emissive flash, no light (enemy budget: one light)
		_mat_burst.set_shader_parameter(&"emissive_enabled", true)
		_mat_burst.set_shader_parameter(&"emissive_energy", 14.0)
		var tw := create_tween()
		tw.tween_property(_mat_burst, "shader_parameter/emissive_energy", GLOW_IDLE, 0.5)


## The collapse (#749): an 18 degree topple over `DEATH_TOPPLE_S`, the rear tank bursts if still whole,
## then the body fades out by `collapse_s` (the Brute frees itself then).
func play_death(_by_weakpoint: bool, collapse_s: float = 1.4) -> void:
	_dead = true
	_tracer.visible = false
	_heat = 0.0
	_apply_heat()
	var tw := create_tween()
	tw.tween_property(self, "rotation:z", deg_to_rad(DEATH_TOPPLE_DEG), DEATH_TOPPLE_S)
	tw.parallel().tween_property(self, "position:y", -0.45, DEATH_TOPPLE_S)
	tw.tween_callback(detonate_tank) # does nothing if the tank already burst
	var fade_s: float = maxf(collapse_s - DEATH_TOPPLE_S - DEATH_FADE_MARGIN_S, 0.05)
	tw.tween_method(_set_body_fade, 0.0, 1.0, fade_s)


## Whether the death collapse has started.
func is_dying() -> bool:
	return _dead


func _set_body_fade(amount: float) -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.transparency = amount


func _apply_heat() -> void:
	if _mat_barrel == null:
		return
	_mat_barrel.set_shader_parameter(&"emissive_energy", _heat * 4.5)
	_mat_barrel.set_shader_parameter(&"albedo_color", Color.WHITE.lerp(WHITE_HOT, _heat * 0.6))
	_heat_light.visible = _heat > 0.02
	_heat_light.light_energy = _heat * 6.0


func _refresh_tank_emission() -> void:
	if _mat_tank == null or _tank_detonated:
		return
	var flash: float = clampf(_tank_flash_left / 0.14, 0.0, 1.0)
	_mat_tank.set_shader_parameter(&"emissive_energy", lerpf(GLOW_IDLE, GLOW_FLASH, flash))


func _refresh_drum_emission() -> void:
	if _mat_drum == null:
		return
	var flash: float = clampf(_drum_flash_left / 0.14, 0.0, 1.0)
	_mat_drum.set_shader_parameter(&"emissive_energy", lerpf(GLOW_IDLE, GLOW_FLASH, flash))


func _build_rig() -> void:
	var model: Node3D = GLB_LOADER.new()
	model.name = "Model"
	model.set("glb_path", GLB_PATH)
	model.set("disable_shadows", false)
	add_child(model)
	var parts: Dictionary = {} # part name -> MeshInstance3D
	for part_name: String in PART_NAMES:
		var part := model.find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			push_error("BruteVisual: %s has no part %s" % [GLB_PATH, part_name])
			model.queue_free()
			return
		parts[part_name] = part
	_model = model
	_part_drum = parts["feed_drum"]
	_part_tank = parts["rear_tank"]
	_part_barrel = parts["gatling_barrel"]
	_arm_pivot = parts["gatling_arm"]
	_barrels_pivot = _part_barrel
	for leg_name: String in ["leg_fl", "leg_rl", "leg_fr", "leg_rr"]:
		_legs.append(parts[leg_name])

	# Materials: one comic material per source (shared), own copies for the parts that glow on their own.
	var shared: Dictionary = {}
	for part_name: String in PART_NAMES:
		var part: MeshInstance3D = parts[part_name]
		for i: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			var own: bool = part_name in ["feed_drum", "feed_drum_stump", "rear_tank", "rear_tank_burst", "gatling_barrel"]
			var mat: ShaderMaterial
			if own:
				mat = _make_model_mat(source, part_name)
			else:
				var key: String = "%d_%s" % [source.get_instance_id(), part_name in INKED_PARTS]
				if not shared.has(key):
					shared[key] = _make_model_mat(source, part_name)
				mat = shared[key]
			part.set_surface_override_material(i, mat)
			if part_name == "feed_drum":
				_mat_drum = mat
			elif part_name == "feed_drum_stump":
				_mat_stump = mat
			elif part_name == "rear_tank":
				_mat_tank = mat
			elif part_name == "rear_tank_burst":
				_mat_burst = mat
			elif part_name == "gatling_barrel":
				_mat_barrel = mat
	var joined: Array[MeshInstance3D] = []
	for part_name: String in MERGED_INTO_TORSO:
		joined.append(parts[part_name])
	_merge_into(parts["torso"], joined)
	var stump: MeshInstance3D = parts["feed_drum_stump"]
	_stump_mesh = stump.mesh
	_stump_xform = stump.transform
	stump.free()
	var burst: MeshInstance3D = parts["rear_tank_burst"]
	_burst_mesh = burst.mesh
	_burst_xform = burst.transform
	burst.free()
	for part_name: String in ["torso", "leg_fl", "leg_fr", "leg_rl", "leg_rr", "gatling_arm", "gatling_barrel"]:
		_body_meshes.append(parts[part_name])
	_arm_meshes.append(_arm_pivot)
	_arm_meshes.append(_part_barrel)

	# Real positions of the weakpoints, the muzzle and the pivots, in this node's space.
	_drum_center = _part_center(_part_drum)
	_tank_center = _part_center(_part_tank)
	var barrel_box: AABB = _part_barrel.get_aabb()
	var muzzle_local := Vector3(barrel_box.get_center().x, barrel_box.get_center().y, barrel_box.position.z)
	_muzzle_pos = to_local(_part_barrel.to_global(muzzle_local))
	# `Brute` places the cyan ParryTell at MUZZLE_LOCAL - ARM_PIVOT + (0, 0, 0.8) in the arm anchor's space;
	# this anchor sits so that spot lands on the real muzzle, and it swings with the arm.
	var anchor := Node3D.new()
	anchor.name = "ArmAnchor"
	_arm_pivot.add_child(anchor)
	var wanted_in_arm: Vector3 = _arm_pivot.to_local(to_global(_muzzle_pos))
	anchor.position = wanted_in_arm - (TELL_MUZZLE_LOCAL - ARM_PIVOT + Vector3(0.0, 0.0, 0.8))
	_arm_anchor = anchor
	_fit_hitboxes()

	_heat_light = OmniLight3D.new()
	_heat_light.name = "HeatLight"
	_heat_light.position = _muzzle_pos + Vector3(0, 0, 0.4)
	_heat_light.light_color = WHITE_HOT
	_heat_light.omni_range = 7.0
	_heat_light.visible = false
	add_child(_heat_light)
	_sparks = CPUParticles3D.new()
	_sparks.name = "BreakSparks"
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = 24
	_sparks.lifetime = 0.7
	_sparks.explosiveness = 1.0
	_sparks.direction = Vector3.UP
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 3.0
	_sparks.initial_velocity_max = 6.0
	_sparks.gravity = Vector3(0, -12, 0)
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.07, 0.07, 0.07)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = AMBER
	spark_mat.emission_enabled = true
	spark_mat.emission = AMBER
	spark_mat.emission_energy_multiplier = 3.0
	spark_mesh.material = spark_mat
	_sparks.mesh = spark_mesh
	_sparks.position = _drum_center
	add_child(_sparks)
	_build_tank_fx()
	# Tracer beam along the current sweep line (starts at the muzzle, 30 m long toward -Z).
	var tracer_mat := StandardMaterial3D.new()
	tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer_mat.albedo_color = WHITE_HOT
	tracer_mat.emission_enabled = true
	tracer_mat.emission = WHITE_HOT
	tracer_mat.emission_energy_multiplier = 3.0
	var beam := BoxMesh.new()
	beam.size = Vector3(0.07, 0.07, 30.0)
	beam.material = tracer_mat
	_tracer = Node3D.new()
	_tracer.name = "Tracer"
	_tracer.visible = false
	_tracer.position = _muzzle_pos
	var beam_mi := MeshInstance3D.new()
	beam_mi.name = "Beam"
	beam_mi.mesh = beam
	beam_mi.position = Vector3(0.0, 0.0, -15.0)
	beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracer.add_child(beam_mi)
	add_child(_tracer)


## Joins the meshes of `others` into `host`'s single surface (all one painted material) and empties them. Their
## nodes stay: `body` is the parent of the legs, the tank and the torso.
func _merge_into(host: MeshInstance3D, others: Array[MeshInstance3D]) -> void:
	var st := SurfaceTool.new()
	st.append_from(host.mesh, 0, Transform3D.IDENTITY)
	for other: MeshInstance3D in others:
		st.append_from(other.mesh, 0, host.global_transform.affine_inverse() * other.global_transform)
	var material: Material = host.get_surface_override_material(0)
	host.mesh = st.commit()
	host.set_surface_override_material(0, material)
	for other: MeshInstance3D in others:
		other.mesh = null


func _swap_part(part: MeshInstance3D, mesh: Mesh, xform: Transform3D, mat: Material) -> void:
	part.mesh = mesh
	part.transform = xform
	part.set_surface_override_material(0, mat)


## Centre of a part's mesh in this node's space.
func _part_center(part: MeshInstance3D) -> Vector3:
	return to_local(part.to_global(part.get_aabb().get_center()))


## Brute's `DrumHitbox` / `TankHitbox` sit on the real drum and tank (a lone visual has no host to fit).
func _fit_hitboxes() -> void:
	var host := get_parent()
	if host == null:
		return
	_fit_hitbox(host.get_node_or_null("DrumHitbox") as Node3D, _part_drum, _drum_center)
	_fit_hitbox(host.get_node_or_null("TankHitbox") as Node3D, _part_tank, _tank_center)


func _fit_hitbox(box: Node3D, part: MeshInstance3D, center: Vector3) -> void:
	if box == null:
		return
	box.position = _host_space(center)
	for child: Node in box.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null and shape_node.shape is SphereShape3D:
			var sphere := (shape_node.shape as SphereShape3D).duplicate() as SphereShape3D
			var size: Vector3 = part.get_aabb().size
			sphere.radius = maxf(0.3, maxf(size.x, maxf(size.y, size.z)) * 0.5)
			shape_node.shape = sphere


func _host_space(local_pos: Vector3) -> Vector3:
	var host := get_parent() as Node3D
	return host.to_local(to_global(local_pos)) if host != null else local_pos


## Centre of the drum / tank in this node's space (the hitboxes are fitted to it).
func get_drum_center() -> Vector3:
	return _drum_center


func get_tank_center() -> Vector3:
	return _tank_center


## The glb's painted material under the shared comic shader, with an ink hull. Amber parts glow.
func _make_model_mat(source: BaseMaterial3D, part_name: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", Color.WHITE if source.albedo_texture != null else source.albedo_color)
	if source.albedo_texture != null:
		mat.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	mat.set_shader_parameter(&"band_mid_brightness", 0.70)
	mat.set_shader_parameter(&"band_shadow_brightness", 0.48)
	mat.set_shader_parameter(&"shadow_tint_strength", 0.30)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	mat.set_shader_parameter(&"specular_exponent", 18.0)
	if source.resource_name == AMBER_MATERIAL_NAME or part_name == "feed_drum_stump":
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER_EMISSION)
		mat.set_shader_parameter(&"emissive_energy", GLOW_IDLE)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	elif part_name == "gatling_barrel":
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", WHITE_HOT)
		mat.set_shader_parameter(&"emissive_energy", 0.0)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	if not part_name in INKED_PARTS:
		return mat
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	ink.albedo_color = INK_COLOR
	mat.next_pass = ink
	return mat


func _build_tank_fx() -> void:
	_tank_blast = CPUParticles3D.new()
	_tank_blast.name = "TankBlast"
	_tank_blast.emitting = false
	_tank_blast.one_shot = true
	_tank_blast.amount = 48
	_tank_blast.lifetime = 0.8
	_tank_blast.explosiveness = 1.0
	_tank_blast.direction = Vector3.UP
	_tank_blast.spread = 100.0
	_tank_blast.initial_velocity_min = 4.0
	_tank_blast.initial_velocity_max = 9.0
	_tank_blast.gravity = Vector3(0, -10, 0)
	var blast_mesh := BoxMesh.new()
	blast_mesh.size = Vector3(0.18, 0.18, 0.18)
	var blast_mat := StandardMaterial3D.new()
	blast_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blast_mat.albedo_color = Color("#ffd24a")
	blast_mat.emission_enabled = true
	blast_mat.emission = Color("#ff7b00")
	blast_mat.emission_energy_multiplier = 4.0
	blast_mesh.material = blast_mat
	_tank_blast.mesh = blast_mesh
	_tank_blast.position = _tank_center
	add_child(_tank_blast)


## Stomp ground ring: red-orange (never cyan, never weakpoint amber), flat on the floor.
func _build_stomp_ring() -> void:
	_ring_group = Node3D.new()
	_ring_group.name = "StompRing"
	_ring_group.visible = false
	_ring_group.position = Vector3(0, 0.06, 0)
	add_child(_ring_group)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.albedo_color = Color(STOMP_RING.r, STOMP_RING.g, STOMP_RING.b, 0.3)
	var disk_mesh := CylinderMesh.new()
	disk_mesh.top_radius = 1.0
	disk_mesh.bottom_radius = 1.0
	disk_mesh.height = 0.02
	disk_mesh.radial_segments = 48
	disk_mesh.material = _ring_mat
	_ring_disk = MeshInstance3D.new()
	_ring_disk.name = "Disk"
	_ring_disk.mesh = disk_mesh
	_ring_disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_group.add_child(_ring_disk)
	var edge_mat := StandardMaterial3D.new()
	edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_mat.albedo_color = STOMP_RING
	edge_mat.emission_enabled = true
	edge_mat.emission = STOMP_RING
	edge_mat.emission_energy_multiplier = 2.5
	var edge_mesh := TorusMesh.new()
	edge_mesh.inner_radius = 0.94
	edge_mesh.outer_radius = 1.0
	edge_mesh.rings = 48
	edge_mesh.ring_segments = 6
	edge_mesh.material = edge_mat
	_ring_edge = MeshInstance3D.new()
	_ring_edge.name = "Edge"
	_ring_edge.mesh = edge_mesh
	_ring_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_group.add_child(_ring_edge)
