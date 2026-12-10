class_name ScrapKiteVisual
extends Node3D
## Scrap Kite visual: the art lane's `scrap_kite.glb` (#382/#407), posed procedurally. A junk carrion
## bird made of rigid parts only (no cloth, no skeleton): `body` with `head`, `tail`, `harpoon_winch`
## > `harpoon`, `lift_core`, and `wing_{l,r}_inner` > `wing_{l,r}_outer`, pivots at the joints.
## Amber appears only on the core (`EnemyWeakpoint` on `lift_core`); cyan appears only in the harpoon
## tell (`ParryTell` + the lit harpoon). The pose, not a clip, carries the state: raised V while
## drifting, flat and wide for the throw, drooped while reeling in, one wing folded in the crash.

const HurtboxScript := preload("res://combat/hurtbox.gd")
const ParryTellScript := preload("res://enemies/base/parry_tell.gd")
const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const GLB_PATH := "res://art/enemies/scrap_kite/scrap_kite.glb"
const BROKEN_GLB_PATH := "res://art/enemies/scrap_kite/scrap_kite_core_broken.glb"
const BROKEN_PART_NAME := "lift_core_broken"
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")

const PART_NAMES: Array[String] = [
	"body", "head", "wing_l_inner", "wing_l_outer", "wing_r_inner", "wing_r_outer",
	"tail", "harpoon_winch", "harpoon", "lift_core",
]
const CORE_MATERIAL_NAME := "kite_core"
const INK := Color("#141012")
const AMBER := Color("#ffb21f")
const PARRY_CYAN := Color("#36f0ff")
const CORE_ID := &"lift_core"
const OUTLINE_GROW_M := 0.012

const CORE_GLOW_IDLE := 0.06
const CORE_GLOW_HIT := 1.1
const HARPOON_GLOW_LIT := 1.0
## The harpoon's tip in its own space (-Z is forward) and how far it draws back for the throw.
const HARPOON_TIP_Z := -0.86
const HARPOON_DRAW_M := 0.3
const CORE_HIT_RADIUS_M := 0.35
## Inner + outer wing reach and the wing's z centre, for each wing's hurtbox.
const WING_REACH_M := 1.1
const WING_CENTRE_Z_M := 0.25

const DRIFT_DIHEDRAL_DEG := 24.0
const FLAT_DIHEDRAL_DEG := 0.0
const DROOP_DIHEDRAL_DEG := -38.0
const FOLDED_DIHEDRAL_DEG := -88.0
const POSE_RATE := 9.0
const FLAP_HZ := 1.5
const FLAP_DEG := 7.0

enum Pose { DRIFT, SPREAD, DROOP, CRASH, TUMBLE }

var core: EnemyWeakpoint

var _pose: Pose = Pose.DRIFT
var _clock: float = 0.0
var _dihedral: Array[float] = [DRIFT_DIHEDRAL_DEG, DRIFT_DIHEDRAL_DEG] # left, right
var _bend: Array[float] = [8.0, 8.0]
var _spin: float = 0.0
var _model: Node3D
var _wing_pivots: Array[Node3D] = []
var _outer_pivots: Array[Node3D] = []
var _body_meshes: Array[MeshInstance3D] = []
var _harpoon: MeshInstance3D
var _harpoon_rest_z: float = 0.0
var _harpoon_meshes: Array[MeshInstance3D] = []
var _core_mesh: MeshInstance3D
var _core_surface: int = -1
var _core_mat: ShaderMaterial
var _harpoon_mat: ShaderMaterial
var _core_burst: bool = false
var _broken_core: MeshInstance3D
var _tell: ParryTellScript
var _draw_back: float = 0.0


func _ready() -> void:
	_build()
	update_pose(0.0, 0.0)


func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


## Where the harpoon leaves the Kite (world space): the tip of the real harpoon mesh.
func get_muzzle() -> Vector3:
	if _harpoon == null:
		return global_position
	return _harpoon.to_global(Vector3(0.0, 0.0, HARPOON_TIP_Z))


func get_harpoon_meshes() -> Array[MeshInstance3D]:
	return _harpoon_meshes


func get_tell() -> ParryTellScript:
	return _tell


func get_core_world_position() -> Vector3:
	return core.global_position if core != null else global_position


## The loaded glb root (`null` when the model failed to load), for the model test.
func get_model() -> Node3D:
	return _model


## The ruptured-canister mesh that replaces the intact core on burst (`null` if it failed to load).
func get_broken_core() -> MeshInstance3D:
	return _broken_core


func get_core_mesh() -> MeshInstance3D:
	return _core_mesh


func set_pose(pose: Pose) -> void:
	_pose = pose


func get_pose() -> Pose:
	return _pose


func get_wing_dihedral_deg(left: bool) -> float:
	return _dihedral[0 if left else 1]


## The held harpoon shows while it is drawn and while it is reeled back; hidden between the throw
## and the reel-in.
func set_harpoon_visible(shown: bool) -> void:
	if _harpoon != null:
		_harpoon.visible = shown


## Cyan glow on the harpoon and a drawn-back shaft while the throw is wound up.
func set_harpoon_lit(lit: bool) -> void:
	if _harpoon_mat != null:
		_harpoon_mat.set_shader_parameter(&"emissive_energy", HARPOON_GLOW_LIT if lit else 0.0)
	if not lit:
		_draw_back = 0.0
		_place_harpoon()


func set_draw_back(t: float) -> void:
	_draw_back = clampf(t, 0.0, 1.0)
	_place_harpoon()


func update_pose(delta: float, _speed_ratio: float) -> void:
	if _model == null:
		return
	_clock += delta
	var target: float = DRIFT_DIHEDRAL_DEG
	var bend: float = 8.0
	var flap: float = sin(_clock * TAU * FLAP_HZ) * FLAP_DEG
	var targets: Array[float] = [0.0, 0.0]
	match _pose:
		Pose.DRIFT:
			targets = [target + flap, target + flap]
		Pose.SPREAD:
			bend = 0.0
			targets = [FLAT_DIHEDRAL_DEG, FLAT_DIHEDRAL_DEG]
		Pose.DROOP:
			bend = -28.0
			targets = [DROOP_DIHEDRAL_DEG, DROOP_DIHEDRAL_DEG]
		Pose.CRASH:
			# Core burst: one wing folds, the other stays flung up, and it corkscrews down.
			bend = -40.0
			targets = [FOLDED_DIHEDRAL_DEG, DRIFT_DIHEDRAL_DEG + 10.0]
		Pose.TUMBLE:
			bend = -50.0
			targets = [FOLDED_DIHEDRAL_DEG, FOLDED_DIHEDRAL_DEG]
	var blend: float = clampf(delta * POSE_RATE, 0.0, 1.0) if delta > 0.0 else 1.0
	for side: int in 2:
		_dihedral[side] = lerpf(_dihedral[side], targets[side], blend)
		_bend[side] = lerpf(_bend[side], bend, blend)
		var dir: float = -1.0 if side == 0 else 1.0
		_wing_pivots[side].rotation = Vector3(0.0, 0.0, deg_to_rad(_dihedral[side]) * dir)
		_outer_pivots[side].rotation = Vector3(0.0, 0.0, deg_to_rad(_bend[side]) * dir)
	if _pose == Pose.CRASH:
		_spin += delta * Tune.data.kite_fall_spin_turns_per_s * TAU
		rotation = Vector3(deg_to_rad(18.0), _spin, deg_to_rad(10.0))
	elif _pose == Pose.TUMBLE:
		_spin += delta * 2.6
		rotation = Vector3(sin(_spin) * 0.7, 0.0, cos(_spin * 0.8) * 0.9)
	else:
		rotation = Vector3.ZERO
	_sync_core_glow()


## Dims the core after it bursts: the amber ball goes dark ink.
func burst_core() -> void:
	if core == null:
		return
	_core_burst = true
	core.apply_amber_material = false
	if _broken_core != null:
		_core_mesh.visible = false
		_broken_core.visible = true
	if _core_mat != null:
		_core_mat.set_shader_parameter(&"emissive_enabled", false)
		_core_mat.set_shader_parameter(&"albedo_color", INK)
		_core_mat.set_shader_parameter(&"albedo_texture", null)


func _build() -> void:
	_model = GLB_LOADER.new()
	_model.name = "Model"
	_model.set("glb_path", GLB_PATH)
	_model.set("disable_shadows", false)
	add_child(_model)

	var parts: Dictionary = {}
	for part_name: String in PART_NAMES:
		var part := _model.find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			push_error("ScrapKiteVisual: %s has no part %s" % [GLB_PATH, part_name])
			_model.queue_free()
			_model = null
			return
		parts[part_name] = part

	_apply_materials(parts)

	for tag: String in ["l", "r"]:
		_wing_pivots.append(parts["wing_%s_inner" % tag])
		_outer_pivots.append(parts["wing_%s_outer" % tag])
	for part_name: String in PART_NAMES:
		if part_name != "lift_core":
			_body_meshes.append(parts[part_name])
	_harpoon = parts["harpoon"]
	_harpoon_rest_z = _harpoon.position.z
	_harpoon_meshes.append(_harpoon)
	_core_mesh = parts["lift_core"]

	_build_core()
	_build_broken_core()
	_build_harpoon_tell()
	_add_wing_hurtbox(_wing_pivots[0], "L")
	_add_wing_hurtbox(_wing_pivots[1], "R")


## The glb's painted materials under the shared comic shader with an ink hull. The core and the
## harpoon get their own instances so each can glow alone.
func _apply_materials(parts: Dictionary) -> void:
	var shared: Dictionary = {} # source Material -> ShaderMaterial
	for part_name: String in PART_NAMES:
		var part: MeshInstance3D = parts[part_name]
		for i: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			var mat: ShaderMaterial
			if source.resource_name == CORE_MATERIAL_NAME:
				_core_mat = _make_model_mat(source)
				_core_mat.set_shader_parameter(&"emissive_enabled", true)
				_core_mat.set_shader_parameter(&"emissive_color", AMBER)
				_core_mat.set_shader_parameter(&"emissive_energy", CORE_GLOW_IDLE)
				_core_mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
				_core_surface = i
				mat = _core_mat
			elif part_name == "harpoon":
				_harpoon_mat = _make_model_mat(source)
				_harpoon_mat.set_shader_parameter(&"emissive_enabled", true)
				_harpoon_mat.set_shader_parameter(&"emissive_color", PARRY_CYAN)
				_harpoon_mat.set_shader_parameter(&"emissive_energy", 0.0)
				_harpoon_mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
				mat = _harpoon_mat
			else:
				if not shared.has(source):
					shared[source] = _make_model_mat(source)
				mat = shared[source]
			part.set_surface_override_material(i, mat)


func _make_model_mat(source: BaseMaterial3D) -> ShaderMaterial:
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
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	ink.albedo_color = INK
	mat.next_pass = ink
	return mat


## The amber hitbox sits on `lift_core`, centred on the ball. The mesh keeps its own look: the
## weakpoint never repaints it (`apply_amber_material` off); `_sync_core_glow` mirrors the
## weakpoint's hit flash and stagger pulse into the ball's emissive instead.
func _build_core() -> void:
	core = EnemyWeakpoint.new()
	core.name = "LiftCore"
	core.weakpoint_id = CORE_ID
	core.apply_amber_material = false
	core.collision_layer = 4
	core.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit_sphere := SphereShape3D.new()
	hit_sphere.radius = CORE_HIT_RADIUS_M
	shape.shape = hit_sphere
	core.add_child(shape)
	_core_mesh.add_child(core)


## Loads the broken-core glb and fits it into the intact core's pivot (same parent, same
## transform), hidden until the core bursts. The amber glow never applies to it.
func _build_broken_core() -> void:
	var loader: Node3D = GLB_LOADER.new()
	loader.set("glb_path", BROKEN_GLB_PATH)
	loader.set("disable_shadows", false)
	add_child(loader)
	var part := loader.find_child(BROKEN_PART_NAME, true, false) as MeshInstance3D
	if part == null:
		push_error("ScrapKiteVisual: %s has no part %s" % [BROKEN_GLB_PATH, BROKEN_PART_NAME])
		loader.queue_free()
		return
	part.get_parent().remove_child(part)
	loader.queue_free()
	var shared: Dictionary = {}
	for i: int in part.mesh.get_surface_count():
		var source := part.mesh.surface_get_material(i) as BaseMaterial3D
		if source == null:
			continue
		if not shared.has(source):
			shared[source] = _make_model_mat(source)
		part.set_surface_override_material(i, shared[source])
	_core_mesh.get_parent().add_child(part)
	part.name = BROKEN_PART_NAME
	part.transform = _core_mesh.transform
	part.visible = false
	_broken_core = part


func _sync_core_glow() -> void:
	if _core_mat == null or _core_burst or core == null:
		return
	var amber: Object = core.get(&"_amber_material")
	var energy: float = CORE_GLOW_IDLE
	if amber != null:
		var level: float = (amber.get(&"emission_energy_multiplier") as float) - core.base_emission
		var span: float = maxf(core.flash_emission - core.base_emission, 0.01)
		energy = lerpf(CORE_GLOW_IDLE, CORE_GLOW_HIT, clampf(level / span, 0.0, 1.0))
	_core_mat.set_shader_parameter(&"emissive_energy", energy)


func _build_harpoon_tell() -> void:
	_tell = ParryTellScript.new()
	_tell.name = "ParryTell"
	_tell.position = Vector3(0.0, 0.0, HARPOON_TIP_Z + 0.15)
	_tell.glint_size_m = 0.9
	_tell.target_meshes = [_harpoon]
	_harpoon.add_child(_tell)


func _place_harpoon() -> void:
	if _harpoon != null:
		_harpoon.position.z = _harpoon_rest_z + HARPOON_DRAW_M * _draw_back


func _add_wing_hurtbox(pivot: Node3D, tag: String) -> void:
	var hb := Area3D.new()
	hb.name = "WingHurtbox" + tag
	hb.set_script(HurtboxScript)
	hb.collision_layer = 4
	hb.collision_mask = 0
	var obj: Object = hb
	obj.set(&"is_weakpoint", false)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WING_REACH_M, 0.2, 0.95)
	shape.shape = box
	shape.position = Vector3(WING_REACH_M * 0.5 * (-1.0 if tag == "L" else 1.0), 0.0, WING_CENTRE_Z_M)
	hb.add_child(shape)
	pivot.add_child(hb)
