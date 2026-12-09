class_name BruteVisual
extends Node3D
## Greybox centaur rig for the Brute (D-001 heavy gunner), built under `VisualRoot` so `lane:art`
## can swap in the real model later. Faces -Z. Parts: lower (horse) body with four legs, upright
## torso, head, gatling arm with 6 barrels, shoulder feed drum (amber weakpoint), rear tank
## placeholder (dull steel, NOT a weakpoint yet: part 2).
##
## Spin-up is white-hot (`#fff4e0` glow + light), never cyan: it cannot be parried.

const INK_COLOR := Color("#141012")
const HIDE_DARK := Color("#4a3a33")
const HIDE_MID := Color("#6b5547")
const ARMOR := Color("#5d5a55")
const STEEL := Color("#7c7f84")
const AMBER := Color("#ffb21f")
const AMBER_EMISSION := Color("#ff7b00")
const STUMP_AMBER := Color("#b9700f")
const WHITE_HOT := Color("#fff4e0")

const DRUM_POS := Vector3(0.78, 3.05, -0.55)
const MUZZLE_POS := Vector3(0.9, 2.45, -2.5)

var _body_meshes: Array[MeshInstance3D] = []
var _legs: Array[Node3D] = []
var _barrels_pivot: Node3D
var _drum_group: Node3D
var _stump_group: Node3D
var _heat_light: OmniLight3D
var _tracer: Node3D
var _sparks: CPUParticles3D
var _mat_barrel: StandardMaterial3D
var _mat_drum: StandardMaterial3D
var _mat_stump: StandardMaterial3D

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
		_legs[i].rotation.x = swing
	if _barrels_pivot != null:
		_barrels_pivot.rotate_z(_spin_speed * delta)
	if _drum_flash_left > 0.0:
		_drum_flash_left = maxf(_drum_flash_left - delta, 0.0)
		_refresh_drum_emission()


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
	_drum_group.visible = false
	_stump_group.visible = true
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


func play_death(_by_weakpoint: bool) -> void:
	_dead = true
	_tracer.visible = false
	_heat = 0.0
	_apply_heat()
	var tw := create_tween()
	tw.tween_property(self, "rotation:z", deg_to_rad(18.0), 0.7)
	tw.parallel().tween_property(self, "position:y", -0.45, 0.7)


func _apply_heat() -> void:
	if _mat_barrel == null:
		return
	_mat_barrel.emission_enabled = true
	_mat_barrel.emission = WHITE_HOT
	_mat_barrel.emission_energy_multiplier = _heat * 5.0
	_mat_barrel.albedo_color = STEEL.lerp(WHITE_HOT, _heat)
	_heat_light.visible = _heat > 0.02
	_heat_light.light_energy = _heat * 6.0


func _refresh_drum_emission() -> void:
	if _mat_drum == null:
		return
	var flash: float = clampf(_drum_flash_left / 0.14, 0.0, 1.0)
	_mat_drum.emission_energy_multiplier = lerpf(0.65, 3.8, flash)


func _build_rig() -> void:
	var hide := _make_mat(HIDE_MID, 0.03)
	var hide_dark := _make_mat(HIDE_DARK, 0.03)
	var armor := _make_mat(ARMOR, 0.03)
	var steel := _make_mat(STEEL, 0.025)
	_mat_barrel = _make_mat(STEEL, 0.02)
	_mat_drum = _make_mat(AMBER, 0.03)
	_mat_drum.emission_enabled = true
	_mat_drum.emission = AMBER_EMISSION
	_mat_drum.emission_energy_multiplier = 0.65
	_mat_stump = _make_mat(STUMP_AMBER, 0.03)
	_mat_stump.emission_enabled = true
	_mat_stump.emission = AMBER_EMISSION
	_mat_stump.emission_energy_multiplier = 0.5

	# Lower (horse) body, 3 m long.
	_add_box(self, "LowerBody", Vector3(1.5, 1.1, 3.0), Vector3(0, 1.45, 0.45), hide)
	_add_box(self, "Haunch", Vector3(1.6, 1.2, 1.1), Vector3(0, 1.55, 1.5), hide_dark)
	# Rear tank placeholder (part 2 makes it a weakpoint): steel cylinder across the back.
	var tank := _add_cyl(self, "RearTank", 0.42, 1.2, Vector3(0, 2.25, 1.55), steel, true)
	tank.rotation.z = deg_to_rad(90.0)
	_add_box(self, "TankStrap", Vector3(0.2, 0.9, 1.0), Vector3(0, 2.15, 1.55), armor)
	# Four legs.
	for lx: float in [-0.6, 0.6]:
		for lz: float in [-0.7, 1.55]:
			var pivot := Node3D.new()
			pivot.name = "Leg"
			pivot.position = Vector3(lx, 1.0, lz)
			add_child(pivot)
			_add_box(pivot, "Upper", Vector3(0.38, 1.0, 0.4), Vector3(0, -0.5, 0), hide_dark)
			_add_box(pivot, "Hoof", Vector3(0.46, 0.22, 0.56), Vector3(0, -0.95, -0.04), armor)
			_legs.append(pivot)
	# Upright torso on the front of the lower body.
	_add_box(self, "Torso", Vector3(1.25, 1.35, 0.85), Vector3(0, 2.55, -0.8), armor)
	_add_box(self, "Chest", Vector3(1.0, 0.6, 0.2), Vector3(0, 2.75, -1.25), hide_dark)
	_add_box(self, "Head", Vector3(0.5, 0.45, 0.5), Vector3(0, 3.5, -0.85), hide_dark)
	_add_box(self, "Visor", Vector3(0.4, 0.1, 0.1), Vector3(0, 3.5, -1.12), steel)
	# Left arm (idle) and right gatling arm.
	_add_box(self, "LeftArm", Vector3(0.35, 1.0, 0.35), Vector3(-0.85, 2.4, -0.9), hide)
	_add_box(self, "RightArm", Vector3(0.4, 0.5, 1.0), Vector3(0.82, 2.45, -1.2), armor)
	# Gatling: housing plus a spinning cluster of 6 barrels.
	_add_box(self, "GatlingHousing", Vector3(0.5, 0.5, 0.7), Vector3(0.9, 2.45, -1.85), steel)
	_barrels_pivot = Node3D.new()
	_barrels_pivot.name = "Barrels"
	_barrels_pivot.position = Vector3(0.9, 2.45, -2.3)
	add_child(_barrels_pivot)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var b := _add_cyl(_barrels_pivot, "Barrel", 0.06, 0.9, Vector3(cos(a) * 0.17, sin(a) * 0.17, 0.0), _mat_barrel, false)
		b.rotation.x = deg_to_rad(90.0)
	_heat_light = OmniLight3D.new()
	_heat_light.name = "HeatLight"
	_heat_light.position = MUZZLE_POS + Vector3(0, 0, 0.4)
	_heat_light.light_color = WHITE_HOT
	_heat_light.omni_range = 7.0
	_heat_light.visible = false
	add_child(_heat_light)
	# Shoulder feed drum (amber weakpoint) + belt to the housing.
	_drum_group = Node3D.new()
	_drum_group.name = "FeedDrum"
	_drum_group.position = DRUM_POS
	add_child(_drum_group)
	var drum := _add_cyl(_drum_group, "Drum", 0.42, 0.55, Vector3.ZERO, _mat_drum, false)
	drum.rotation.z = deg_to_rad(90.0)
	_add_box(_drum_group, "Belt", Vector3(0.1, 0.1, 0.9), Vector3(0.0, -0.45, -0.65), steel)
	# Broken stump: short dull-amber cylinder, still a x2.5 weakpoint.
	_stump_group = Node3D.new()
	_stump_group.name = "DrumStump"
	_stump_group.position = DRUM_POS - Vector3(0, 0.15, 0)
	_stump_group.visible = false
	add_child(_stump_group)
	var st := _add_cyl(_stump_group, "Stump", 0.24, 0.22, Vector3.ZERO, _mat_stump, false)
	st.rotation.z = deg_to_rad(90.0)
	_add_box(_stump_group, "Jag", Vector3(0.12, 0.3, 0.12), Vector3(0.1, 0.18, 0.05), _make_mat(HIDE_DARK, 0.02))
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
