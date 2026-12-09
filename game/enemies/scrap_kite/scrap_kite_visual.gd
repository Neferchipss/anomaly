class_name ScrapKiteVisual
extends Node3D
## Greybox Scrap Kite: a junk carrion bird made of rigid parts only (no cloth, no skeleton).
## Near-black sail plates on bone ribs, hinged at the body and again halfway out, rust joints, one
## harpoon under the chin, and the amber lift core slung below on two struts. Amber appears only on
## the core (`EnemyWeakpoint`); cyan appears only in the harpoon tell (`ParryTell` + the lit head).
## The pose, not a clip, carries the state: raised V while drifting, flat and wide for the throw,
## drooped while reeling in, one wing folded in the crash.

const HurtboxScript := preload("res://combat/hurtbox.gd")
const ParryTellScript := preload("res://enemies/base/parry_tell.gd")

const SAIL := Color("#312b2d")
const RIB_BONE := Color("#d8cfc0")
const RUST := Color("#956544")
const IRON := Color("#4a4144")
const INK := Color("#141012")
const PARRY_CYAN := Color("#36f0ff")
const CORE_ID := &"lift_core"

const INNER_WING_M := 0.5
const OUTER_WING_M := 0.45
const HINGE_X_M := 0.3
const CORE_DROP_M := 0.65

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
var _wing_pivots: Array[Node3D] = []
var _outer_pivots: Array[Node3D] = []
var _body_meshes: Array[MeshInstance3D] = []
var _harpoon: Node3D
var _harpoon_head: MeshInstance3D
var _harpoon_meshes: Array[MeshInstance3D] = []
var _head_material: StandardMaterial3D
var _head_cyan_material: StandardMaterial3D
var _tell: ParryTellScript
var _draw_back: float = 0.0


func _ready() -> void:
	_build()
	update_pose(0.0, 0.0)


func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


## Where the harpoon leaves the Kite (world space).
func get_muzzle() -> Vector3:
	return _harpoon_head.global_position if _harpoon_head != null else global_position


func get_harpoon_meshes() -> Array[MeshInstance3D]:
	return _harpoon_meshes


func get_tell() -> ParryTellScript:
	return _tell


func get_core_world_position() -> Vector3:
	return core.global_position if core != null else global_position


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


## Cyan head and a drawn-back shaft while the throw is wound up.
func set_harpoon_lit(lit: bool) -> void:
	if _harpoon_head != null:
		_harpoon_head.material_override = _head_cyan_material if lit else _head_material
	if not lit:
		_draw_back = 0.0
		if _harpoon != null:
			_harpoon.position.z = -0.5


func set_draw_back(t: float) -> void:
	_draw_back = clampf(t, 0.0, 1.0)
	if _harpoon != null:
		_harpoon.position.z = -0.5 + 0.3 * _draw_back


func update_pose(delta: float, _speed_ratio: float) -> void:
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


## Flashes and dims the core after it bursts: the amber ball goes dark ink.
func burst_core() -> void:
	if core == null:
		return
	core.apply_amber_material = false
	for mesh: MeshInstance3D in core.visual_meshes:
		if is_instance_valid(mesh):
			mesh.material_override = _make_flat(INK)
			mesh.material_overlay = null


func _build() -> void:
	var sail := _make_part(SAIL, 0.0)
	var bone := _make_part(RIB_BONE, 0.012)
	var rust := _make_part(RUST, 0.012)
	var iron := _make_part(IRON, 0.012)

	_body_meshes.append(_add_box(self, "Body", Vector3(0.46, 0.3, 1.3), Vector3.ZERO, Vector3.ZERO, iron))
	_body_meshes.append(_add_box(self, "Neck", Vector3(0.2, 0.2, 0.34), Vector3(0.0, 0.03, -0.78), Vector3(deg_to_rad(18.0), 0.0, 0.0), iron))
	_body_meshes.append(_add_prism(self, "Beak", Vector3(0.16, 0.34, 0.14), Vector3(0.0, -0.02, -1.05), Vector3(deg_to_rad(-90.0), 0.0, 0.0), bone))
	_body_meshes.append(_add_box(self, "TailPlate", Vector3(0.34, 0.04, 0.5), Vector3(0.0, 0.05, 0.85), Vector3(deg_to_rad(-8.0), 0.0, 0.0), sail))
	_add_box(self, "WinchDrum", Vector3(0.3, 0.14, 0.16), Vector3(0.0, 0.2, -0.1), Vector3.ZERO, rust)
	_add_box(self, "SpineRib", Vector3(0.06, 0.05, 1.2), Vector3(0.0, 0.17, 0.1), Vector3.ZERO, bone)

	for side: int in 2:
		var s: float = -1.0 if side == 0 else 1.0
		var tag: String = "L" if side == 0 else "R"
		var pivot := Node3D.new()
		pivot.name = "Wing" + tag
		pivot.position = Vector3(HINGE_X_M * s, 0.1, 0.0)
		add_child(pivot)
		_wing_pivots.append(pivot)
		_body_meshes.append(_add_box(pivot, "InnerPlate", Vector3(INNER_WING_M, 0.05, 0.95), Vector3(INNER_WING_M * 0.5 * s, 0.0, 0.0), Vector3.ZERO, sail))
		_add_box(pivot, "InnerRib", Vector3(INNER_WING_M, 0.05, 0.05), Vector3(INNER_WING_M * 0.5 * s, 0.045, -0.4), Vector3.ZERO, bone)
		_add_box(pivot, "InnerRibB", Vector3(INNER_WING_M, 0.05, 0.05), Vector3(INNER_WING_M * 0.5 * s, 0.045, 0.4), Vector3.ZERO, bone)
		_add_box(pivot, "Hinge", Vector3(0.1, 0.1, 0.16), Vector3.ZERO, Vector3.ZERO, rust)
		var outer := Node3D.new()
		outer.name = "Outer"
		outer.position = Vector3(INNER_WING_M * s, 0.0, 0.0)
		pivot.add_child(outer)
		_outer_pivots.append(outer)
		_body_meshes.append(_add_box(outer, "OuterPlate", Vector3(OUTER_WING_M, 0.04, 0.72), Vector3(OUTER_WING_M * 0.5 * s, 0.0, 0.1), Vector3.ZERO, sail))
		_add_box(outer, "OuterRib", Vector3(OUTER_WING_M, 0.05, 0.05), Vector3(OUTER_WING_M * 0.5 * s, 0.04, -0.2), Vector3.ZERO, bone)
		_add_box(outer, "ElbowJoint", Vector3(0.09, 0.09, 0.14), Vector3.ZERO, Vector3.ZERO, rust)
		# Ragged notches: two dark wedges bitten out of the trailing edge look like plates, not cloth.
		_add_prism(outer, "Notch", Vector3(0.14, 0.16, 0.05), Vector3(OUTER_WING_M * 0.35 * s, 0.0, 0.5), Vector3(deg_to_rad(-90.0), 0.0, 0.0), bone)
		_add_wing_hurtbox(pivot, tag)

	_build_core(rust)
	_build_harpoon(iron, bone)


func _build_core(strut_mat: Material) -> void:
	for x: float in [-0.1, 0.1]:
		_add_box(self, "Strut", Vector3(0.05, 0.42, 0.05), Vector3(x, -0.34, 0.1), Vector3(0.0, 0.0, deg_to_rad(-x * 90.0)), strut_mat)
	core = EnemyWeakpoint.new()
	core.name = "LiftCore"
	core.weakpoint_id = CORE_ID
	core.position = Vector3(0.0, -CORE_DROP_M, 0.1)
	core.collision_layer = 4
	core.collision_mask = 0
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	sphere.radial_segments = 16
	sphere.rings = 8
	var ball := MeshInstance3D.new()
	ball.name = "CoreBall"
	ball.mesh = sphere
	core.add_child(ball)
	core.visual_meshes = [ball]
	# Ink ring so the amber ball reads against the orange sky.
	var ink := MeshInstance3D.new()
	ink.name = "CoreInk"
	var ink_sphere := SphereMesh.new()
	ink_sphere.radius = 0.35
	ink_sphere.height = 0.7
	ink_sphere.radial_segments = 16
	ink_sphere.rings = 8
	ink.mesh = ink_sphere
	var ink_mat := StandardMaterial3D.new()
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	ink_mat.albedo_color = INK
	ink.material_override = ink_mat
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.add_child(ink)
	var shape := CollisionShape3D.new()
	var hit_sphere := SphereShape3D.new()
	hit_sphere.radius = 0.35
	shape.shape = hit_sphere
	core.add_child(shape)
	add_child(core)


func _build_harpoon(iron: Material, bone: Material) -> void:
	_harpoon = Node3D.new()
	_harpoon.name = "Harpoon"
	_harpoon.position = Vector3(0.0, -0.2, -0.5)
	add_child(_harpoon)
	_harpoon_meshes.append(_add_box(_harpoon, "Shaft", Vector3(0.05, 0.05, 1.0), Vector3(0.0, 0.0, -0.1), Vector3.ZERO, iron))
	_harpoon_meshes.append(_add_box(_harpoon, "Fletch", Vector3(0.16, 0.02, 0.2), Vector3(0.0, 0.0, 0.35), Vector3.ZERO, bone))
	_head_material = _make_part(IRON, 0.015)
	_head_cyan_material = _make_flat(PARRY_CYAN)
	_harpoon_head = _add_prism(_harpoon, "Head", Vector3(0.3, 0.3, 0.12), Vector3(0.0, 0.0, -0.72), Vector3(deg_to_rad(-90.0), 0.0, 0.0), _head_material)
	_harpoon_meshes.append(_harpoon_head)
	_tell = ParryTellScript.new()
	_tell.name = "ParryTell"
	_tell.position = Vector3(0.0, 0.0, -0.72)
	_tell.glint_size_m = 0.9
	_tell.target_meshes = [_harpoon_head]
	_harpoon.add_child(_tell)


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
	box.size = Vector3(INNER_WING_M + OUTER_WING_M, 0.2, 0.95)
	shape.shape = box
	shape.position.x = (INNER_WING_M + OUTER_WING_M) * 0.5 * (-1.0 if tag == "L" else 1.0)
	hb.add_child(shape)
	pivot.add_child(hb)


func _make_part(colour: Color, outline: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.9
	if outline > 0.0:
		var edge := StandardMaterial3D.new()
		edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		edge.cull_mode = BaseMaterial3D.CULL_FRONT
		edge.grow = true
		edge.grow_amount = outline
		edge.albedo_color = INK
		mat.next_pass = edge
	return mat


func _make_flat(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = colour
	var edge := StandardMaterial3D.new()
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.cull_mode = BaseMaterial3D.CULL_FRONT
	edge.grow = true
	edge.grow_amount = 0.02
	edge.albedo_color = INK
	mat.next_pass = edge
	return mat


func _add_box(parent: Node3D, mesh_name: String, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = mesh_name
	var box := BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	parent.add_child(inst)
	return inst


func _add_prism(parent: Node3D, mesh_name: String, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = mesh_name
	var prism := PrismMesh.new()
	prism.size = size
	inst.mesh = prism
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	parent.add_child(inst)
	return inst
