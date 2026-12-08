class_name JackalClawVisual
extends Node3D
## Procedural comic-proportioned placeholder visual rig for Jackal Claw (fodder A).
## Built under `VisualRoot` so `lane:art` can swap in the exported `.glb` cleanly later
## without changing gameplay, AI, or hitbox logic.
##
## Silhouette & palette match `design/refs/concept/fodder-jackal-colour-and-parts.jpg`
## and `kb/art-bible.md`:
## - Hunched wide-shouldered swarmer (~1.65 m tall, ~1.75 m claw-arm span), facing -Z.
## - Magenta-crimson shoulder harness & mechanical piston arms (`#c23a6e` / `#742b44`),
##   dark maroon digitigrade legs (`#3f1f27`), tan torso (`#c99d7a`), dulled ochre mane (`#9a6328`).
## - Distinct hot amber (`#ffb21f`) glowing jackal mask weakpoint at ~1.32 m height.
## - Electric cyan (`#36f0ff`) claw tell via shared `ParryTell` + crescent slash-arc during swipes.

const INK_COLOR := Color("#141012")
const ARMOR_LIT := Color("#c23a6e")
const ARMOR_DARK := Color("#742b44")
const LEG_DARK := Color("#3f1f27")
const SKIN_TAN := Color("#c99d7a")
const MANE_OCHRE := Color("#9a6328")
const CLAW_TEAL := Color("#3f8f8a")
const WEAKPOINT_AMBER := Color("#ffb21f")
const WEAKPOINT_AMBER_EMISSION := Color("#ff7b00")
const PARRY_CYAN := Color("#36f0ff")

var _rig_root: Node3D
var _torso_pivot: Node3D
var _head_pivot: Node3D
var _mask_group: Node3D
var _left_arm_pivot: Node3D
var _right_arm_pivot: Node3D
var _left_leg_pivot: Node3D
var _right_leg_pivot: Node3D
var _left_tell_arc: Node3D
var _right_tell_arc: Node3D
var _left_tell_anchor: Node3D
var _right_tell_anchor: Node3D

var _body_meshes: Array[MeshInstance3D] = []
var _left_claw_meshes: Array[MeshInstance3D] = []
var _right_claw_meshes: Array[MeshInstance3D] = []

var _mat_mask_amber: StandardMaterial3D
var _mat_tell_arc: StandardMaterial3D

var _run_phase: float = 0.0
var _mask_popped: bool = false
var _tell_active: bool = false
var _tell_swipe_index: int = 0
var _tell_progress: float = 0.0
var _strike_active: bool = false
var _strike_swipe_index: int = 0
var _strike_progress: float = 0.0
var _staggered: bool = false
var _dead: bool = false
var _hit_flash_left: float = 0.0


func _ready() -> void:
	_build_rig()


## Returns body meshes for `EnemyBase`'s non-weakpoint hit flash overlay.
func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


## Returns the right claw arm anchor and meshes for Swipe 1's shared `ParryTell`.
func get_right_claw_tell_anchor() -> Node3D:
	return _right_tell_anchor


func get_right_claw_meshes() -> Array[MeshInstance3D]:
	return _right_claw_meshes


## Returns the left claw arm anchor and meshes for Swipe 2's shared `ParryTell`.
func get_left_claw_tell_anchor() -> Node3D:
	return _left_tell_anchor


func get_left_claw_meshes() -> Array[MeshInstance3D]:
	return _left_claw_meshes


## Drives procedural pose animation for rush stride, 2-swipe wind-up/slash, stagger, and death.
func update_pose(delta: float, speed_ratio: float) -> void:
	if _rig_root == null:
		return
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(0.0, _hit_flash_left - delta)

	if _dead:
		_rig_root.position.y = lerpf(_rig_root.position.y, -0.35, minf(1.0, delta * 12.0))
		_rig_root.rotation.x = lerpf(_rig_root.rotation.x, deg_to_rad(-78.0), minf(1.0, delta * 12.0))
		return

	if _staggered:
		_rig_root.position.y = 0.0
		_torso_pivot.rotation = Vector3(deg_to_rad(18.0), 0.0, 0.0)
		_head_pivot.rotation = Vector3(deg_to_rad(12.0), 0.0, 0.0)
		_left_arm_pivot.rotation = Vector3(deg_to_rad(-25.0), deg_to_rad(-35.0), deg_to_rad(42.0))
		_right_arm_pivot.rotation = Vector3(deg_to_rad(-25.0), deg_to_rad(35.0), deg_to_rad(-42.0))
		_left_leg_pivot.rotation.x = deg_to_rad(-10.0)
		_right_leg_pivot.rotation.x = deg_to_rad(10.0)
		_update_tell_visuals()
		return

	if _tell_active:
		var wind: float = clampf(_tell_progress, 0.0, 1.0)
		var ease_wind: float = 1.0 - pow(1.0 - wind, 2.0)
		var side: float = 1.0 if _tell_swipe_index == 1 else -1.0
		_rig_root.position.y = -0.06 * ease_wind
		# Hunched torso twists back to telegraph the heavy wide claw sweep.
		_torso_pivot.rotation = Vector3(
			deg_to_rad(-18.0 - 6.0 * ease_wind),
			deg_to_rad(-26.0 * side * ease_wind),
			deg_to_rad(8.0 * side * ease_wind),
		)
		_head_pivot.rotation = Vector3(deg_to_rad(10.0), deg_to_rad(20.0 * side * ease_wind), 0.0)
		if _tell_swipe_index == 1:
			# Swipe 1: right piston claw raises high and wide above shoulder; left braces low.
			_right_arm_pivot.rotation = Vector3(
				deg_to_rad(-24.0 * ease_wind),
				deg_to_rad(-18.0 * ease_wind),
				deg_to_rad(112.0 * ease_wind),
			)
			_left_arm_pivot.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(10.0), deg_to_rad(-14.0))
		else:
			# Swipe 2: left piston claw raises high and wide above shoulder; right braces low.
			_left_arm_pivot.rotation = Vector3(
				deg_to_rad(-24.0 * ease_wind),
				deg_to_rad(18.0 * ease_wind),
				deg_to_rad(-112.0 * ease_wind),
			)
			_right_arm_pivot.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(-10.0), deg_to_rad(14.0))
		_update_tell_visuals()
		return

	if _strike_active:
		var slash: float = clampf(_strike_progress, 0.0, 1.0)
		var side: float = 1.0 if _strike_swipe_index == 1 else -1.0
		_rig_root.position.y = -0.04
		_torso_pivot.rotation = Vector3(
			deg_to_rad(-26.0),
			deg_to_rad(32.0 * side * slash),
			deg_to_rad(-10.0 * side),
		)
		_head_pivot.rotation = Vector3(deg_to_rad(16.0), deg_to_rad(-18.0 * side * slash), 0.0)
		if _strike_swipe_index == 1:
			_right_arm_pivot.rotation = Vector3(
				deg_to_rad(lerpf(-24.0, 72.0, slash)),
				deg_to_rad(lerpf(-18.0, 42.0, slash)),
				deg_to_rad(lerpf(112.0, -24.0, slash)),
			)
			_left_arm_pivot.rotation = Vector3(deg_to_rad(-18.0), 0.0, deg_to_rad(-18.0))
		else:
			_left_arm_pivot.rotation = Vector3(
				deg_to_rad(lerpf(-24.0, 72.0, slash)),
				deg_to_rad(lerpf(18.0, -42.0, slash)),
				deg_to_rad(lerpf(-112.0, 24.0, slash)),
			)
			_right_arm_pivot.rotation = Vector3(deg_to_rad(-18.0), 0.0, deg_to_rad(18.0))
		_update_tell_visuals()
		return

	# Rush / idle hunched stance.
	_run_phase += delta * lerpf(3.0, 13.0, clampf(speed_ratio, 0.0, 1.0))
	var stride: float = sin(_run_phase) * clampf(speed_ratio, 0.0, 1.0)
	var bob: float = absf(cos(_run_phase)) * 0.07 * clampf(speed_ratio, 0.0, 1.0)
	_rig_root.position.y = bob
	_rig_root.rotation = Vector3.ZERO
	_torso_pivot.rotation = Vector3(
		deg_to_rad(-18.0 - 6.0 * speed_ratio),
		deg_to_rad(stride * 7.0),
		0.0,
	)
	_head_pivot.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(-stride * 5.0), 0.0)
	_left_leg_pivot.rotation.x = deg_to_rad(stride * 30.0)
	_right_leg_pivot.rotation.x = deg_to_rad(-stride * 30.0)
	_left_arm_pivot.rotation = Vector3(deg_to_rad(-12.0 - stride * 14.0), deg_to_rad(6.0), deg_to_rad(14.0))
	_right_arm_pivot.rotation = Vector3(deg_to_rad(-12.0 + stride * 14.0), deg_to_rad(-6.0), deg_to_rad(-14.0))
	_update_tell_visuals()


## Sets the parryable cyan (#36f0ff) swipe telegraph state on the attacking claw arm.
func set_swipe_tell(active: bool, swipe_index: int = 1, progress: float = 0.0) -> void:
	_tell_active = active
	_tell_swipe_index = swipe_index
	_tell_progress = progress
	if active:
		_strike_active = false
	_update_tell_visuals()


## Sets the active claw strike slash state.
func set_swipe_strike(active: bool, swipe_index: int = 1, progress: float = 0.0) -> void:
	_strike_active = active
	_strike_swipe_index = swipe_index
	_strike_progress = progress
	if active:
		_tell_active = false
	_update_tell_visuals()


## Sets parry stagger visual state.
func set_staggered(staggered: bool) -> void:
	_staggered = staggered
	if staggered:
		_tell_active = false
		_strike_active = false
	_update_tell_visuals()


## Plays hit feedback flash on the mask or body.
func trigger_hit_flash(is_weakpoint: bool) -> void:
	_hit_flash_left = Tune.data.enemy_weakpoint_flash_s if is_weakpoint else Tune.data.enemy_body_flash_s
	if is_weakpoint and _mat_mask_amber != null:
		_mat_mask_amber.emission_energy_multiplier = 4.2


## Plays death visual: weakpoint kills pop the amber mask (mask gib).
func play_death(by_weakpoint: bool) -> void:
	_dead = true
	_tell_active = false
	_strike_active = false
	_staggered = false
	if by_weakpoint:
		_mask_popped = true
		if _mask_group != null:
			_mask_group.visible = false
	_update_tell_visuals()


## Returns `true` if the cyan swipe tell visual is currently active.
func is_tell_visible() -> bool:
	return (_left_tell_arc != null and _left_tell_arc.visible) or (_right_tell_arc != null and _right_tell_arc.visible)


func _update_tell_visuals() -> void:
	var cyan_right: bool = (_tell_active and _tell_swipe_index == 1) or (_strike_active and _strike_swipe_index == 1)
	var cyan_left: bool = (_tell_active and _tell_swipe_index == 2) or (_strike_active and _strike_swipe_index == 2)

	if _right_tell_arc != null:
		_right_tell_arc.visible = cyan_right
		var s: float = lerpf(0.85, 1.35, _tell_progress) if _tell_active else 1.25
		_right_tell_arc.scale = Vector3(s, s, s)
	if _left_tell_arc != null:
		_left_tell_arc.visible = cyan_left
		var s: float = lerpf(0.85, 1.35, _tell_progress) if _tell_active else 1.25
		_left_tell_arc.scale = Vector3(s, s, s)

	if _mat_mask_amber != null and not _mask_popped:
		if _hit_flash_left <= 0.0:
			_mat_mask_amber.emission_energy_multiplier = 1.15 if _staggered else 0.55


func _build_rig() -> void:
	var mat_armor := _make_comic_mat(ARMOR_LIT, 0.022)
	var mat_armor_dark := _make_comic_mat(ARMOR_DARK, 0.02)
	var mat_leg := _make_comic_mat(LEG_DARK, 0.022)
	var mat_skin := _make_comic_mat(SKIN_TAN, 0.018)
	var mat_mane := _make_comic_mat(MANE_OCHRE, 0.02)
	var mat_teal_foot := _make_comic_mat(CLAW_TEAL, 0.016)
	var mat_claw := _make_comic_mat(CLAW_TEAL, 0.024)
	var mat_blade := _make_comic_mat(ARMOR_LIT, 0.022)

	_mat_mask_amber = _make_comic_mat(WEAKPOINT_AMBER, 0.026)
	_mat_mask_amber.emission_enabled = true
	_mat_mask_amber.emission = WEAKPOINT_AMBER_EMISSION
	_mat_mask_amber.emission_energy_multiplier = 0.55

	_mat_tell_arc = StandardMaterial3D.new()
	_mat_tell_arc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tell_arc.albedo_color = PARRY_CYAN
	_mat_tell_arc.emission_enabled = true
	_mat_tell_arc.emission = PARRY_CYAN
	_mat_tell_arc.emission_energy_multiplier = 3.6
	_mat_tell_arc.cull_mode = BaseMaterial3D.CULL_DISABLED

	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	# Pelvis / waist anchor.
	_body_meshes.append(_add_box(_rig_root, "Pelvis", Vector3(0.46, 0.22, 0.34), Vector3(0.0, 0.72, 0.04), Vector3.ZERO, mat_armor_dark))

	# Digitigrade legs (left and right).
	_left_leg_pivot = _build_leg("LeftLeg", -0.22, mat_leg, mat_armor_dark, mat_teal_foot)
	_right_leg_pivot = _build_leg("RightLeg", 0.22, mat_leg, mat_armor_dark, mat_teal_foot)
	_rig_root.add_child(_left_leg_pivot)
	_rig_root.add_child(_right_leg_pivot)

	# Hunched torso & wide shoulder harness.
	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, 0.80, 0.02)
	_rig_root.add_child(_torso_pivot)

	_body_meshes.append(_add_box(_torso_pivot, "Abdomen", Vector3(0.42, 0.28, 0.30), Vector3(0.0, 0.14, -0.04), Vector3.ZERO, mat_skin))
	_body_meshes.append(_add_box(_torso_pivot, "ChestPlate", Vector3(0.58, 0.34, 0.40), Vector3(0.0, 0.36, -0.10), Vector3(deg_to_rad(12.0), 0.0, 0.0), mat_armor_dark))
	# Wide crimson shoulder harness yoke (gives the broad hunched silhouette at 10-20 m).
	_body_meshes.append(_add_box(_torso_pivot, "HarnessBack", Vector3(0.86, 0.28, 0.34), Vector3(0.0, 0.50, 0.06), Vector3(deg_to_rad(-10.0), 0.0, 0.0), mat_armor))
	_body_meshes.append(_add_box(_torso_pivot, "ShoulderPadL", Vector3(0.32, 0.24, 0.34), Vector3(-0.52, 0.52, -0.02), Vector3(0.0, 0.0, deg_to_rad(18.0)), mat_armor))
	_body_meshes.append(_add_box(_torso_pivot, "ShoulderPadR", Vector3(0.32, 0.24, 0.34), Vector3(0.52, 0.52, -0.02), Vector3(0.0, 0.0, deg_to_rad(-18.0)), mat_armor))

	# Inner organic arms (tucked close inside the huge mechanical claw harness, per concept).
	_body_meshes.append(_add_box(_torso_pivot, "InnerArmL", Vector3(0.15, 0.44, 0.15), Vector3(-0.38, 0.24, -0.14), Vector3(deg_to_rad(-20.0), 0.0, deg_to_rad(10.0)), mat_skin))
	_body_meshes.append(_add_box(_torso_pivot, "InnerArmR", Vector3(0.15, 0.44, 0.15), Vector3(0.38, 0.24, -0.14), Vector3(deg_to_rad(-20.0), 0.0, deg_to_rad(-10.0)), mat_skin))

	# Head + mane + glowing amber jackal mask weakpoint.
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.52, -0.26)
	_torso_pivot.add_child(_head_pivot)

	# Spiky ochre mane flaring behind head (dulled matte so it frames the glowing amber mask).
	_body_meshes.append(_add_box(_head_pivot, "ManeCenter", Vector3(0.46, 0.42, 0.30), Vector3(0.0, 0.22, 0.20), Vector3(deg_to_rad(-22.0), 0.0, 0.0), mat_mane))
	_body_meshes.append(_add_box(_head_pivot, "ManeSpikeL", Vector3(0.20, 0.38, 0.18), Vector3(-0.22, 0.26, 0.16), Vector3(deg_to_rad(-15.0), 0.0, deg_to_rad(24.0)), mat_mane))
	_body_meshes.append(_add_box(_head_pivot, "ManeSpikeR", Vector3(0.20, 0.38, 0.18), Vector3(0.22, 0.26, 0.16), Vector3(deg_to_rad(-15.0), 0.0, deg_to_rad(-24.0)), mat_mane))

	# Glowing amber (#ffb21f) jackal mask weakpoint (distinct forward snout + brow + tall ears).
	_mask_group = Node3D.new()
	_mask_group.name = "AmberMask"
	_head_pivot.add_child(_mask_group)
	_add_box(_mask_group, "MaskCranium", Vector3(0.36, 0.30, 0.30), Vector3(0.0, 0.04, -0.06), Vector3.ZERO, _mat_mask_amber)
	_add_box(_mask_group, "MaskSnout", Vector3(0.24, 0.20, 0.30), Vector3(0.0, -0.02, -0.26), Vector3(deg_to_rad(8.0), 0.0, 0.0), _mat_mask_amber)
	_add_box(_mask_group, "MaskJaw", Vector3(0.20, 0.10, 0.22), Vector3(0.0, -0.14, -0.20), Vector3(deg_to_rad(-12.0), 0.0, 0.0), _mat_mask_amber)
	_add_box(_mask_group, "MaskEarL", Vector3(0.10, 0.28, 0.10), Vector3(-0.14, 0.28, -0.04), Vector3(deg_to_rad(10.0), 0.0, deg_to_rad(14.0)), _mat_mask_amber)
	_add_box(_mask_group, "MaskEarR", Vector3(0.10, 0.28, 0.10), Vector3(0.14, 0.28, -0.04), Vector3(deg_to_rad(10.0), 0.0, deg_to_rad(-14.0)), _mat_mask_amber)
	# Dark ink visor/eye slits so the mask reads as a fierce jackal face rather than a plain cube.
	var mat_ink := StandardMaterial3D.new()
	mat_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_ink.albedo_color = INK_COLOR
	_add_box(_mask_group, "EyeSlitL", Vector3(0.09, 0.04, 0.04), Vector3(-0.10, 0.06, -0.21), Vector3(0.0, 0.0, deg_to_rad(-18.0)), mat_ink)
	_add_box(_mask_group, "EyeSlitR", Vector3(0.09, 0.04, 0.04), Vector3(0.10, 0.06, -0.21), Vector3(0.0, 0.0, deg_to_rad(18.0)), mat_ink)

	# Huge wide mechanical piston claw-arms mounted off the shoulder harness.
	_left_arm_pivot = _build_claw_arm("LeftClawArm", -1.0, mat_armor, mat_armor_dark, mat_claw, mat_blade, _left_claw_meshes)
	_right_arm_pivot = _build_claw_arm("RightClawArm", 1.0, mat_armor, mat_armor_dark, mat_claw, mat_blade, _right_claw_meshes)
	_torso_pivot.add_child(_left_arm_pivot)
	_torso_pivot.add_child(_right_arm_pivot)

	_left_tell_arc = _left_arm_pivot.get_node("TellArc") as Node3D
	_right_tell_arc = _right_arm_pivot.get_node("TellArc") as Node3D
	_left_tell_anchor = _left_arm_pivot.get_node("ParryTellAnchor") as Node3D
	_right_tell_anchor = _right_arm_pivot.get_node("ParryTellAnchor") as Node3D
	_update_tell_visuals()


func _build_leg(
	leg_name: String,
	x_offset: float,
	mat_leg: StandardMaterial3D,
	mat_knee: StandardMaterial3D,
	mat_claws: StandardMaterial3D,
) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = leg_name
	pivot.position = Vector3(x_offset, 0.72, 0.04)
	# Digitigrade thigh angled forward, shin angled back, clawed paw flat on floor.
	_body_meshes.append(_add_box(pivot, "Thigh", Vector3(0.22, 0.42, 0.24), Vector3(0.0, -0.18, -0.06), Vector3(deg_to_rad(-24.0), 0.0, 0.0), mat_leg))
	_body_meshes.append(_add_box(pivot, "KneeCap", Vector3(0.20, 0.16, 0.16), Vector3(0.0, -0.34, -0.18), Vector3.ZERO, mat_knee))
	_body_meshes.append(_add_box(pivot, "Shin", Vector3(0.17, 0.44, 0.18), Vector3(0.0, -0.50, 0.02), Vector3(deg_to_rad(24.0), 0.0, 0.0), mat_leg))
	_body_meshes.append(_add_box(pivot, "Foot", Vector3(0.22, 0.10, 0.34), Vector3(0.0, -0.67, -0.08), Vector3.ZERO, mat_leg))
	_add_box(pivot, "ToeClaws", Vector3(0.22, 0.08, 0.14), Vector3(0.0, -0.68, -0.26), Vector3.ZERO, mat_claws)
	return pivot


func _build_claw_arm(
	arm_name: String,
	side: float,
	mat_armor: StandardMaterial3D,
	mat_dark: StandardMaterial3D,
	mat_claw: StandardMaterial3D,
	mat_blade: StandardMaterial3D,
	out_claw_meshes: Array[MeshInstance3D],
) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = arm_name
	pivot.position = Vector3(0.62 * side, 0.50, 0.0)
	# Upper mechanical strut flares outward wide (total arm span ~1.75 m).
	_add_box(pivot, "UpperStrut", Vector3(0.22, 0.48, 0.22), Vector3(0.18 * side, -0.12, -0.04), Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(-24.0 * side)), mat_armor)
	_add_box(pivot, "PistonJoint", Vector3(0.24, 0.20, 0.24), Vector3(0.28 * side, -0.34, -0.08), Vector3.ZERO, mat_dark)
	# Forearm hydraulic housing angles down and slightly forward.
	var forearm: MeshInstance3D = _add_box(pivot, "Forearm", Vector3(0.20, 0.56, 0.22), Vector3(0.24 * side, -0.62, -0.22), Vector3(deg_to_rad(-22.0), 0.0, deg_to_rad(10.0 * side)), mat_armor)
	# Claw housing + twin large curved-look blades.
	var housing: MeshInstance3D = _add_box(pivot, "ClawHousing", Vector3(0.24, 0.24, 0.28), Vector3(0.20 * side, -0.92, -0.36), Vector3(deg_to_rad(-25.0), 0.0, 0.0), mat_claw)
	var blade_outer: MeshInstance3D = _add_box(pivot, "BladeOuter", Vector3(0.06, 0.46, 0.14), Vector3(0.27 * side, -1.16, -0.48), Vector3(deg_to_rad(-34.0), 0.0, deg_to_rad(8.0 * side)), mat_blade)
	var blade_inner: MeshInstance3D = _add_box(pivot, "BladeInner", Vector3(0.06, 0.44, 0.14), Vector3(0.13 * side, -1.16, -0.48), Vector3(deg_to_rad(-34.0), 0.0, deg_to_rad(-6.0 * side)), mat_blade)
	out_claw_meshes.append(forearm)
	out_claw_meshes.append(housing)
	out_claw_meshes.append(blade_outer)
	out_claw_meshes.append(blade_inner)

	# Anchor for the shared `ParryTell` starburst glint + cyan limb overlay.
	var tell_anchor := Node3D.new()
	tell_anchor.name = "ParryTellAnchor"
	tell_anchor.position = Vector3(0.20 * side, -1.04, -0.52)
	pivot.add_child(tell_anchor)

	# Electric cyan (#36f0ff) parryable swipe tell: sleek slash ring + twin energy claw flares.
	var tell_group := Node3D.new()
	tell_group.name = "TellArc"
	tell_group.position = Vector3(0.20 * side, -1.04, -0.44)
	tell_group.visible = false

	var ring := MeshInstance3D.new()
	ring.name = "SlashRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.42
	torus.rings = 18
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = _mat_tell_arc
	ring.rotation = Vector3(deg_to_rad(72.0), 0.0, deg_to_rad(25.0 * side))
	tell_group.add_child(ring)

	_add_box(tell_group, "CyanFlareOuter", Vector3(0.08, 0.72, 0.16), Vector3(0.08 * side, -0.18, -0.06), Vector3(deg_to_rad(-34.0), 0.0, deg_to_rad(8.0 * side)), _mat_tell_arc)
	_add_box(tell_group, "CyanFlareInner", Vector3(0.08, 0.68, 0.16), Vector3(-0.08 * side, -0.18, -0.06), Vector3(deg_to_rad(-34.0), 0.0, deg_to_rad(-6.0 * side)), _mat_tell_arc)
	pivot.add_child(tell_group)
	return pivot


func _make_comic_mat(albedo: Color, outline_grow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.92
	mat.metallic = 0.05
	var outline := StandardMaterial3D.new()
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.grow = true
	outline.grow_amount = outline_grow
	outline.albedo_color = INK_COLOR
	mat.next_pass = outline
	return mat


func _add_box(
	parent: Node3D,
	mesh_name: String,
	size: Vector3,
	pos: Vector3,
	rot: Vector3,
	mat: Material,
) -> MeshInstance3D:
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
