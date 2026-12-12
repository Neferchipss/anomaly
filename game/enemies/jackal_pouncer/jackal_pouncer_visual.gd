class_name JackalPouncerVisual
extends JackalClawVisual
## Jackal Pouncer visual: the art lane's `jackal_pouncer.glb` (#377) under `VisualRoot`, posed
## procedurally like the Claw. Rigid parts `body` > `head`, `arm_l`, `arm_r`, `bottle_l`, `bottle_r`,
## plus `leg_l` / `leg_r`, pivots at the joints. Slim indigo-violet, two tall upright back bottles.
## Each bottle mesh sits under an `EnemyWeakpoint` whose capsule hugs it, so shots reach the
## bottles from any side. The sculpt's rest pose is the idle stance; poses are offsets from it.

const GLB_PATH_POUNCER := "res://art/enemies/jackal_pouncer/jackal_pouncer.glb"
const BOTTLE_MATERIAL_NAME := "jackal_bottle"
const BOTTLE_LEFT := &"bottle_left"
const BOTTLE_RIGHT := &"bottle_right"
const CORKSCREW_SPIN_RAD := 22.0
## The idle stance angles the old pose code used; the sculpt rests there, so offsets are relative.
const REST_TORSO_PITCH_DEG := -14.0
const REST_ARM_PITCH_DEG := -12.0
const REST_ARM_ROLL_DEG := 12.0

var _bottles: Dictionary = {} # StringName -> EnemyWeakpoint
var _bottle_meshes: Dictionary = {} # StringName -> MeshInstance3D
var _hip_height_m: float = 0.73
var _crouching: bool = false
var _crouch_progress: float = 0.0
var _leaping: bool = false
var _corkscrew: bool = false
var _spin: float = 0.0


func set_crouch(active: bool, progress: float = 0.0) -> void:
	_crouching = active
	_crouch_progress = progress


func set_leaping(active: bool) -> void:
	_leaping = active


func set_corkscrew() -> void:
	_corkscrew = true
	_crouching = false
	_leaping = false


## Blows the bottle off the back (its mesh hides) and starts a pressure jet where it stood.
func burst_bottle(wp_id: StringName) -> void:
	var bottle: Node3D = _bottles.get(wp_id) as Node3D
	if bottle == null:
		return
	var mesh: MeshInstance3D = _bottle_meshes.get(wp_id) as MeshInstance3D
	if mesh != null:
		mesh.visible = false
	if bottle.get_node_or_null("Jet0") != null:
		return
	var jet_mat := StandardMaterial3D.new()
	jet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jet_mat.albedo_color = Color("#f4efe6")
	for i: int in 4:
		var size: float = 0.10 + 0.05 * float(i)
		var puff := _add_box(bottle, "Jet%d" % i, Vector3(size, size, size),
			Vector3(0.04 * float(i % 2), 0.25 + 0.2 * float(i), 0.0),
			Vector3(0.6 * float(i), 0.8, 0.4), jet_mat)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func update_pose(delta: float, speed_ratio: float) -> void:
	if _rig_root == null:
		return
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(0.0, _hit_flash_left - delta)
		if _hit_flash_left <= 0.0:
			_set_mask_glow(MASK_GLOW_IDLE)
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
	var leg_scale: float = (_hip_height_m + minf(height, 0.0)) / _hip_height_m
	var torso_off: float = torso_pitch - REST_TORSO_PITCH_DEG
	var arm_pitch_off: float = arm_pitch - REST_ARM_PITCH_DEG
	var arm_roll_off: float = arm_roll - REST_ARM_ROLL_DEG
	_torso_pivot.rotation = Vector3(deg_to_rad(torso_off), 0.0, 0.0)
	_head_pivot.rotation = Vector3(deg_to_rad(-torso_off * 0.8), 0.0, 0.0)
	_left_arm_pivot.rotation = Vector3(deg_to_rad(arm_pitch_off), 0.0, deg_to_rad(-arm_roll_off))
	_right_arm_pivot.rotation = Vector3(deg_to_rad(arm_pitch_off), 0.0, deg_to_rad(arm_roll_off))
	var mirrored: float = leg_pitch if _crouching or _leaping or _corkscrew else -leg_pitch
	_left_leg_pivot.rotation.x = deg_to_rad(leg_pitch)
	_right_leg_pivot.rotation.x = deg_to_rad(mirrored)
	for leg: Node3D in [_left_leg_pivot, _right_leg_pivot]:
		leg.scale.y = leg_scale
		leg.position.y = _hip_height_m
	# Keep the stacks standing: undo most of the chest fold.
	for bottle: Node3D in _bottles.values():
		bottle.rotation.x = deg_to_rad(-torso_off * 0.8)


## The Claw's tell arcs don't exist here; the shared `ParryTell` draws the cyan.
func _update_tell_visuals() -> void:
	pass


func _build_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	var model: Node3D = GLB_LOADER.new()
	model.name = "Model"
	model.set("glb_path", GLB_PATH_POUNCER)
	model.set("disable_shadows", false)
	_rig_root.add_child(model)

	var parts := {}
	for part_name: String in ["body", "head", "arm_l", "arm_r", "leg_l", "leg_r", "bottle_l", "bottle_r"]:
		var part := model.find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			push_error("JackalPouncerVisual: %s has no part %s" % [GLB_PATH_POUNCER, part_name])
			_rig_root.queue_free()
			_rig_root = null
			return
		parts[part_name] = part

	EnemyLod.apply(model, "jackal_pouncer", FAR_LOD_TRIS)

	_torso_pivot = parts["body"]
	_head_pivot = parts["head"]
	_left_arm_pivot = parts["arm_l"]
	_right_arm_pivot = parts["arm_r"]
	_left_leg_pivot = parts["leg_l"]
	_right_leg_pivot = parts["leg_r"]
	_hip_height_m = _left_leg_pivot.position.y
	_body_meshes.assign([parts["body"], parts["head"], parts["leg_l"], parts["leg_r"]])
	_left_claw_meshes.assign([parts["arm_l"]])
	_right_claw_meshes.assign([parts["arm_r"]])

	# Per Pouncer, so one Pouncer's bottles flash alone. Both bottles share one amber material.
	var materials: Dictionary = {} # source Material -> ShaderMaterial
	for part: MeshInstance3D in parts.values():
		for i: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			if not materials.has(source):
				materials[source] = _make_bottle_mat(source) if source.resource_name == BOTTLE_MATERIAL_NAME else _make_model_mat(source)
			part.set_surface_override_material(i, materials[source])

	_build_bottle(BOTTLE_LEFT, "BottleL", parts["bottle_l"])
	_build_bottle(BOTTLE_RIGHT, "BottleR", parts["bottle_r"])

	var tell := ParryTell.new()
	tell.name = "ParryTell"
	tell.position = Vector3(0.0, 0.34, -0.5)
	tell.glint_size_m = 0.45
	tell.light_energy = 1.0
	var claw_meshes: Array[MeshInstance3D] = [parts["arm_l"], parts["arm_r"]]
	tell.target_meshes = claw_meshes
	_torso_pivot.add_child(tell)
	make_glint_lazy(tell)


## The glb's amber `jackal_bottle` material: comic shader, ink hull, glows on a hit.
func _make_bottle_mat(source: BaseMaterial3D) -> ShaderMaterial:
	var mat: ShaderMaterial = _make_model_mat(source)
	mat.set_shader_parameter(&"emissive_enabled", true)
	mat.set_shader_parameter(&"emissive_color", WEAKPOINT_AMBER)
	mat.set_shader_parameter(&"emissive_energy", MASK_GLOW_IDLE)
	mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	_mat_mask_amber = mat
	return mat


## An `EnemyWeakpoint` on the bottle mesh: the mesh moves under it, a capsule wraps the bottle.
func _build_bottle(wp_id: StringName, wp_name: String, mesh: MeshInstance3D) -> void:
	var wp := EnemyWeakpoint.new()
	wp.name = wp_name
	wp.weakpoint_id = wp_id
	wp.apply_amber_material = false # the glb's own amber paint is the look
	wp.collision_layer = 4
	wp.collision_mask = 0
	wp.position = mesh.position
	var bounds: AABB = mesh.get_aabb()
	var radius: float = maxf(bounds.size.x, bounds.size.z) * 0.5 + 0.04
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = bounds.size.y + 0.04
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = bounds.get_center()
	wp.add_child(shape)
	var parent: Node = mesh.get_parent()
	parent.add_child(wp)
	mesh.reparent(wp, false)
	mesh.position = Vector3.ZERO
	wp.visual_meshes = [mesh]
	_bottles[wp_id] = wp
	_bottle_meshes[wp_id] = mesh
