class_name ScrapKiteVisual
extends Node3D
## Scrap Kite visual: the art lane's rigged hinge model `scrap_kite_rigged_runtime.glb` (#959), driven
## by an `AnimationTree` (#1004). A junk carrion bird made of rigid parts only (no skinning, no
## cloth): `body`, `head`, `tail`, `harpoon_winch`, `harpoon`, `lift_core`, `wing_{l,r}_inner` and
## `wing_{l,r}_outer`, each a mesh on its own bone (a `BoneAttachment3D` in the glb).
## Amber appears only on the core (`EnemyWeakpoint` on `lift_core`); cyan appears only in the harpoon
## tell (`ParryTell` + the lit harpoon). The game's timing drives the animation: `fly` and `glide`
## blend by speed, `harpoon_throw` is seeked from the throw's tell progress (`set_tell_progress`),
## `hit_react` is a one-shot, `death` plays when the Kite falls.

const HurtboxScript := preload("res://combat/hurtbox.gd")
const ParryTellScript := preload("res://enemies/base/parry_tell.gd")
const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const GLB_PATH := "res://art/enemies/scrap_kite/scrap_kite_rigged_runtime.glb"
## Farthest-LOD triangle ceiling for the model (#1323, `EnemyLod`).
const FAR_LOD_TRIS := 7000
const BROKEN_GLB_PATH := "res://art/enemies/scrap_kite/scrap_kite_core_broken.glb"
const ALBEDO_TEXTURE := preload("res://art/enemies/scrap_kite/scrap_kite_scrap_kite_albedo.png")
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
const CORE_HIT_RADIUS_M := 0.35
## Inner + outer wing reach and the wing's z centre, for each wing's hurtbox.
const WING_REACH_M := 1.1
const WING_CENTRE_Z_M := 0.25

## The clips in the glb (`art-src/enemies/scrap_kite/rig/README.md`). `harpoon_throw` frames 0-27 at
## 30 fps (0.9 s) are the tell: stop 0.2 s + wind-up 0.7 s (`Tune` kite_stop_s + kite_windup_s).
const ANIM_FLY := &"fly"
const ANIM_GLIDE := &"glide"
const ANIM_THROW := &"harpoon_throw"
const ANIM_HIT := &"hit_react"
const ANIM_DEATH := &"death"
const TELL_CLIP_S := 0.9
## `fly` and `glide` are authored for this speed (`travel_mps`): flap rate scales with the real speed.
const TRAVEL_MPS := 4.0
## Speed ratio (speed / drift speed) where the glide starts giving way to flapping, and where the
## flap is full. A Kite braking for the throw or hanging still glides.
const FLAP_FROM_RATIO := 0.25
const FLAP_FULL_RATIO := 0.85
const FLAP_SCALE_MIN := 0.8
const FLAP_SCALE_MAX := 1.4
const BLEND_RATE := 6.0
const XFADE_S := 0.14
const HIT_FADE_S := 0.05

enum Pose { DRIFT, SPREAD, DROOP, CRASH, TUMBLE }

var core: EnemyWeakpoint

var _pose: Pose = Pose.DRIFT
var _spin: float = 0.0
var _model: Node3D
var _tree: AnimationTree
var _flap_blend: float = 0.0
var _speed_ratio: float = 0.0
var _tell_progress: float = 0.0
var _wing_pivots: Array[Node3D] = []
var _body_meshes: Array[MeshInstance3D] = []
var _harpoon: MeshInstance3D
var _harpoon_meshes: Array[MeshInstance3D] = []
var _core_mesh: MeshInstance3D
var _core_surface: int = -1
var _core_mat: ShaderMaterial
var _harpoon_mat: ShaderMaterial
var _core_burst: bool = false
var _broken_core: MeshInstance3D
var _tell: ParryTellScript
## The ten parts' ink outline as one skinned mesh (one draw item, #1234); see `_build_ink_hull`.
var _ink_hull: MeshInstance3D
var _parts: Array[MeshInstance3D] = []

## Hull meshes shared by every Kite, keyed by which parts are hidden.
static var _hull_meshes: Dictionary = {}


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
	if pose == _pose:
		return
	var previous: Pose = _pose
	_pose = pose
	match pose:
		Pose.SPREAD:
			_tell_progress = 0.0
			_set_state(&"throw")
			_seek_throw(0.0)
		Pose.DROOP:
			_set_state(&"throw")
			if previous != Pose.SPREAD:
				_seek_throw(TELL_CLIP_S) # no tell was shown: play the throw and recovery from the release
		Pose.DRIFT:
			_set_state(&"loco")
		Pose.CRASH, Pose.TUMBLE:
			_set_state(&"death")


func get_pose() -> Pose:
	return _pose


## The animation tree driving the rig (`null` when the model failed to load), for tests and proofs.
func get_animation_tree() -> AnimationTree:
	return _tree


## Where the throw's tell is, 0 (the Kite just stopped) to 1 (the release): the wing-spread and the
## winch draw-back are seeked to it, so the animation follows the game's timing, not the reverse.
func set_tell_progress(t: float) -> void:
	_tell_progress = clampf(t, 0.0, 1.0)
	if _pose == Pose.SPREAD:
		_seek_throw(_tell_progress * TELL_CLIP_S)


func get_tell_progress() -> float:
	return _tell_progress


## A short flinch over whatever it is doing; skipped during the throw so the tell stays readable.
func play_hit_react() -> void:
	if _tree == null or _pose != Pose.DRIFT:
		return
	_tree.set(&"parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## The held harpoon shows while it is drawn and while it is reeled back; hidden between the throw
## and the reel-in.
func set_harpoon_visible(shown: bool) -> void:
	if _harpoon != null:
		_harpoon.visible = shown
		_refresh_ink_hull()


## Cyan glow on the harpoon while the throw is wound up.
func set_harpoon_lit(lit: bool) -> void:
	if _harpoon_mat != null:
		_harpoon_mat.set_shader_parameter(&"emissive_energy", HARPOON_GLOW_LIT if lit else 0.0)


## Kept for the game's call sites: the winch draw-back is now part of the `harpoon_throw` clip, so
## it follows the tell progress (`set_tell_progress`) and this only keeps the old 0..1 contract.
func set_draw_back(t: float) -> void:
	if _pose == Pose.SPREAD and t > 0.0:
		var from_windup: float = lerpf(Tune.data.kite_stop_s, TELL_CLIP_S, clampf(t, 0.0, 1.0)) / TELL_CLIP_S
		set_tell_progress(maxf(_tell_progress, from_windup))


## `speed_ratio` is the Kite's speed over its drift speed: fly (flapping) at speed, glide when it
## hangs. Steps the animation tree by `delta` (it runs manual so a paused or headless game agrees).
func update_pose(delta: float, speed_ratio: float) -> void:
	if _model == null:
		return
	_speed_ratio = speed_ratio
	if _tree != null:
		var target: float = smoothstep(FLAP_FROM_RATIO, FLAP_FULL_RATIO, speed_ratio)
		_flap_blend = target if delta <= 0.0 else lerpf(_flap_blend, target, clampf(delta * BLEND_RATE, 0.0, 1.0))
		_tree.set(&"parameters/loco/blend_amount", _flap_blend)
		var scale: float = clampf(speed_ratio * Tune.data.kite_drift_speed / TRAVEL_MPS, FLAP_SCALE_MIN, FLAP_SCALE_MAX)
		_tree.set(&"parameters/fly_speed/scale", scale)
		_tree.advance(delta)
	# The fall's corkscrew is the game's motion (kite_fall_spin_turns_per_s), not a limb clip.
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
		_refresh_ink_hull()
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

	EnemyLod.apply(_model, "scrap_kite", FAR_LOD_TRIS)
	_apply_materials(parts)

	for tag: String in ["l", "r"]:
		_wing_pivots.append(parts["wing_%s_inner" % tag])
	for part_name: String in PART_NAMES:
		if part_name != "lift_core":
			_body_meshes.append(parts[part_name])
	_harpoon = parts["harpoon"]
	_harpoon_meshes.append(_harpoon)
	_core_mesh = parts["lift_core"]
	_build_ink_hull()

	_build_core()
	_build_broken_core()
	_build_harpoon_tell()
	# The wing hurtboxes already rode the wing pivots, so they ride the wing bones now.
	_add_wing_hurtbox(_wing_pivots[0], "L")
	_add_wing_hurtbox(_wing_pivots[1], "R")
	_build_animation_tree()


## The tree over the glb's own `AnimationPlayer`: `state` picks locomotion (`loco`: glide <-> fly by
## speed), the throw (`throw`, seeked) or the fall (`death`); `hit` lays a one-shot flinch on top.
func _build_animation_tree() -> void:
	var player := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		push_error("ScrapKiteVisual: %s has no AnimationPlayer" % GLB_PATH)
		return
	for clip: StringName in [ANIM_FLY, ANIM_GLIDE, ANIM_THROW, ANIM_HIT, ANIM_DEATH]:
		if not player.has_animation(clip):
			push_error("ScrapKiteVisual: %s has no animation %s" % [GLB_PATH, clip])
			return
	for clip: StringName in [ANIM_FLY, ANIM_GLIDE]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for clip: StringName in [ANIM_THROW, ANIM_HIT, ANIM_DEATH]:
		player.get_animation(clip).loop_mode = Animation.LOOP_NONE

	var graph := AnimationNodeBlendTree.new()
	var glide := AnimationNodeAnimation.new()
	glide.animation = ANIM_GLIDE
	var fly := AnimationNodeAnimation.new()
	fly.animation = ANIM_FLY
	var fly_speed := AnimationNodeTimeScale.new()
	var loco := AnimationNodeBlend2.new()
	var throw_clip := AnimationNodeAnimation.new()
	throw_clip.animation = ANIM_THROW
	var throw_seek := AnimationNodeTimeSeek.new()
	var death := AnimationNodeAnimation.new()
	death.animation = ANIM_DEATH
	var state := AnimationNodeTransition.new()
	state.input_count = 3
	state.set_input_name(0, &"loco")
	state.set_input_name(1, &"throw")
	state.set_input_name(2, &"death")
	state.xfade_time = XFADE_S
	var hit_clip := AnimationNodeAnimation.new()
	hit_clip.animation = ANIM_HIT
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = HIT_FADE_S
	hit.fadeout_time = HIT_FADE_S

	graph.add_node(&"glide", glide)
	graph.add_node(&"fly", fly)
	graph.add_node(&"fly_speed", fly_speed)
	graph.add_node(&"loco", loco)
	graph.add_node(&"throw_clip", throw_clip)
	graph.add_node(&"throw", throw_seek)
	graph.add_node(&"death", death)
	graph.add_node(&"state", state)
	graph.add_node(&"hit_clip", hit_clip)
	graph.add_node(&"hit", hit)
	graph.connect_node(&"fly_speed", 0, &"fly")
	graph.connect_node(&"loco", 0, &"glide")
	graph.connect_node(&"loco", 1, &"fly_speed")
	graph.connect_node(&"throw", 0, &"throw_clip")
	graph.connect_node(&"state", 0, &"loco")
	graph.connect_node(&"state", 1, &"throw")
	graph.connect_node(&"state", 2, &"death")
	graph.connect_node(&"hit", 0, &"state")
	graph.connect_node(&"hit", 1, &"hit_clip")
	graph.connect_node(&"output", 0, &"hit")

	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_tree.tree_root = graph
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true
	_set_state(&"loco")
	_tree.advance(0.0)


func _set_state(state: StringName) -> void:
	if _tree != null:
		_tree.set(&"parameters/state/transition_request", String(state))


func _seek_throw(seconds: float) -> void:
	if _tree != null:
		_tree.set(&"parameters/throw/seek_request", seconds)


## The glb's painted materials under the shared comic shader (their outline is `_build_ink_hull`).
## The core and the harpoon get their own instances so each can glow alone.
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
				_core_mat = _make_model_mat(source, false)
				_core_mat.set_shader_parameter(&"emissive_enabled", true)
				_core_mat.set_shader_parameter(&"emissive_color", AMBER)
				_core_mat.set_shader_parameter(&"emissive_energy", CORE_GLOW_IDLE)
				_core_mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
				_core_surface = i
				mat = _core_mat
			elif part_name == "harpoon":
				_harpoon_mat = _make_model_mat(source, false)
				_harpoon_mat.set_shader_parameter(&"emissive_enabled", true)
				_harpoon_mat.set_shader_parameter(&"emissive_color", PARRY_CYAN)
				_harpoon_mat.set_shader_parameter(&"emissive_energy", 0.0)
				_harpoon_mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
				mat = _harpoon_mat
			else:
				if not shared.has(source):
					shared[source] = _make_model_mat(source, false)
				mat = shared[source]
			part.set_surface_override_material(i, mat)


func _make_model_mat(source: BaseMaterial3D, outlined: bool = true) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	# The rigged runtime glb carries no texture (grey factor only): paint it with the team's albedo.
	var texture: Texture2D = source.albedo_texture if source.albedo_texture != null else ALBEDO_TEXTURE
	mat.set_shader_parameter(&"albedo_color", Color.WHITE)
	mat.set_shader_parameter(&"albedo_texture", texture)
	mat.set_shader_parameter(&"band_mid_brightness", 0.70)
	mat.set_shader_parameter(&"band_shadow_brightness", 0.48)
	mat.set_shader_parameter(&"shadow_tint_strength", 0.30)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	mat.set_shader_parameter(&"specular_exponent", 18.0)
	if outlined:
		mat.next_pass = _make_ink_mat()
	return mat


func _make_ink_mat() -> StandardMaterial3D:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	ink.albedo_color = INK
	return ink


## One outline for all the rigid parts: their triangles copied into a single mesh, each vertex
## weighted wholly to its part's bone, so it moves exactly with the part nodes. A `next_pass` per
## part would cost one draw item each (budget: 16 for the whole Kite).
func _build_ink_hull() -> void:
	var skeleton := _model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		push_error("ScrapKiteVisual: %s has no Skeleton3D" % GLB_PATH)
		return
	_parts.clear()
	var skin := Skin.new()
	for part_name: String in PART_NAMES:
		var part := _model.find_child(part_name, true, false) as MeshInstance3D
		var attachment := part.get_parent() as BoneAttachment3D
		var bone: int = skeleton.find_bone(attachment.bone_name)
		skin.add_bind(bone, skeleton.get_bone_global_rest(bone).affine_inverse())
		_parts.append(part)
	_ink_hull = MeshInstance3D.new()
	_ink_hull.name = "InkHull"
	_ink_hull.skin = skin
	_ink_hull.material_override = _make_ink_mat()
	_ink_hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.add_child(_ink_hull)
	_ink_hull.skeleton = NodePath("..")
	_refresh_ink_hull()


## Re-picks the hull mesh so a hidden part (the thrown harpoon, the burst core) loses its outline.
func _refresh_ink_hull() -> void:
	if _ink_hull == null:
		return
	var hidden: int = 0
	for i: int in _parts.size():
		if not _parts[i].visible:
			hidden |= 1 << i
	if not _hull_meshes.has(hidden):
		_hull_meshes[hidden] = _make_hull_mesh(hidden)
	_ink_hull.mesh = _hull_meshes[hidden]


func _make_hull_mesh(hidden: int) -> ArrayMesh:
	var skeleton := _ink_hull.get_parent() as Skeleton3D
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i: int in _parts.size():
		if hidden & (1 << i):
			continue
		var part: MeshInstance3D = _parts[i]
		var bone: int = _ink_hull.skin.get_bind_bone(i)
		var to_rig: Transform3D = skeleton.get_bone_global_rest(bone) * part.transform
		var normal_basis: Basis = to_rig.basis.inverse().transposed()
		for s: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(s)
			var base: int = verts.size()
			var part_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var part_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for v: int in part_verts.size():
				verts.append(to_rig * part_verts[v])
				normals.append((normal_basis * part_normals[v]).normalized())
				bones.append_array([i, 0, 0, 0])
				weights.append_array([1.0, 0.0, 0.0, 0.0])
			for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
				indices.append(base + index)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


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
	EnemyLod.apply(part, "scrap_kite_core_broken", 600)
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
