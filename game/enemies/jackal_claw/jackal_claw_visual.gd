class_name JackalClawVisual
extends Node3D
## Jackal Claw (fodder A) visual: the rigged `jackal_claw_rigged_runtime.glb` (#954) under
## `VisualRoot`, driven by an `AnimationTree` (#955). The game's timing drives the clips: idle and run
## blended by speed, `claw_combo` seeked from the swipe progress, the 1.5 s parry stagger, the two
## deaths and a one-shot flinch. The mane's 17 locks swing on a `SpringBoneSimulator3D`. At load the
## one skinned body mesh is split once (cached) into `body`, `head`, `mask`, `claw_l` and `claw_r`
## so the hit flash, the tells, the mask paint and the mask pop keep working.
## Gameplay, AI and hitboxes never depend on it.
##
## - Faces -Z, ~1.75 m tall. Hot amber (`#ffb21f`) mask weakpoint.
## - Electric cyan (`#36f0ff`) claw tell via shared `ParryTell` + crescent slash-arc during swipes.
## `JackalPouncerVisual` extends this, so names declared here must not be redeclared there.

const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const GLB_PATH := "res://art/enemies/jackal_claw/jackal_claw_rigged_runtime.glb"
## Farthest-LOD triangle ceiling for the model (#1323, `EnemyLod`).
const FAR_LOD_TRIS := 8000
## The Claw itself stays lower, so a full Level 1 wave fits its arena budget (test_perf_budget).
const CLAW_FAR_LOD_TRIS := 7000
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const MASK_MATERIAL_NAME := "jackal_mask"
const OUTLINE_GROW_M := 0.012
## The mane strands are 1-2 cm thick, so a body-thick ink hull would turn them into a black lump.
const MANE_OUTLINE_GROW_M := 0.003
const MANE_MATERIAL_NAME := "mane_vc"
## Eye + seam glow (#926): the eyes must still read at 20 m, so idle is already warm.
const MASK_GLOW_IDLE := 0.7
const MASK_GLOW_STAGGERED := 1.5
const MASK_GLOW_HIT := 2.4
## Head and mask colours (#926), painted in head space (snout toward -Z, crown up).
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
## Head regions (head space): above this y, or behind this z, the head is crimson armour.
const HEAD_CROWN_Y := 0.235
const HEAD_SKULL_Z := -0.16
const HEAD_NECK_Y := 0.0
## Head-space origin in the rigged mesh's rest pose: the mask paint and head zones are measured from it.
const HEAD_ORIGIN := Vector3(0.0, 1.297, -0.124)
## Vertices above this height (rest pose) that ride the neck or head bone are the head.
const HEAD_MIN_Y := 1.30

## `run` moves its planted feet at this speed (rig config); the clip plays at speed / travel.
const RUN_TRAVEL_MPS := 2.475
const RUN_CLIP_S := 2.0 / 3.0
## `claw_combo` frames (30 fps): the swipes are told on 4-19 and 31-46 and their strikes end the
## overshoot at 23 and 50. After swipe 1 the clip waits at 31, after swipe 2 it recovers to 66.
const CLAW_FPS := 30.0
const TELL_FRAMES: Array[Vector2] = [Vector2(4.0, 19.0), Vector2(31.0, 46.0)]
const STRIKE_FRAMES: Array[Vector2] = [Vector2(19.0, 23.0), Vector2(46.0, 50.0)]
const FOLLOW_END_FRAMES: Array[float] = [31.0, 66.0]
## Longest the clip waits after swipe 1 for swipe 2 before handing back to locomotion.
const GAP_HOLD_MAX_S := 1.0
## The body is freed 0.6 s after the kill (#755), so the 1.6 s / 1.4 s falls play fast enough to land first.
const DEATH_SPEED := 2.6
const DEATH_WEAKPOINT_SPEED := 2.4
const CLAW_XFADE_S := 0.1
const CLAW_HIT_FADE_S := 0.04
const CLAW_BLEND_RATE := 10.0
const MANE_LOCKS := 17
## The spring bones cost ~0.2 ms per Claw, so only the manes nearest the camera are simulated; the
## rest hold their sculpted shape. With 12 on screen skinning plus mane measured 1.3-1.9 ms (#955).
const MANE_SIM_MAX := 3
const MANE_GROUP := &"jackal_claw_manes"
## The glb is exported flat-shaded (3 vertices per triangle). Vertices at one spot with one colour
## whose normals are within this angle are welded, which cuts what the GPU has to skin.
const WELD_CREASE_DEG := 50.0
## The mane's smallest triangles collapse on this grid (strand tips), so a full Level 1 wave stays
## inside its arena triangle budget (test_perf_budget).
const MANE_CELL_M := 0.016
## The clips hunch further than the old model, dropping the mask out of the `MaskHitbox` (which the
## visual must not move), so this much lean comes back out of the spine after the clip is applied.
const LIFT_BONE := &"spine_01"
const LIFT_IDLE_DEG := 11.0
const LIFT_RUN_DEG := 18.0
const LIFT_ATTACK_DEG := 10.0
## Downward kick on the mane at each run footfall (tools/rig/godot/README.md).
const FOOTFALL_FORCE := Vector3(0.0, -2.5, 0.0)

const INK_COLOR := Color("#141012")
const SKIN_TAN := Color("#c99d7a")
const WEAKPOINT_AMBER := Color("#ffb21f")
const PARRY_CYAN := Color("#36f0ff")

var _rig_root: Node3D
var _mask_group: MeshInstance3D
var _head_mesh: MeshInstance3D
var _mane_mesh: MeshInstance3D
var _left_tell_arc: Node3D
var _right_tell_arc: Node3D
var _left_tell_anchor: Node3D
var _right_tell_anchor: Node3D
var _claw_tree: AnimationTree
var _claw_skeleton: Skeleton3D
var _mane_sim: SpringBoneSimulator3D
var _claw_state: StringName = &"loco"
var _claw_blend: float = 0.0
var _attack_t: float = 0.0
var _follow_swipe: int = 0
var _follow_left: float = 0.0
var _run_t: float = 0.0
var _lift_deg: float = LIFT_IDLE_DEG
var _death_by_weakpoint: bool = false

var _body_meshes: Array[MeshInstance3D] = []
var _left_claw_meshes: Array[MeshInstance3D] = []
var _right_claw_meshes: Array[MeshInstance3D] = []

var _mat_mask_amber: ShaderMaterial
var _mat_tell_arc: StandardMaterial3D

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


# Shared across Claws so a spawn doesn't rebuild paint or meshes.
static var _mask_tex_cache: Array[Texture2D] = []
static var _head_palette_tex: Texture2D = null
## Source mesh -> { part name: ArrayMesh, "palette": Texture2D }.
static var _claw_split_cache: Dictionary = {}


func _ready() -> void:
	_build_rig()


## Returns body meshes for `EnemyBase`'s non-weakpoint hit flash overlay.
func get_body_meshes() -> Array[MeshInstance3D]:
	return _body_meshes


## Returns the right claw tip anchor and meshes for Swipe 1's shared `ParryTell`.
func get_right_claw_tell_anchor() -> Node3D:
	return _right_tell_anchor


func get_right_claw_meshes() -> Array[MeshInstance3D]:
	return _right_claw_meshes


## Returns the left claw tip anchor and meshes for Swipe 2's shared `ParryTell`.
func get_left_claw_tell_anchor() -> Node3D:
	return _left_tell_anchor


func get_left_claw_meshes() -> Array[MeshInstance3D]:
	return _left_claw_meshes


## The animation tree driving the rig (`null` when the model failed to load), for tests and proofs.
func get_animation_tree() -> AnimationTree:
	return _claw_tree


func get_skeleton() -> Skeleton3D:
	return _claw_skeleton


## `loco`, `attack`, `stagger`, `death` or `death_weakpoint`.
func get_animation_state() -> StringName:
	return _claw_state


## Seconds into `claw_combo` that the attack state shows.
func get_attack_time() -> float:
	return _attack_t


## `speed_ratio` is the Claw's speed over its run speed. Steps the tree by `delta` (manual, so a
## paused or headless game agrees).
func update_pose(delta: float, speed_ratio: float) -> void:
	if _rig_root == null or _claw_tree == null:
		return
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(0.0, _hit_flash_left - delta)
	var speed: float = clampf(speed_ratio, 0.0, 1.0)

	var wanted: StringName = _wanted_state(delta)
	if wanted != _claw_state:
		_claw_state = wanted
		_claw_tree.set(&"parameters/state/transition_request", String(wanted))

	var target: float = smoothstep(0.05, 0.6, speed)
	_claw_blend = target if delta <= 0.0 else lerpf(_claw_blend, target, clampf(delta * CLAW_BLEND_RATE, 0.0, 1.0))
	var run_scale: float = speed * Tune.data.jackal_claw_run_speed / RUN_TRAVEL_MPS
	_claw_tree.set(&"parameters/loco/blend_amount", _claw_blend)
	_claw_tree.set(&"parameters/run_speed/scale", run_scale)
	if _claw_state == &"attack":
		# TimeSeek lands on `seek + delta`; ask for the time minus the step so it shows `_attack_t`.
		_claw_tree.set(&"parameters/attack/seek_request", maxf(0.0, _attack_t - delta))
	_claw_tree.advance(delta)
	_lift_mask(delta)
	_tick_mane(delta * run_scale)
	_update_tell_visuals()


## The state the game's hooks ask for; moves `_attack_t` while attacking.
func _wanted_state(delta: float) -> StringName:
	if _dead:
		return &"death_weakpoint" if _death_by_weakpoint else &"death"
	if _staggered:
		return &"stagger"
	if _tell_active:
		var tell: Vector2 = TELL_FRAMES[_tell_swipe_index - 1]
		_attack_t = lerpf(tell.x, tell.y, clampf(_tell_progress, 0.0, 1.0)) / CLAW_FPS
		return &"attack"
	if _strike_active:
		var strike: Vector2 = STRIKE_FRAMES[_strike_swipe_index - 1]
		_attack_t = lerpf(strike.x, strike.y, clampf(_strike_progress, 0.0, 1.0)) / CLAW_FPS
		return &"attack"
	if _follow_swipe > 0:
		var end_s: float = FOLLOW_END_FRAMES[_follow_swipe - 1] / CLAW_FPS
		_attack_t = minf(_attack_t + delta, end_s)
		_follow_left -= delta
		var done: bool = _follow_left <= 0.0 if _follow_swipe == 1 else _attack_t >= end_s
		if not done:
			return &"attack"
		_follow_swipe = 0
	return &"loco"


## Tips the torso back about `LIFT_BONE` so the mask stays on its weakpoint collider. The tree
## rewrites every bone on each advance, so this never accumulates.
func _lift_mask(delta: float) -> void:
	var target: float = 0.0
	match _claw_state:
		&"loco":
			target = lerpf(LIFT_IDLE_DEG, LIFT_RUN_DEG, _claw_blend)
		&"attack":
			target = LIFT_ATTACK_DEG
	_lift_deg = target if delta <= 0.0 else lerpf(_lift_deg, target, clampf(delta * CLAW_BLEND_RATE, 0.0, 1.0))
	var bone: int = _claw_skeleton.find_bone(LIFT_BONE)
	var parent: Basis = _claw_skeleton.get_bone_global_pose(_claw_skeleton.get_bone_parent(bone)).basis.orthonormalized()
	var tip_back := Basis(Vector3.RIGHT, deg_to_rad(_lift_deg))
	var local := Basis(_claw_skeleton.get_bone_pose_rotation(bone))
	_claw_skeleton.set_bone_pose_rotation(bone, (parent.inverse() * tip_back * parent * local).get_rotation_quaternion())


## Simulates this mane only while it is one of the `MANE_SIM_MAX` nearest the camera, and kicks it
## down on each of the run cycle's two foot contacts.
func _tick_mane(run_delta: float) -> void:
	if _mane_sim == null:
		return
	_mane_sim.active = _is_near_mane()
	var before: int = floori(_run_t / (RUN_CLIP_S * 0.5))
	_run_t += run_delta
	var stepped: bool = _claw_state == &"loco" and _claw_blend > 0.5 and floori(_run_t / (RUN_CLIP_S * 0.5)) != before
	_mane_sim.external_force = FOOTFALL_FORCE if stepped else Vector3.ZERO


func _is_near_mane() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return true
	var mine: float = global_position.distance_squared_to(camera.global_position)
	var nearer: int = 0
	for other: Node in get_tree().get_nodes_in_group(MANE_GROUP):
		if other != self and (other as Node3D).global_position.distance_squared_to(camera.global_position) < mine:
			nearer += 1
	return nearer < MANE_SIM_MAX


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
		_follow_swipe = 0
	_update_tell_visuals()


## Sets the active claw strike slash state. When a swipe's strike ends, the clip plays on by itself.
func set_swipe_strike(active: bool, swipe_index: int = 1, progress: float = 0.0) -> void:
	if not active and _strike_active and swipe_index > 0:
		_follow_swipe = swipe_index
		_follow_left = GAP_HOLD_MAX_S
		_attack_t = STRIKE_FRAMES[swipe_index - 1].y / CLAW_FPS
	elif active or swipe_index == 0:
		_follow_swipe = 0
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
		_follow_swipe = 0
	_update_tell_visuals()


## Plays hit feedback: the mask flashes on a weakpoint hit, and the Claw flinches in locomotion.
func trigger_hit_flash(is_weakpoint: bool) -> void:
	_hit_flash_left = Tune.data.enemy_weakpoint_flash_s if is_weakpoint else Tune.data.enemy_body_flash_s
	if is_weakpoint:
		_set_mask_glow(MASK_GLOW_HIT)
	if _claw_tree != null and _claw_state == &"loco" and not _dead:
		_claw_tree.set(&"parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Plays death: weakpoint kills pop the amber mask and, with gore on, gib the head.
func play_death(by_weakpoint: bool) -> void:
	_dead = true
	_death_by_weakpoint = by_weakpoint
	_tell_active = false
	_strike_active = false
	_staggered = false
	_follow_swipe = 0
	if by_weakpoint:
		_mask_popped = true
		if _mask_group != null:
			_mask_group.visible = false
			if Tune.data.gore_enabled:
				for gibbed: MeshInstance3D in [_head_mesh, _mane_mesh]:
					if gibbed != null:
						gibbed.visible = false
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


func _build_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	var model: Node3D = GLB_LOADER.new()
	model.name = "Model"
	model.set("glb_path", GLB_PATH)
	model.set("disable_shadows", false)
	_rig_root.add_child(model)

	_claw_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var body := model.find_child("jackal", true, false) as MeshInstance3D
	var mane := model.find_child("mane", true, false) as MeshInstance3D
	if _claw_skeleton == null or body == null or mane == null or body.skin == null:
		push_error("JackalClawVisual: %s lacks the skinned jackal and mane" % GLB_PATH)
		_rig_root.queue_free()
		_rig_root = null
		return

	var split: Dictionary = _claw_split(body, _claw_skeleton, false)
	var mane_split: Dictionary = _claw_split(mane, _claw_skeleton, true)
	var mane_source := mane.mesh.surface_get_material(0) as BaseMaterial3D
	var parts: Dictionary = {}
	body.name = "body"
	for part: String in ["head", "mask", "claw_l", "claw_r"]:
		var clone := MeshInstance3D.new()
		clone.name = part
		clone.mesh = split[part]
		clone.skin = body.skin
		clone.skeleton = body.skeleton
		clone.transform = body.transform
		clone.cast_shadow = body.cast_shadow
		body.get_parent().add_child(clone)
		parts[part] = clone
	body.mesh = split["body"]
	mane.mesh = mane_split["body"]
	EnemyLod.apply(model, "jackal_claw_rigged", CLAW_FAR_LOD_TRIS)

	_head_mesh = parts["head"]
	_mask_group = parts["mask"]
	_mane_mesh = mane
	_body_meshes.assign([body, _head_mesh, mane])
	_left_claw_meshes.assign([parts["claw_l"]])
	_right_claw_meshes.assign([parts["claw_r"]])

	# Per Claw, so one mask flashes alone.
	var body_mat: ShaderMaterial = _make_palette_mat(null, split["palette"])
	for mesh: MeshInstance3D in [body, parts["claw_l"], parts["claw_r"]]:
		mesh.set_surface_override_material(0, body_mat)
	mane.set_surface_override_material(0, _make_palette_mat(mane_source, mane_split["palette"]))
	var mask_source := StandardMaterial3D.new()
	mask_source.resource_name = MASK_MATERIAL_NAME
	_mask_group.set_surface_override_material(0, _make_model_mat(mask_source))
	_head_mesh.set_surface_override_material(0, _make_head_mat(StandardMaterial3D.new()))

	_mat_tell_arc = StandardMaterial3D.new()
	_mat_tell_arc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tell_arc.albedo_color = PARRY_CYAN
	_mat_tell_arc.emission_enabled = true
	_mat_tell_arc.emission = PARRY_CYAN
	_mat_tell_arc.emission_energy_multiplier = 3.6
	_mat_tell_arc.cull_mode = BaseMaterial3D.CULL_DISABLED

	_left_tell_anchor = _add_tell_anchor(&"hand_L", parts["claw_l"])
	_right_tell_anchor = _add_tell_anchor(&"hand_R", parts["claw_r"])
	_left_tell_arc = _add_tell_arc(_left_tell_anchor, -1.0)
	_right_tell_arc = _add_tell_arc(_right_tell_anchor, 1.0)
	_build_mane()
	_build_claw_tree(model)
	_update_tell_visuals()


## Splits a skinned vertex-coloured mesh into body / head / mask / claws by dominant bone and colour,
## with the colours turned into palette UVs (the rigged glb stores sRGB values in them). The mane
## stays whole. Done once per source mesh; every Claw shares the result.
static func _claw_split(source: MeshInstance3D, skeleton: Skeleton3D, whole: bool) -> Dictionary:
	var mesh: Mesh = source.mesh
	if _claw_split_cache.has(mesh):
		return _claw_split_cache[mesh]
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per_vertex: int = bones.size() / maxi(1, verts.size())

	var bind_names: Array[String] = []
	for i: int in source.skin.get_bind_count():
		var bind: String = String(source.skin.get_bind_name(i))
		if bind.is_empty():
			bind = skeleton.get_bone_name(source.skin.get_bind_bone(i))
		bind_names.append(bind)
	var dominant: Array[String] = []
	var palette_index: Dictionary = {} # "rrggbb" -> column
	var palette_colors: Array[Color] = []
	var column := PackedInt32Array()
	for i: int in verts.size():
		var best: int = 0
		for k: int in per_vertex:
			if weights[i * per_vertex + k] > weights[i * per_vertex + best]:
				best = k
		dominant.append(bind_names[bones[i * per_vertex + best]])
		var key: String = colors[i].to_html(false)
		if not palette_index.has(key):
			palette_index[key] = palette_colors.size()
			palette_colors.append(Color(key))
		column.append(palette_index[key])
	var image := Image.create(palette_colors.size(), 1, false, Image.FORMAT_RGB8)
	for i: int in palette_colors.size():
		image.set_pixel(i, 0, palette_colors[i])

	var weld: PackedInt32Array = _weld_map(verts, normals, colors)

	var amber: String = WEAKPOINT_AMBER.to_html(false)
	var groups: Dictionary = {}
	for group_name: String in ["body", "head", "mask", "claw_l", "claw_r"]:
		groups[group_name] = PackedInt32Array()
	for t: int in indices.size() / 3:
		var first: int = indices[t * 3]
		var group := "body"
		if not whole:
			var height: float = (verts[first].y + verts[indices[t * 3 + 1]].y + verts[indices[t * 3 + 2]].y) / 3.0
			if colors[first].to_html(false) == amber:
				group = "mask"
			elif dominant[first] == "hand_L":
				group = "claw_l"
			elif dominant[first] == "hand_R":
				group = "claw_r"
			elif (dominant[first] == "neck" or dominant[first] == "head") and height > HEAD_MIN_Y:
				group = "head"
		var list: PackedInt32Array = groups[group]
		list.append_array(indices.slice(t * 3, t * 3 + 3))
		groups[group] = list

	var result: Dictionary = {"palette": ImageTexture.create_from_image(image)}
	for group_name: String in groups:
		var tris: PackedInt32Array = groups[group_name]
		if tris.is_empty():
			continue
		# The mask and head are painted by position (the head per triangle, so its vertices split).
		var flat: bool = group_name == "head"
		var remap: Dictionary = {}
		var out_verts := PackedVector3Array()
		var out_normals := PackedVector3Array()
		var out_uvs := PackedVector2Array()
		var out_bones := PackedInt32Array()
		var out_weights := PackedFloat32Array()
		var out_indices := PackedInt32Array()
		for n: int in tris.size():
			var old: int = tris[n] if flat else weld[tris[n]]
			if not flat and remap.has(old):
				out_indices.append(remap[old])
				continue
			remap[old] = out_verts.size()
			out_indices.append(out_verts.size())
			out_verts.append(verts[old])
			out_normals.append(normals[old])
			if group_name == "mask":
				out_uvs.append(mask_uv(verts[old] - HEAD_ORIGIN))
			elif group_name == "head":
				var t: int = n / 3
				var centre: Vector3 = (verts[tris[t * 3]] + verts[tris[t * 3 + 1]] + verts[tris[t * 3 + 2]]) / 3.0
				var zone: int = head_zone_for(centre - HEAD_ORIGIN)
				out_uvs.append(Vector2((float(zone) if zone <= MASK_ZONE_PLATE else 2.0) / 3.0 + 1.0 / 6.0, 0.5))
			else:
				out_uvs.append(Vector2((float(column[old]) + 0.5) / float(palette_colors.size()), 0.5))
			for k: int in per_vertex:
				out_bones.append(bones[old * per_vertex + k])
				out_weights.append(weights[old * per_vertex + k])
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = out_verts
		out[Mesh.ARRAY_NORMAL] = out_normals
		out[Mesh.ARRAY_TEX_UV] = out_uvs
		out[Mesh.ARRAY_BONES] = out_bones
		out[Mesh.ARRAY_WEIGHTS] = out_weights
		out[Mesh.ARRAY_INDEX] = out_indices
		if whole:
			out[Mesh.ARRAY_INDEX] = EnemyLod._cluster_indices(out, MANE_CELL_M)
		var part := ArrayMesh.new()
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		part.surface_set_material(0, mesh.surface_get_material(0))
		result[group_name] = part
	_claw_split_cache[mesh] = result
	return result


## For each vertex, the first vertex at the same spot with the same colour and a normal within the
## crease angle.
static func _weld_map(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray) -> PackedInt32Array:
	var min_dot: float = cos(deg_to_rad(WELD_CREASE_DEG))
	var seen: Dictionary = {} # [position, colour] -> indices of the vertices kept there
	var out := PackedInt32Array()
	out.resize(verts.size())
	for i: int in verts.size():
		var key: Array = [verts[i].snappedf(0.0001), colors[i].to_rgba32()]
		if not seen.has(key):
			seen[key] = PackedInt32Array()
		var kept: PackedInt32Array = seen[key]
		var found: int = -1
		for other: int in kept:
			if normals[other].dot(normals[i]) >= min_dot:
				found = other
				break
		if found < 0:
			found = i
			kept.append(i)
			seen[key] = kept
		out[i] = found
	return out


## A vertex-colour palette under the comic shader; the mane gets a hair-thin ink hull.
func _make_palette_mat(source: BaseMaterial3D, palette: Texture2D) -> ShaderMaterial:
	var mat: ShaderMaterial = _make_model_mat(StandardMaterial3D.new())
	mat.set_shader_parameter(&"albedo_color", Color.WHITE)
	mat.set_shader_parameter(&"albedo_texture", palette)
	if source != null and source.resource_name == MANE_MATERIAL_NAME:
		(mat.next_pass as StandardMaterial3D).grow_amount = MANE_OUTLINE_GROW_M
	return mat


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


## A source material under the shared comic shader, with an ink hull.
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


## Paint zone at a point of the head's front view (x, y in head space).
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


## One spring-bone chain per mane lock (`hair_NN_1` to `hair_NN_3`, `_0` stays rigid). The README's
## collision bodies are left out on purpose: each collider node cost ~0.5 ms a frame with 12 Claws
## (16 of them: 8 ms), against a 1 ms budget, and at this stiffness the mane looks the same without.
func _build_mane() -> void:
	add_to_group(MANE_GROUP)
	_mane_sim = SpringBoneSimulator3D.new()
	_mane_sim.name = "Mane"
	_claw_skeleton.add_child(_mane_sim)
	var damping := Curve.new()
	damping.add_point(Vector2(0.0, 1.0))
	damping.add_point(Vector2(1.0, 0.4))
	_mane_sim.setting_count = MANE_LOCKS
	for i: int in MANE_LOCKS:
		_mane_sim.set_root_bone_name(i, "hair_%02d_1" % i)
		_mane_sim.set_end_bone_name(i, "hair_%02d_3" % i)
		_mane_sim.set_extend_end_bone(i, true)
		_mane_sim.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_PLUS_Y)
		_mane_sim.set_end_bone_length(i, 0.12)
		_mane_sim.set_stiffness(i, 1.4 if i <= 4 else 2.0)
		_mane_sim.set_stiffness_damping_curve(i, damping)
		_mane_sim.set_drag(i, 0.35)
		_mane_sim.set_gravity(i, 0.0)
		_mane_sim.set_radius(i, 0.022)


func _bone_rest(bone: StringName) -> Transform3D:
	return _claw_skeleton.get_bone_global_rest(_claw_skeleton.find_bone(bone))


## The tree over the glb's own `AnimationPlayer`: `state` picks locomotion (idle and run blended by
## speed), the seeked `claw_combo`, the parry stagger or a death; `hit` lays a one-shot flinch over it.
func _build_claw_tree(model: Node) -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clips: Array[StringName] = [&"idle", &"run", &"claw_combo", &"stagger", &"hit_react", &"death", &"death_weakpoint"]
	if player == null or clips.any(func(clip: StringName) -> bool: return not player.has_animation(clip)):
		push_error("JackalClawVisual: %s lacks its animations" % GLB_PATH)
		return
	var graph := AnimationNodeBlendTree.new()
	for clip: StringName in clips:
		var looping: bool = clip == &"idle" or clip == &"run"
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node(clip, node)
	graph.add_node(&"run_speed", AnimationNodeTimeScale.new())
	graph.add_node(&"loco", AnimationNodeBlend2.new())
	graph.add_node(&"attack", AnimationNodeTimeSeek.new())
	graph.add_node(&"death_speed", AnimationNodeTimeScale.new())
	graph.add_node(&"weakpoint_speed", AnimationNodeTimeScale.new())
	var inputs: Array[StringName] = [&"loco", &"attack", &"stagger", &"death", &"death_weakpoint"]
	var state := AnimationNodeTransition.new()
	state.input_count = inputs.size()
	for i: int in inputs.size():
		state.set_input_name(i, inputs[i])
	state.set_input_reset(0, false)
	state.xfade_time = CLAW_XFADE_S
	graph.add_node(&"state", state)
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = CLAW_HIT_FADE_S
	hit.fadeout_time = CLAW_HIT_FADE_S
	graph.add_node(&"hit", hit)

	graph.connect_node(&"run_speed", 0, &"run")
	graph.connect_node(&"loco", 0, &"idle")
	graph.connect_node(&"loco", 1, &"run_speed")
	graph.connect_node(&"attack", 0, &"claw_combo")
	graph.connect_node(&"death_speed", 0, &"death")
	graph.connect_node(&"weakpoint_speed", 0, &"death_weakpoint")
	var sources: Array[StringName] = [&"loco", &"attack", &"stagger", &"death_speed", &"weakpoint_speed"]
	for i: int in sources.size():
		graph.connect_node(&"state", i, sources[i])
	graph.connect_node(&"hit", 0, &"state")
	graph.connect_node(&"hit", 1, &"hit_react")
	graph.connect_node(&"output", 0, &"hit")

	_claw_tree = AnimationTree.new()
	_claw_tree.name = "AnimationTree"
	_claw_tree.tree_root = graph
	_claw_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_parent().add_child(_claw_tree)
	_claw_tree.anim_player = _claw_tree.get_path_to(player)
	_claw_tree.active = true
	_claw_tree.set(&"parameters/death_speed/scale", DEATH_SPEED)
	_claw_tree.set(&"parameters/weakpoint_speed/scale", DEATH_WEAKPOINT_SPEED)
	_claw_tree.set(&"parameters/state/transition_request", "loco")
	_claw_tree.advance(0.0)
	_lift_mask(0.0)


## Anchor for the shared `ParryTell` glint: the blade tip (the claw vertex farthest from the hand),
## riding the hand bone.
func _add_tell_anchor(bone_name: StringName, claw: MeshInstance3D) -> Node3D:
	var rest: Transform3D = _bone_rest(bone_name)
	var tip: Vector3 = rest.origin
	for v: Vector3 in claw.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.distance_squared_to(rest.origin) > tip.distance_squared_to(rest.origin):
			tip = v
	var attachment := BoneAttachment3D.new()
	attachment.name = "TellBone_%s" % bone_name
	_claw_skeleton.add_child(attachment)
	attachment.bone_name = String(bone_name)
	var anchor := Node3D.new()
	anchor.name = "ParryTellAnchor"
	anchor.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, tip)
	attachment.add_child(anchor)
	return anchor


## Electric cyan (#36f0ff) slash ring around the blades while the swipe can be parried.
func _add_tell_arc(anchor: Node3D, side: float) -> Node3D:
	var group := Node3D.new()
	group.name = "TellArc"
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
	anchor.add_child(group)
	return group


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
