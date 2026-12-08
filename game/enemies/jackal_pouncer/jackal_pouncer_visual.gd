class_name JackalPouncerVisual
extends JackalClawVisual
## Greybox Pouncer on the Jackal Claw rig (same pivots, legs, mask head), with the council D-001
## parts swap: no shoulder claw-arms, no mane, two tall upright pressure bottles on the back,
## short forearm claws, indigo-violet armour. Silhouette: slim with two stacks.
## The bottles are `EnemyWeakpoint`s above the body capsule, so shots reach them from any side.

const ARMOUR_VIOLET := Color("#5b45a8")
const ARMOUR_VIOLET_DARK := Color("#35296b")
const LEG_INDIGO := Color("#241d45")
const BOTTLE_LEFT := &"bottle_left"
const BOTTLE_RIGHT := &"bottle_right"
const CORKSCREW_SPIN_RAD := 22.0
## Height of the Claw rig's leg pivots.
const HIP_HEIGHT_M := 0.72

var _body_meshes: Array[MeshInstance3D] = []
var _bottles: Dictionary = {} # StringName -> Node3D
var _crouching: bool = false
var _crouch_progress: float = 0.0
var _leaping: bool = false
var _corkscrew: bool = false
var _spin: float = 0.0


func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


func set_crouch(active: bool, progress: float = 0.0) -> void:
	_crouching = active
	_crouch_progress = progress


func set_leaping(active: bool) -> void:
	_leaping = active


func set_corkscrew() -> void:
	_corkscrew = true
	_crouching = false
	_leaping = false


## Blows the cap off one bottle and starts its pressure jet.
func burst_bottle(wp_id: StringName) -> void:
	var bottle: Node3D = _bottles.get(wp_id) as Node3D
	if bottle == null:
		return
	for part: String in ["Cap", "CapInk"]:
		var node: Node3D = bottle.get_node_or_null(part) as Node3D
		if node != null:
			node.visible = false
	var jet_mat := StandardMaterial3D.new()
	jet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jet_mat.albedo_color = Color("#f4efe6")
	for i: int in 4:
		var size: float = 0.2 + 0.09 * float(i)
		var puff := _add_box(bottle, "Jet%d" % i, Vector3(size, size, size),
			Vector3(0.05 * float(i % 2), 0.48 + 0.24 * float(i), 0.0),
			Vector3(0.6 * float(i), 0.8, 0.4), jet_mat)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func update_pose(delta: float, speed_ratio: float) -> void:
	if _rig_root == null:
		return
	var speed: float = clampf(speed_ratio, 0.0, 1.0)
	var arm_pitch: float = -12.0
	var arm_roll: float = 12.0
	var torso_pitch: float = -14.0
	var leg_pitch: float = 0.0
	var height: float = 0.0
	_rig_root.rotation = Vector3.ZERO
	if _corkscrew:
		_spin += delta * CORKSCREW_SPIN_RAD
		_rig_root.rotation = Vector3(deg_to_rad(-55.0), 0.0, _spin)
		arm_roll = 70.0
		leg_pitch = 25.0
	elif _crouching:
		# Deep crouch: hips drop, chest folds, claws sweep back and out. The bottles stay upright.
		var t: float = 1.0 - pow(1.0 - clampf(_crouch_progress * 1.6, 0.0, 1.0), 2.0)
		height = -0.34 * t
		torso_pitch = -14.0 - 24.0 * t
		arm_pitch = -12.0 - 38.0 * t
		arm_roll = 12.0 + 42.0 * t
		leg_pitch = 32.0 * t
	elif _leaping:
		torso_pitch = -30.0
		arm_pitch = 105.0
		arm_roll = 20.0
		leg_pitch = -40.0
	else:
		_run_phase += delta * lerpf(3.0, 14.0, speed)
		var stride: float = sin(_run_phase) * speed
		height = absf(cos(_run_phase)) * 0.06 * speed
		leg_pitch = stride * 34.0
	_rig_root.position.y = height
	# Shorten the legs by however far the hips dropped, so the feet stay on the floor.
	var leg_scale: float = (HIP_HEIGHT_M + minf(height, 0.0)) / HIP_HEIGHT_M
	_torso_pivot.rotation = Vector3(deg_to_rad(torso_pitch), 0.0, 0.0)
	_head_pivot.rotation = Vector3(deg_to_rad(-torso_pitch * 0.8), 0.0, 0.0)
	_left_arm_pivot.rotation = Vector3(deg_to_rad(arm_pitch), 0.0, deg_to_rad(-arm_roll))
	_right_arm_pivot.rotation = Vector3(deg_to_rad(arm_pitch), 0.0, deg_to_rad(arm_roll))
	var mirrored: float = leg_pitch if _crouching or _leaping or _corkscrew else -leg_pitch
	_left_leg_pivot.rotation.x = deg_to_rad(leg_pitch)
	_right_leg_pivot.rotation.x = deg_to_rad(mirrored)
	for leg: Node3D in [_left_leg_pivot, _right_leg_pivot]:
		leg.scale.y = leg_scale
		leg.position.y = HIP_HEIGHT_M
	# Keep the stacks standing: undo most of the chest fold.
	for bottle: Node3D in _bottles.values():
		bottle.rotation.x = deg_to_rad(-torso_pitch * 0.8)


## The Claw's tell arcs don't exist here; the shared `ParryTell` draws the cyan.
func _update_tell_visuals() -> void:
	pass


func _build_rig() -> void:
	var armour := _make_comic_mat(ARMOUR_VIOLET, 0.022)
	var armour_dark := _make_comic_mat(ARMOUR_VIOLET_DARK, 0.02)
	var leg := _make_comic_mat(LEG_INDIGO, 0.022)
	var skin := _make_comic_mat(SKIN_TAN, 0.018)
	var teal := _make_comic_mat(CLAW_TEAL, 0.016)

	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)
	_add_box(_rig_root, "Pelvis", Vector3(0.34, 0.2, 0.28), Vector3(0.0, 0.72, 0.04), Vector3.ZERO, armour_dark)
	_left_leg_pivot = _build_leg("LeftLeg", -0.17, leg, armour_dark, teal)
	_right_leg_pivot = _build_leg("RightLeg", 0.17, leg, armour_dark, teal)
	_rig_root.add_child(_left_leg_pivot)
	_rig_root.add_child(_right_leg_pivot)

	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, 0.80, 0.02)
	_rig_root.add_child(_torso_pivot)
	_body_meshes.append(_add_box(_torso_pivot, "Abdomen", Vector3(0.30, 0.28, 0.24), Vector3(0.0, 0.14, -0.04), Vector3.ZERO, skin))
	_body_meshes.append(_add_box(_torso_pivot, "ChestPlate", Vector3(0.42, 0.34, 0.32), Vector3(0.0, 0.38, -0.08), Vector3(deg_to_rad(12.0), 0.0, 0.0), armour))
	_body_meshes.append(_add_box(_torso_pivot, "Backpack", Vector3(0.50, 0.30, 0.20), Vector3(0.0, 0.40, 0.17), Vector3.ZERO, armour_dark))

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.56, -0.22)
	_torso_pivot.add_child(_head_pivot)
	# Same jackal head as the Claw, but plain armour: on a Pouncer only the bottles are amber.
	_body_meshes.append(_add_box(_head_pivot, "Cranium", Vector3(0.26, 0.24, 0.26), Vector3(0.0, 0.04, -0.04), Vector3.ZERO, armour))
	_add_box(_head_pivot, "Snout", Vector3(0.16, 0.14, 0.24), Vector3(0.0, -0.01, -0.23), Vector3.ZERO, armour_dark)
	_add_box(_head_pivot, "EarL", Vector3(0.07, 0.20, 0.07), Vector3(-0.09, 0.22, -0.02), Vector3(0.0, 0.0, deg_to_rad(14.0)), armour_dark)
	_add_box(_head_pivot, "EarR", Vector3(0.07, 0.20, 0.07), Vector3(0.09, 0.22, -0.02), Vector3(0.0, 0.0, deg_to_rad(-14.0)), armour_dark)

	var claw_meshes: Array[MeshInstance3D] = []
	_left_arm_pivot = _build_forearm("LeftArm", -1.0, armour, skin, teal, claw_meshes)
	_right_arm_pivot = _build_forearm("RightArm", 1.0, armour, skin, teal, claw_meshes)
	_torso_pivot.add_child(_left_arm_pivot)
	_torso_pivot.add_child(_right_arm_pivot)

	_build_bottle(BOTTLE_LEFT, -0.23, armour_dark)
	_build_bottle(BOTTLE_RIGHT, 0.23, armour_dark)

	var tell := ParryTell.new()
	tell.name = "ParryTell"
	tell.position = Vector3(0.0, 0.34, -0.5)
	tell.glint_size_m = 0.45
	tell.light_energy = 1.0
	tell.target_meshes = claw_meshes
	_torso_pivot.add_child(tell)


func _build_forearm(
	arm_name: String,
	side: float,
	armour: Material,
	skin: Material,
	claw: Material,
	claw_meshes: Array[MeshInstance3D],
) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = arm_name
	pivot.position = Vector3(0.27 * side, 0.46, -0.06)
	_body_meshes.append(_add_box(pivot, "UpperArm", Vector3(0.12, 0.34, 0.13), Vector3(0.03 * side, -0.16, 0.0), Vector3.ZERO, skin))
	_body_meshes.append(_add_box(pivot, "Forearm", Vector3(0.13, 0.34, 0.14), Vector3(0.05 * side, -0.44, -0.08), Vector3(deg_to_rad(-26.0), 0.0, 0.0), armour))
	claw_meshes.append(_add_box(pivot, "ClawOuter", Vector3(0.05, 0.28, 0.09), Vector3(0.09 * side, -0.70, -0.20), Vector3(deg_to_rad(-34.0), 0.0, 0.0), claw))
	claw_meshes.append(_add_box(pivot, "ClawInner", Vector3(0.05, 0.28, 0.09), Vector3(0.01 * side, -0.70, -0.20), Vector3(deg_to_rad(-34.0), 0.0, 0.0), claw))
	return pivot


func _build_bottle(wp_id: StringName, x: float, strap: Material) -> void:
	var wp := EnemyWeakpoint.new()
	wp.name = "BottleL" if wp_id == BOTTLE_LEFT else "BottleR"
	wp.weakpoint_id = wp_id
	wp.position = Vector3(x, 0.50, 0.30)
	wp.collision_layer = 4
	wp.collision_mask = 0

	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.albedo_color = INK_COLOR
	var amber_meshes: Array[MeshInstance3D] = [
		_add_cylinder(wp, "Tank", 0.13, 0.70, 0.35, null),
		_add_cylinder(wp, "Cap", 0.08, 0.14, 0.77, null),
	]
	wp.visual_meshes = amber_meshes
	_add_cylinder(wp, "TankInk", 0.155, 0.75, 0.35, ink)
	_add_cylinder(wp, "CapInk", 0.105, 0.19, 0.77, ink)
	_add_cylinder(wp, "StrapLow", 0.16, 0.08, 0.12, strap)
	_add_cylinder(wp, "StrapHigh", 0.16, 0.08, 0.52, strap)

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.17
	capsule.height = 0.9
	shape.shape = capsule
	shape.position.y = 0.42
	wp.add_child(shape)
	_torso_pivot.add_child(wp)
	_bottles[wp_id] = wp


func _add_cylinder(parent: Node3D, mesh_name: String, radius: float, height: float, y: float, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = mesh_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	inst.mesh = mesh
	inst.material_override = mat
	inst.position.y = y
	parent.add_child(inst)
	return inst
