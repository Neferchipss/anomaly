class_name JackalClawVisual
extends Node3D
## Jackal Claw (fodder A) visual: the art lane's `jackal_claw.glb` under `VisualRoot`, posed
## procedurally. Rigid parts `body` > `head` > `mask`, `claw_l` / `claw_r` under `body`, `leg_l` /
## `leg_r`, pivots at the joints (#340). Gameplay, AI and hitboxes never depend on it.
##
## - Faces -Z, ~1.75 m tall. Hot amber (`#ffb21f`) mask weakpoint.
## - Electric cyan (`#36f0ff`) claw tell via shared `ParryTell` + crescent slash-arc during swipes.
## - The sculpt's rest pose is the hunched ready stance, so poses below are written as
##   whole-stance angles and applied relative to `*_REST_DEG`.
## `JackalPouncerVisual` extends this and still builds primitives with `_add_box` / `_build_leg`.

const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const GLB_PATH := "res://art/enemies/jackal_claw/jackal_claw.glb"
## Farthest-LOD triangle ceiling for the model (#1323, `EnemyLod`).
const FAR_LOD_TRIS := 8000
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const MASK_MATERIAL_NAME := "jackal_mask"
const OUTLINE_GROW_M := 0.012
## Eye + seam glow (#926): the eyes must still read at 20 m, so idle is already warm.
const MASK_GLOW_IDLE := 0.7
const MASK_GLOW_STAGGERED := 1.5
const MASK_GLOW_HIT := 2.4
## Head and mask colours (#926), painted in the head's local space (snout toward -Z, crown up).
## The whole upper head (crown, ears) is crimson, the muzzle is teal, the eyes and seams amber.
const MASK_CROWN_CRIMSON := Color("#c23a6e")
const MASK_PLATE_TEAL := Color("#3f8f8a")
const MASK_ZONE_CROWN := 0
const MASK_ZONE_PLATE := 1
const MASK_ZONE_EYE := 2
const MASK_ZONE_SEAM := 3
## Front-projected paint texture over the head's local x / y box.
const MASK_TEX_X0 := -0.16
const MASK_TEX_X1 := 0.16
const MASK_TEX_Y0 := 0.0
const MASK_TEX_Y1 := 0.30
const MASK_TEX_PX_W := 256
const MASK_TEX_PX_H := 240
## Eyes: almond shapes, centre x (mirrored), centre y, half width, half height.
const MASK_EYE_X := 0.062
const MASK_EYE_Y := 0.145
const MASK_EYE_HALF_W := 0.046
const MASK_EYE_HALF_H := 0.026
## The seam runs along the crown / plate edge and down the nose bridge.
const MASK_SEAM_Y := 0.200
const MASK_SEAM_HALF_M := 0.0055
## Head regions (head local space): above this y, or behind this z, the head is crimson armour.
const HEAD_CROWN_Y := 0.235
const HEAD_SKULL_Z := -0.16
const HEAD_NECK_Y := 0.0

const TORSO_REST_DEG := Vector3(-18.0, 0.0, 0.0)
const HEAD_REST_DEG := Vector3(14.0, 0.0, 0.0)
const LEFT_ARM_REST_DEG := Vector3(-12.0, 6.0, 14.0)
const RIGHT_ARM_REST_DEG := Vector3(-12.0, -6.0, -14.0)
## Where the blades are, relative to the claw's shoulder pivot (right side; X mirrors).
const CLAW_TIP_OFFSET := Vector3(0.27, -0.95, -0.50)

const INK_COLOR := Color("#141012")
const SKIN_TAN := Color("#c99d7a")
const CLAW_TEAL := Color("#3f8f8a")
const WEAKPOINT_AMBER := Color("#ffb21f")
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

var _mat_mask_amber: ShaderMaterial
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


# Shared across Claws so a spawn doesn't rebuild paint or meshes (about 45 ms).
static var _mask_tex_cache: Array[Texture2D] = []
static var _head_palette_tex: Texture2D = null
static var _reuv_cache: Dictionary = {} # source ArrayMesh -> re-UV'd ArrayMesh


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
		_pose(_torso_pivot, TORSO_REST_DEG, Vector3(18.0, 0.0, 0.0))
		_pose(_head_pivot, HEAD_REST_DEG, Vector3(12.0, 0.0, 0.0))
		_pose(_left_arm_pivot, LEFT_ARM_REST_DEG, Vector3(-25.0, -35.0, 42.0))
		_pose(_right_arm_pivot, RIGHT_ARM_REST_DEG, Vector3(-25.0, 35.0, -42.0))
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
		_pose(_torso_pivot, TORSO_REST_DEG, Vector3(
			-18.0 - 6.0 * ease_wind,
			-26.0 * side * ease_wind,
			8.0 * side * ease_wind,
		))
		_pose(_head_pivot, HEAD_REST_DEG, Vector3(10.0, 20.0 * side * ease_wind, 0.0))
		if _tell_swipe_index == 1:
			# Swipe 1: right piston claw raises high and wide above shoulder; left braces low.
			_pose(_right_arm_pivot, RIGHT_ARM_REST_DEG, Vector3(
				-24.0 * ease_wind,
				-18.0 * ease_wind,
				112.0 * ease_wind,
			))
			_pose(_left_arm_pivot, LEFT_ARM_REST_DEG, Vector3(18.0, 10.0, -14.0))
		else:
			# Swipe 2: left piston claw raises high and wide above shoulder; right braces low.
			_pose(_left_arm_pivot, LEFT_ARM_REST_DEG, Vector3(
				-24.0 * ease_wind,
				18.0 * ease_wind,
				-112.0 * ease_wind,
			))
			_pose(_right_arm_pivot, RIGHT_ARM_REST_DEG, Vector3(18.0, -10.0, 14.0))
		_update_tell_visuals()
		return

	if _strike_active:
		var slash: float = clampf(_strike_progress, 0.0, 1.0)
		var side: float = 1.0 if _strike_swipe_index == 1 else -1.0
		_rig_root.position.y = -0.04
		_pose(_torso_pivot, TORSO_REST_DEG, Vector3(
			-26.0,
			32.0 * side * slash,
			-10.0 * side,
		))
		_pose(_head_pivot, HEAD_REST_DEG, Vector3(16.0, -18.0 * side * slash, 0.0))
		if _strike_swipe_index == 1:
			_pose(_right_arm_pivot, RIGHT_ARM_REST_DEG, Vector3(
				lerpf(-24.0, 72.0, slash),
				lerpf(-18.0, 42.0, slash),
				lerpf(112.0, -24.0, slash),
			))
			_pose(_left_arm_pivot, LEFT_ARM_REST_DEG, Vector3(-18.0, 0.0, -18.0))
		else:
			_pose(_left_arm_pivot, LEFT_ARM_REST_DEG, Vector3(
				lerpf(-24.0, 72.0, slash),
				lerpf(18.0, -42.0, slash),
				lerpf(-112.0, 24.0, slash),
			))
			_pose(_right_arm_pivot, RIGHT_ARM_REST_DEG, Vector3(-18.0, 0.0, 18.0))
		_update_tell_visuals()
		return

	# Rush / idle hunched stance.
	_run_phase += delta * lerpf(3.0, 13.0, clampf(speed_ratio, 0.0, 1.0))
	var stride: float = sin(_run_phase) * clampf(speed_ratio, 0.0, 1.0)
	var bob: float = absf(cos(_run_phase)) * 0.07 * clampf(speed_ratio, 0.0, 1.0)
	_rig_root.position.y = bob
	_rig_root.rotation = Vector3.ZERO
	_pose(_torso_pivot, TORSO_REST_DEG, Vector3(
		-18.0 - 6.0 * speed_ratio,
		stride * 7.0,
		0.0,
	))
	_pose(_head_pivot, HEAD_REST_DEG, Vector3(14.0, -stride * 5.0, 0.0))
	_left_leg_pivot.rotation.x = deg_to_rad(stride * 30.0)
	_right_leg_pivot.rotation.x = deg_to_rad(-stride * 30.0)
	_pose(_left_arm_pivot, LEFT_ARM_REST_DEG, Vector3(-12.0 - stride * 14.0, 6.0, 14.0))
	_pose(_right_arm_pivot, RIGHT_ARM_REST_DEG, Vector3(-12.0 + stride * 14.0, -6.0, -14.0))
	_update_tell_visuals()


## Keeps a `ParryTell`'s glint quad out of the scene's draw items while the tell is idle (#1233):
## the quad mesh is only held between `tell_started` and `tell_ended`. Packs of Claws and Pouncers
## stay at the 16-item enemy budget; the glint itself looks and animates exactly as before.
static func make_glint_lazy(tell: ParryTell) -> void:
	if tell.is_node_ready():
		_hold_glint_only_while_active(tell)
	else:
		tell.ready.connect(_hold_glint_only_while_active.bind(tell), CONNECT_ONE_SHOT)


static func _hold_glint_only_while_active(tell: ParryTell) -> void:
	var glint := tell.get_node_or_null("ParryGlint") as MeshInstance3D
	if glint == null:
		return
	var quad: Mesh = glint.mesh
	if not tell.is_active():
		glint.mesh = null
	tell.tell_started.connect(func(_duration_s: float) -> void: glint.mesh = quad)
	tell.tell_ended.connect(func(_completed: bool) -> void: glint.mesh = null)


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
	if is_weakpoint:
		_set_mask_glow(MASK_GLOW_HIT)


## Plays death visual: weakpoint kills pop the amber mask and, with gore on, gib the head.
func play_death(by_weakpoint: bool) -> void:
	_dead = true
	_tell_active = false
	_strike_active = false
	_staggered = false
	if by_weakpoint:
		_mask_popped = true
		if _mask_group != null:
			_mask_group.visible = false
			if Tune.data.gore_enabled:
				_head_pivot.visible = false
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
			_set_mask_glow(MASK_GLOW_STAGGERED if _staggered else MASK_GLOW_IDLE)


func _set_mask_glow(energy: float) -> void:
	if _mat_mask_amber != null:
		_mat_mask_amber.set_shader_parameter(&"emissive_energy", energy)


## Applies a whole-stance pose (degrees) to a part whose sculpted rest already holds `rest_deg`.
func _pose(part: Node3D, rest_deg: Vector3, stance_deg: Vector3) -> void:
	var offset: Vector3 = stance_deg - rest_deg
	part.rotation = Vector3(deg_to_rad(offset.x), deg_to_rad(offset.y), deg_to_rad(offset.z))


func _build_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	var model: Node3D = GLB_LOADER.new()
	model.name = "Model"
	model.set("glb_path", GLB_PATH)
	model.set("disable_shadows", false)
	_rig_root.add_child(model)

	var parts: Array[MeshInstance3D] = []
	for part_name: String in ["body", "head", "mask", "claw_l", "claw_r", "leg_l", "leg_r"]:
		var part := model.find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			push_error("JackalClawVisual: %s has no part %s" % [GLB_PATH, part_name])
			_rig_root.queue_free()
			_rig_root = null
			return
		parts.append(part)

	EnemyLod.apply(model, "jackal_claw", FAR_LOD_TRIS)

	_torso_pivot = parts[0]
	_head_pivot = parts[1]
	_mask_group = parts[2]
	_left_arm_pivot = parts[3]
	_right_arm_pivot = parts[4]
	_left_leg_pivot = parts[5]
	_right_leg_pivot = parts[6]
	_body_meshes.assign([parts[0], parts[1], parts[5], parts[6]])
	_left_claw_meshes.assign([parts[3]])
	_right_claw_meshes.assign([parts[4]])

	_reuv_mesh(parts[2], func(v: Vector3, _c: Vector3) -> Vector2: return mask_uv(v))
	_reuv_mesh(parts[1], func(_v: Vector3, c: Vector3) -> Vector2:
		var zone: int = head_zone_for(c)
		return Vector2((float(zone) if zone <= MASK_ZONE_PLATE else 2.0) / 3.0 + 1.0 / 6.0, 0.5))

	# Per Claw, so one mask flashes alone.
	var materials: Dictionary = {} # source Material -> ShaderMaterial
	for part: MeshInstance3D in parts:
		for i: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			if part == parts[1]:
				part.set_surface_override_material(i, _make_head_mat(source))
				continue
			if not materials.has(source):
				materials[source] = _make_model_mat(source)
			part.set_surface_override_material(i, materials[source])

	_mat_tell_arc = StandardMaterial3D.new()
	_mat_tell_arc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tell_arc.albedo_color = PARRY_CYAN
	_mat_tell_arc.emission_enabled = true
	_mat_tell_arc.emission = PARRY_CYAN
	_mat_tell_arc.emission_energy_multiplier = 3.6
	_mat_tell_arc.cull_mode = BaseMaterial3D.CULL_DISABLED

	_left_tell_anchor = _add_tell_anchor(_left_arm_pivot, -1.0)
	_right_tell_anchor = _add_tell_anchor(_right_arm_pivot, 1.0)
	_left_tell_arc = _add_tell_arc(_left_arm_pivot, -1.0)
	_right_tell_arc = _add_tell_arc(_right_arm_pivot, 1.0)
	_update_tell_visuals()


## The head under the comic shader: crimson crown and skull, teal muzzle, tan neck (palette UVs).
func _make_head_mat(source: BaseMaterial3D) -> ShaderMaterial:
	var mat: ShaderMaterial = _make_model_mat(source)
	if _head_palette_tex == null:
		var palette := Image.create(3, 1, false, Image.FORMAT_RGB8)
		palette.set_pixel(0, 0, MASK_CROWN_CRIMSON)
		palette.set_pixel(1, 0, MASK_PLATE_TEAL)
		palette.set_pixel(2, 0, SKIN_TAN)
		_head_palette_tex = ImageTexture.create_from_image(palette)
	mat.set_shader_parameter(&"albedo_color", Color.WHITE)
	mat.set_shader_parameter(&"albedo_texture", _head_palette_tex)
	return mat


## The glb's painted material under the shared comic shader, with an ink hull.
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
	if source.resource_name == MASK_MATERIAL_NAME:
		var zones: Array[Texture2D] = mask_textures()
		mat.set_shader_parameter(&"albedo_color", Color.WHITE)
		mat.set_shader_parameter(&"albedo_texture", zones[0])
		mat.set_shader_parameter(&"emissive_mask", zones[1])
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", WEAKPOINT_AMBER)
		mat.set_shader_parameter(&"emissive_energy", MASK_GLOW_IDLE)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
		_mat_mask_amber = mat
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	ink.albedo_color = INK_COLOR
	mat.next_pass = ink
	return mat


## Paint zone at a point of the head's front view (x, y in the head's local space).
static func mask_zone_at(x: float, y: float) -> int:
	var ex: float = (absf(x) - MASK_EYE_X) / MASK_EYE_HALF_W
	# Slanted almond: the outer corner sits higher than the inner one.
	var ey: float = (y - MASK_EYE_Y - (absf(x) - MASK_EYE_X) * 0.35) / MASK_EYE_HALF_H
	if ex * ex + ey * ey <= 1.0:
		return MASK_ZONE_EYE
	if absf(y - MASK_SEAM_Y) < MASK_SEAM_HALF_M:
		return MASK_ZONE_SEAM
	if absf(x) < MASK_SEAM_HALF_M and y < MASK_SEAM_Y and y > 0.075:
		return MASK_ZONE_SEAM
	return MASK_ZONE_CROWN if y > MASK_SEAM_Y else MASK_ZONE_PLATE


## UV of a head-space point in the paint texture.
static func mask_uv(p: Vector3) -> Vector2:
	return Vector2((p.x - MASK_TEX_X0) / (MASK_TEX_X1 - MASK_TEX_X0), 1.0 - (p.y - MASK_TEX_Y0) / (MASK_TEX_Y1 - MASK_TEX_Y0))


static func mask_zone_colour(zone: int) -> Color:
	match zone:
		MASK_ZONE_CROWN:
			return MASK_CROWN_CRIMSON
		MASK_ZONE_PLATE:
			return MASK_PLATE_TEAL
	return WEAKPOINT_AMBER


## The paint textures, built once and shared by every Claw (each Claw keeps its own material).
static func mask_textures() -> Array[Texture2D]:
	if _mask_tex_cache.is_empty():
		_mask_tex_cache = _make_mask_textures()
	return _mask_tex_cache


## Albedo and emission paint of the mask, one pixel per mm-ish of the head's front view.
static func _make_mask_textures() -> Array[Texture2D]:
	var albedo := Image.create(MASK_TEX_PX_W, MASK_TEX_PX_H, false, Image.FORMAT_RGB8)
	var glow := Image.create(MASK_TEX_PX_W, MASK_TEX_PX_H, false, Image.FORMAT_RGB8)
	for py: int in MASK_TEX_PX_H:
		for px: int in MASK_TEX_PX_W:
			var x: float = lerpf(MASK_TEX_X0, MASK_TEX_X1, (float(px) + 0.5) / float(MASK_TEX_PX_W))
			var y: float = lerpf(MASK_TEX_Y1, MASK_TEX_Y0, (float(py) + 0.5) / float(MASK_TEX_PX_H))
			var zone: int = mask_zone_at(x, y)
			albedo.set_pixel(px, py, mask_zone_colour(zone))
			glow.set_pixel(px, py, Color.WHITE if zone >= MASK_ZONE_EYE else Color.BLACK)
	return [ImageTexture.create_from_image(albedo), ImageTexture.create_from_image(glow)]


## Head part of a head-space point: crimson crown / skull, teal muzzle, tan neck.
static func head_zone_for(c: Vector3) -> int:
	if c.y > HEAD_CROWN_Y or (c.z > HEAD_SKULL_Z and c.y > HEAD_NECK_Y):
		return MASK_ZONE_CROWN
	if c.z > HEAD_SKULL_Z:
		return MASK_ZONE_SEAM + 1 # neck skin
	return MASK_ZONE_PLATE


## Rebuilds a mesh with per-vertex UVs from `uv_for(vertex, triangle centroid)`.
func _reuv_mesh(mi: MeshInstance3D, uv_for: Callable) -> void:
	var src: ArrayMesh = mi.mesh as ArrayMesh
	if src == null or src.get_surface_count() == 0:
		return
	if _reuv_cache.has(src):
		mi.mesh = _reuv_cache[src]
		return
	var arr: Array = src.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		idx = PackedInt32Array(range(verts.size()))
	var off: Vector3 = mi.position if mi.name == &"mask" else Vector3.ZERO
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_uv := PackedVector2Array()
	for t: int in idx.size() / 3:
		var a: int = idx[t * 3]
		var b: int = idx[t * 3 + 1]
		var c: int = idx[t * 3 + 2]
		var centre: Vector3 = (verts[a] + verts[b] + verts[c]) / 3.0 + off
		for i: int in [a, b, c]:
			out_v.append(verts[i])
			out_n.append(norms[i] if norms.size() > i else Vector3.UP)
			out_uv.append(uv_for.call(verts[i] + off, centre))
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_v
	out[Mesh.ARRAY_NORMAL] = out_n
	out[Mesh.ARRAY_TEX_UV] = out_uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, src.surface_get_material(0))
	_reuv_cache[src] = mesh
	mi.mesh = mesh


## Anchor for the shared `ParryTell` starburst glint.
func _add_tell_anchor(claw: Node3D, side: float) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = "ParryTellAnchor"
	anchor.position = CLAW_TIP_OFFSET * Vector3(side, 1.0, 1.0)
	claw.add_child(anchor)
	return anchor


## Electric cyan (#36f0ff) slash ring around the blades while the swipe can be parried.
func _add_tell_arc(claw: Node3D, side: float) -> Node3D:
	var group := Node3D.new()
	group.name = "TellArc"
	group.position = CLAW_TIP_OFFSET * Vector3(side, 1.0, 1.0)
	group.visible = false
	var ring := MeshInstance3D.new()
	ring.name = "SlashRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.40
	torus.rings = 18
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = _mat_tell_arc
	ring.rotation = Vector3(deg_to_rad(72.0), 0.0, deg_to_rad(25.0 * side))
	group.add_child(ring)
	claw.add_child(group)
	return group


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
