class_name BruteVisual
extends Node3D
## Greybox centaur rig for the Brute (D-001 heavy gunner), built under `VisualRoot` so `lane:art`
## can swap in the real model later. Faces -Z. Parts: lower (horse) body with four legs, upright
## torso, head, gatling arm with 6 barrels, shoulder feed drum (amber weakpoint), rear tank
## placeholder (dull steel, NOT a weakpoint yet: part 2).
##
## Spin-up is white-hot (`#fff4e0` glow + light), never cyan: it cannot be parried.
##
## Draw budget (#1235, enemy budget 16 items / 1 light): surfaces that share a moving part are joined into
## one vertex-coloured mesh (body, each leg, arm, barrel cluster); every mesh with an ink outline costs 2
## items. The legs and barrels carry no outline pass. The only light is the gatling HeatLight; the tank
## blast is an emissive flash.

const INK_COLOR := Color("#141012")
const HIDE_DARK := Color("#4a3a33")
const HIDE_MID := Color("#6b5547")
const ARMOR := Color("#5d5a55")
const STEEL := Color("#7c7f84")
const AMBER := Color("#ffb21f")
const AMBER_EMISSION := Color("#ff7b00")
const STUMP_AMBER := Color("#b9700f")
const WHITE_HOT := Color("#fff4e0")

const DEATH_TOPPLE_DEG := 18.0
const DEATH_TOPPLE_S := 0.7
## The fade ends this long before the Brute is freed, so the last frames show nothing.
const DEATH_FADE_MARGIN_S := 0.1
const DRUM_POS := Vector3(0.78, 3.05, -0.55)
const MUZZLE_POS := Vector3(0.9, 2.45, -2.5)
const TANK_POS := Vector3(0, 2.25, 1.55)
const ARM_PIVOT := Vector3(0.82, 2.6, -0.9)
const SCORCH := Color("#2a1f1a")
const STOMP_RING := Color("#ff4a1c")

var _body_meshes: Array[MeshInstance3D] = []
var _legs: Array[Node3D] = []
var _barrels_pivot: Node3D
var _drum_group: Node3D
var _heat_light: OmniLight3D
const INK_DUST := Color(0.08, 0.063, 0.071)
var _tracer: Node3D
var _sparks: CPUParticles3D
var _mat_barrel: StandardMaterial3D
var _mat_drum: StandardMaterial3D
var _mat_stump: StandardMaterial3D
var _drum_mesh: MeshInstance3D
var _stump_mesh: Mesh
var _mat_tank: StandardMaterial3D
var _arm_pivot: Node3D
var _arm_meshes: Array[MeshInstance3D] = []
var _tank_mesh: MeshInstance3D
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
		_legs[i].rotation.x = swing + (_scrape if i == 0 else (-_scrape if i == 1 else 0.0))
	if _barrels_pivot != null:
		_barrels_pivot.rotate_z(_spin_speed * delta)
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


## Spun up and firing: full heat, full spin. The tracer lies along `sweep_yaw` (radians off forward).
func set_firing(active: bool, sweep_yaw: float = 0.0) -> void:
	if active:
		_heat = 1.0
		_spin_speed = 30.0
		_apply_heat()
		_tracer.visible = true
		_tracer.position = MUZZLE_POS
		_tracer.rotation = Vector3(0.0, sweep_yaw, 0.0)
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
	_drum_mesh.mesh = _stump_mesh
	_drum_mesh.material_override = _mat_stump
	_drum_mesh.position = Vector3(0, -0.15, 0)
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
	return _arm_pivot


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
	_tank_mesh.scale = Vector3(0.65, 0.65, 0.65)
	_mat_tank.albedo_color = SCORCH
	_tank_flash_left = 0.0
	_mat_tank.emission_energy_multiplier = 0.45
	_tank_blast.restart()
	_tank_blast.emitting = true
	_mat_tank.emission_energy_multiplier = 14.0
	var tw := create_tween()
	tw.tween_property(_mat_tank, "emission_energy_multiplier", 0.45, 0.5)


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
	_mat_barrel.emission_enabled = true
	_mat_barrel.emission = WHITE_HOT
	_mat_barrel.emission_energy_multiplier = _heat * 5.0
	_mat_barrel.albedo_color = STEEL.lerp(WHITE_HOT, _heat)
	_heat_light.visible = _heat > 0.02
	_heat_light.light_energy = _heat * 6.0


func _refresh_tank_emission() -> void:
	if _mat_tank == null or _tank_detonated:
		return
	var flash: float = clampf(_tank_flash_left / 0.14, 0.0, 1.0)
	_mat_tank.emission_energy_multiplier = lerpf(0.65, 3.8, flash)


func _refresh_drum_emission() -> void:
	if _mat_drum == null:
		return
	var flash: float = clampf(_drum_flash_left / 0.14, 0.0, 1.0)
	_mat_drum.emission_energy_multiplier = lerpf(0.65, 3.8, flash)


func _build_rig() -> void:
	var hide_c := HIDE_MID
	var hide_dark_c := HIDE_DARK
	var armor_c := ARMOR
	var steel_c := STEEL
	_mat_barrel = StandardMaterial3D.new()
	_mat_barrel.albedo_color = STEEL
	_mat_barrel.roughness = 0.9
	_mat_barrel.metallic = 0.05
	_mat_drum = _make_mat(AMBER, 0.03)
	_mat_drum.emission_enabled = true
	_mat_drum.emission = AMBER_EMISSION
	_mat_drum.emission_energy_multiplier = 0.65
	_mat_tank = _make_mat(AMBER, 0.03)
	_mat_tank.emission_enabled = true
	_mat_tank.emission = AMBER_EMISSION
	_mat_tank.emission_energy_multiplier = 0.65
	_mat_stump = _make_mat(STUMP_AMBER, 0.03)
	_mat_stump.emission_enabled = true
	_mat_stump.emission = AMBER_EMISSION
	_mat_stump.emission_energy_multiplier = 0.5

	# One vertex-coloured material shared by the joined meshes (hide / dark hide / armour / steel), with the ink outline.
	var joined := _make_mat(Color.WHITE, 0.03)
	joined.vertex_color_use_as_albedo = true
	joined.vertex_color_is_srgb = true
	var joined_bare := StandardMaterial3D.new()
	joined_bare.albedo_color = Color.WHITE
	joined_bare.vertex_color_use_as_albedo = true
	joined_bare.vertex_color_is_srgb = true
	joined_bare.roughness = 0.9
	joined_bare.metallic = 0.05
	# Body: lower (horse) body, haunch, strap, torso, chest, head, visor, idle arm, drum belt, all one mesh.
	var body_parts: Array = [
		[_box(Vector3(1.5, 1.1, 3.0)), Vector3(0, 1.45, 0.45), hide_c],
		[_box(Vector3(1.6, 1.2, 1.1)), Vector3(0, 1.55, 1.5), hide_dark_c],
		[_box(Vector3(0.2, 0.9, 1.0)), Vector3(0, 2.15, 1.55), armor_c],
		[_box(Vector3(1.25, 1.35, 0.85)), Vector3(0, 2.55, -0.8), armor_c],
		[_box(Vector3(1.0, 0.6, 0.2)), Vector3(0, 2.75, -1.25), hide_dark_c],
		[_box(Vector3(0.5, 0.45, 0.5)), Vector3(0, 3.5, -0.85), hide_dark_c],
		[_box(Vector3(0.4, 0.1, 0.1)), Vector3(0, 3.5, -1.12), steel_c],
		[_box(Vector3(0.35, 1.0, 0.35)), Vector3(-0.85, 2.4, -0.9), hide_c],
		[_box(Vector3(0.1, 0.1, 0.9)), DRUM_POS + Vector3(0.0, -0.45, -0.65), steel_c],
	]
	_add_joined(self, "Body", body_parts, joined)
	# Rear tank (amber weakpoint): cylinder across the back.
	var tank := _add_cyl(self, "RearTank", 0.42, 1.2, TANK_POS, _mat_tank, false)
	tank.rotation.z = deg_to_rad(90.0)
	_tank_mesh = tank
	# Four legs, one joined mesh each.
	for lx: float in [-0.6, 0.6]:
		for lz: float in [-0.7, 1.55]:
			var pivot := Node3D.new()
			pivot.name = "Leg"
			pivot.position = Vector3(lx, 1.0, lz)
			add_child(pivot)
			var leg_parts: Array = [
				[_box(Vector3(0.38, 1.0, 0.4)), Vector3(0, -0.5, 0), hide_dark_c],
				[_box(Vector3(0.46, 0.22, 0.56)), Vector3(0, -0.95, -0.04), armor_c],
			]
			_add_joined(pivot, "Mesh", leg_parts, joined_bare)
			_legs.append(pivot)
	# Right gatling arm: arm and housing joined, on the arm pivot (for the backhand).
	_arm_pivot = Node3D.new()
	_arm_pivot.name = "ArmPivot"
	_arm_pivot.position = ARM_PIVOT
	add_child(_arm_pivot)
	var arm_parts: Array = [
		[_box(Vector3(0.4, 0.5, 1.0)), Vector3(0.82, 2.45, -1.2) - ARM_PIVOT, armor_c],
		[_box(Vector3(0.5, 0.5, 0.7)), Vector3(0.9, 2.45, -1.85) - ARM_PIVOT, steel_c],
	]
	_arm_meshes.append(_add_joined(_arm_pivot, "RightArm", arm_parts, joined))
	# Spinning cluster of 6 barrels, one mesh sharing the heat material.
	_barrels_pivot = Node3D.new()
	_barrels_pivot.name = "Barrels"
	_barrels_pivot.position = Vector3(0.9, 2.45, -2.3) - ARM_PIVOT
	_arm_pivot.add_child(_barrels_pivot)
	var barrel_parts: Array = []
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.06
		cm.height = 0.9
		cm.radial_segments = 12
		barrel_parts.append([cm, Vector3(cos(a) * 0.17, sin(a) * 0.17, 0.0), Color.WHITE, Basis(Vector3.RIGHT, deg_to_rad(90.0))])
	_arm_meshes.append(_add_joined(_barrels_pivot, "Barrels", barrel_parts, _mat_barrel, false))
	_heat_light = OmniLight3D.new()
	_heat_light.name = "HeatLight"
	_heat_light.position = MUZZLE_POS + Vector3(0, 0, 0.4)
	_heat_light.light_color = WHITE_HOT
	_heat_light.omni_range = 7.0
	_heat_light.visible = false
	add_child(_heat_light)
	# Shoulder feed drum (amber weakpoint). On break the same node swaps to the dull-amber stump (still a x2.5 weakpoint).
	_drum_group = Node3D.new()
	_drum_group.name = "FeedDrum"
	_drum_group.position = DRUM_POS
	add_child(_drum_group)
	_drum_mesh = _add_cyl(_drum_group, "Drum", 0.42, 0.55, Vector3.ZERO, _mat_drum, false)
	_drum_mesh.rotation.z = deg_to_rad(90.0)
	var stump_cm := CylinderMesh.new()
	stump_cm.top_radius = 0.24
	stump_cm.bottom_radius = 0.24
	stump_cm.height = 0.22
	stump_cm.radial_segments = 12
	_stump_mesh = stump_cm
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
	_sparks.position = DRUM_POS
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
	_tracer.position = MUZZLE_POS
	var beam_mi := MeshInstance3D.new()
	beam_mi.name = "Beam"
	beam_mi.mesh = beam
	beam_mi.position = Vector3(0.0, 0.0, -15.0)
	beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracer.add_child(beam_mi)
	add_child(_tracer)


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
	_tank_blast.position = TANK_POS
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


func _make_mat(albedo: Color, outline_grow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.9
	mat.metallic = 0.05
	var outline := StandardMaterial3D.new()
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.grow = true
	outline.grow_amount = outline_grow
	outline.albedo_color = INK_COLOR
	mat.next_pass = outline
	return mat


func _box(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


## Joins `parts` ([mesh, position, color, optional Basis]) into one single-surface mesh with vertex colours.
func _add_joined(parent: Node3D, node_name: String, parts: Array, mat: Material, is_body: bool = true) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for part: Array in parts:
		var src: Mesh = part[0]
		var xf := Transform3D(part[3] if part.size() > 3 else Basis.IDENTITY, part[1])
		var arr: Array = src.surface_get_arrays(0)
		var base: int = verts.size()
		var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for k: int in sv.size():
			verts.append(xf * sv[k])
			norms.append(xf.basis * sn[k])
			cols.append(part[2])
		var si: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for k: int in si:
			idx.append(base + k)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = am
	mi.material_override = mat
	parent.add_child(mi)
	if is_body:
		_body_meshes.append(mi)
	return mi


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	_body_meshes.append(mi)
	return mi


func _add_cyl(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, mat: Material, is_body: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if is_body:
		_body_meshes.append(mi)
	return mi
