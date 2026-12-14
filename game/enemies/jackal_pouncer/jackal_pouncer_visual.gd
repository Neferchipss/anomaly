class_name JackalPouncerVisual
extends JackalClawVisual
## Jackal Pouncer visual: the art lane's rigged `jackal_pouncer_rigged_runtime.glb` (#956) under
## `VisualRoot`, driven by an `AnimationTree` (#1013) instead of procedural pose code. The glb is one
## skinned, vertex-coloured mesh; at load it is split once (cached) into `body` and the two amber
## back pressure bottles `bottle_l` / `bottle_r` (all three skinned to the same skeleton), and the
## vertex colours become a palette texture for the comic shader. Each bottle's `EnemyWeakpoint` rides
## `spine_03` through a `BoneAttachment3D`, where the bottles already ride in every clip.
## The game's timing drives the animation: the crouch is seeked from the tell's progress, the leap
## plays from the launch key, the parry stagger is the glb's 1.5 s clip.

const GLB_PATH_POUNCER := "res://art/enemies/jackal_pouncer/jackal_pouncer_rigged_runtime.glb"
const BOTTLE_LEFT := &"bottle_left"
const BOTTLE_RIGHT := &"bottle_right"
const BOTTLE_BONE := &"spine_03"
const HEAD_BONE := &"head"
const TELL_AT_REST := Vector3(0.0, 1.56, -0.5)
const CORKSCREW_SPIN_RAD := 22.0

const ANIM_IDLE := &"idle"
const ANIM_RUN := &"run"
const ANIM_POUNCE := &"pounce"
const ANIM_STAGGER := &"stagger"
const ANIM_HIT := &"hit_react"
const ANIM_DEATH := &"death"

## Seconds into the `pounce` clip (30 fps): the crouch tell ends at the launch key, the air pose holds
## until the landing key, recovery ends the clip.
const CROUCH_END_S := 0.7
const AIR_END_S := 1.5
const LAND_S := 1.53
const POUNCE_CLIP_S := 2.2
const RUN_CLIP_MPS := 4.0
const XFADE_S := 0.12
const HIT_FADE_S := 0.04
const BLEND_RATE := 10.0

enum Pose { LOCO, POUNCE, STAGGER, DEATH }

## Source mesh -> { "body": ArrayMesh, "bottle_l": ArrayMesh, "bottle_r": ArrayMesh, "palette": Texture2D }.
static var _split_cache: Dictionary = {}

var _bottles: Dictionary = {} # StringName -> EnemyWeakpoint
var _bottle_meshes: Dictionary = {} # StringName -> MeshInstance3D
var _skeleton: Skeleton3D
var _tree: AnimationTree
var _model: Node3D
var _body_mesh: MeshInstance3D
var _palette: Texture2D
var _anim_pose: Pose = Pose.LOCO
var _crouching: bool = false
var _crouch_progress: float = 0.0
var _leaping: bool = false
var _recovering: bool = false
var _corkscrew: bool = false
var _pounce_t: float = 0.0
var _run_blend: float = 0.0
var _spin: float = 0.0


func set_crouch(active: bool, progress: float = 0.0) -> void:
	_crouching = active
	_crouch_progress = clampf(progress, 0.0, 1.0)


func set_leaping(active: bool) -> void:
	if _leaping and not active and not _corkscrew:
		_recovering = true
		_pounce_t = maxf(_pounce_t, LAND_S)
	elif active:
		_recovering = false
		_pounce_t = maxf(_pounce_t, CROUCH_END_S)
	_leaping = active


func set_corkscrew() -> void:
	_corkscrew = true
	_crouching = false
	_leaping = false
	_recovering = false


## The animation tree driving the rig (`null` when the model failed to load), for tests and proofs.
func get_animation_tree() -> AnimationTree:
	return _tree


func get_pose() -> Pose:
	return _anim_pose


## Seconds into the `pounce` clip the visual currently shows.
func get_pounce_time() -> float:
	return _pounce_t


func get_skeleton() -> Skeleton3D:
	return _skeleton


func trigger_hit_flash(is_weakpoint: bool) -> void:
	super.trigger_hit_flash(is_weakpoint)
	if _tree != null and _anim_pose == Pose.LOCO and not _dead:
		_tree.set(&"parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func play_death(by_weakpoint: bool) -> void:
	super.play_death(by_weakpoint)
	_crouching = false
	_leaping = false
	_recovering = false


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


## `speed_ratio` is the Pouncer's speed over its run speed: idle <-> run blended by it. Steps the
## animation tree by `delta` (manual, so a paused or headless game agrees).
func update_pose(delta: float, speed_ratio: float) -> void:
	if _rig_root == null:
		return
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(0.0, _hit_flash_left - delta)
		if _hit_flash_left <= 0.0:
			_set_mask_glow(MASK_GLOW_IDLE)
	var speed: float = clampf(speed_ratio, 0.0, 1.0)
	_rig_root.rotation = Vector3.ZERO
	_choose_pose(delta)
	if _corkscrew and not _dead:
		# The corkscrew is the game's motion, not a clip: the air pose, spun.
		_spin += delta * CORKSCREW_SPIN_RAD
		_rig_root.rotation = Vector3(deg_to_rad(-55.0), 0.0, _spin)
	if _tree == null:
		return
	var target: float = smoothstep(0.05, 0.6, speed)
	_run_blend = target if delta <= 0.0 else lerpf(_run_blend, target, clampf(delta * BLEND_RATE, 0.0, 1.0))
	_tree.set(&"parameters/loco/blend_amount", _run_blend)
	var run_scale: float = clampf(speed * Tune.data.pouncer_run_speed / RUN_CLIP_MPS, 0.6, 1.6)
	_tree.set(&"parameters/run_speed/scale", run_scale)
	if _anim_pose == Pose.POUNCE:
		# TimeSeek lands on `seek + delta`; ask for the time minus the step so it shows `_pounce_t`.
		_tree.set(&"parameters/pounce/seek_request", maxf(0.0, _pounce_t - delta))
	_tree.advance(delta)


## The Claw's tell arcs don't exist here; the shared `ParryTell` draws the cyan.
func _update_tell_visuals() -> void:
	pass


func _choose_pose(delta: float) -> void:
	var wanted: Pose = Pose.LOCO
	if _dead:
		wanted = Pose.DEATH
	elif _staggered:
		wanted = Pose.STAGGER
	elif _corkscrew:
		wanted = Pose.POUNCE
		_pounce_t = 1.0
	elif _crouching:
		wanted = Pose.POUNCE
		_pounce_t = _crouch_progress * CROUCH_END_S
	elif _leaping:
		wanted = Pose.POUNCE
		_pounce_t = minf(_pounce_t + delta, AIR_END_S)
	elif _recovering:
		_pounce_t += delta
		if _pounce_t >= POUNCE_CLIP_S:
			_recovering = false
		else:
			wanted = Pose.POUNCE
	if wanted != Pose.POUNCE and wanted != _anim_pose:
		_pounce_t = 0.0
	if wanted != _anim_pose:
		_anim_pose = wanted
		if _tree != null:
			var names: Array[String] = ["loco", "pounce", "stagger", "death"]
			_tree.set(&"parameters/state/transition_request", names[int(wanted)])


func _build_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	_model = GLB_LOADER.new()
	_model.name = "Model"
	_model.set("glb_path", GLB_PATH_POUNCER)
	_model.set("disable_shadows", false)
	_rig_root.add_child(_model)

	_skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	var source := _find_skinned_mesh(_model)
	if _skeleton == null or source == null:
		push_error("JackalPouncerVisual: %s has no skinned mesh under a Skeleton3D" % GLB_PATH_POUNCER)
		_rig_root.queue_free()
		_rig_root = null
		return
	var parts: Dictionary = _split_parts(source.mesh)
	_palette = parts["palette"] as Texture2D
	_body_mesh = source
	_body_mesh.name = "body"
	_body_mesh.mesh = parts["body"]
	_body_meshes.assign([_body_mesh])
	var left := _clone_skinned(source, "bottle_l", parts["bottle_l"])
	var right := _clone_skinned(source, "bottle_r", parts["bottle_r"])
	# Far LODs for the split meshes (#1323): Godot's mesh LOD, same surfaces, cached per part name.
	EnemyLod.apply(_model, "jackal_pouncer", FAR_LOD_TRIS)
	var body_mat: ShaderMaterial = _make_model_mat(null)
	_body_mesh.set_surface_override_material(0, body_mat)
	for bottle_mesh: MeshInstance3D in [left, right]:
		bottle_mesh.set_surface_override_material(0, _make_bottle_mat(null))
		bottle_mesh.visible = true
	# Both bottles share one amber material (`_mat_mask_amber`, made last above).
	_build_bottle(BOTTLE_LEFT, "BottleL", left)
	_build_bottle(BOTTLE_RIGHT, "BottleR", right)
	_build_tell()
	_build_animation_tree()


func _find_skinned_mesh(root: Node) -> MeshInstance3D:
	var found := root as MeshInstance3D
	if found != null and found.skin != null and found.mesh != null:
		return found
	for child: Node in root.get_children():
		var hit := _find_skinned_mesh(child)
		if hit != null:
			return hit
	return null


func _clone_skinned(source: MeshInstance3D, mesh_name: String, mesh: ArrayMesh) -> MeshInstance3D:
	var clone := MeshInstance3D.new()
	clone.name = mesh_name
	clone.mesh = mesh
	clone.skin = source.skin
	clone.skeleton = source.skeleton
	clone.transform = source.transform
	clone.cast_shadow = source.cast_shadow
	source.get_parent().add_child(clone)
	return clone


## Splits the glb's one mesh into body / left bottle / right bottle (the bottles are the orange
## vertex colour, all skinned to `spine_03`) and swaps its vertex colours for palette UVs.
## Done once per source mesh; every Pouncer shares the result.
static func _split_parts(source: Mesh) -> Dictionary:
	if _split_cache.has(source):
		return _split_cache[source]
	var arrays: Array = source.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per_vertex: int = bones.size() / maxi(1, verts.size())

	var palette_index: Dictionary = {} # Color (8-bit) -> int
	var palette_colors: Array[Color] = []
	var uvs := PackedVector2Array()
	uvs.resize(verts.size())
	for i: int in verts.size():
		var key: Color = Color8(colors[i].r8, colors[i].g8, colors[i].b8)
		if not palette_index.has(key):
			palette_index[key] = palette_colors.size()
			palette_colors.append(key)
		uvs[i] = Vector2(float(palette_index[key]), 0.5)
	var width: int = palette_colors.size()
	for i: int in uvs.size():
		uvs[i] = Vector2((uvs[i].x + 0.5) / float(width), 0.5)
	var image := Image.create(width, 1, false, Image.FORMAT_RGB8)
	for i: int in width:
		image.set_pixel(i, 0, palette_colors[i].linear_to_srgb())
	var palette := ImageTexture.create_from_image(image)

	var groups: Dictionary = {"body": PackedInt32Array(), "bottle_l": PackedInt32Array(), "bottle_r": PackedInt32Array()}
	for t: int in indices.size() / 3:
		var a: int = indices[t * 3]
		var b: int = indices[t * 3 + 1]
		var c: int = indices[t * 3 + 2]
		var key := "body"
		if _is_bottle_color(colors[a]):
			key = "bottle_l" if (verts[a].x + verts[b].x + verts[c].x) < 0.0 else "bottle_r"
		var list: PackedInt32Array = groups[key]
		list.append_array(PackedInt32Array([a, b, c]))
		groups[key] = list

	var result: Dictionary = {"palette": palette}
	for key: String in groups:
		var tris: PackedInt32Array = groups[key]
		var remap: Dictionary = {}
		var out_verts := PackedVector3Array()
		var out_normals := PackedVector3Array()
		var out_uvs := PackedVector2Array()
		var out_bones := PackedInt32Array()
		var out_weights := PackedFloat32Array()
		var out_indices := PackedInt32Array()
		for old: int in tris:
			if not remap.has(old):
				remap[old] = out_verts.size()
				out_verts.append(verts[old])
				out_normals.append(normals[old])
				out_uvs.append(uvs[old])
				for k: int in per_vertex:
					out_bones.append(bones[old * per_vertex + k])
					out_weights.append(weights[old * per_vertex + k])
			out_indices.append(remap[old])
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = out_verts
		out[Mesh.ARRAY_NORMAL] = out_normals
		out[Mesh.ARRAY_TEX_UV] = out_uvs
		out[Mesh.ARRAY_BONES] = out_bones
		out[Mesh.ARRAY_WEIGHTS] = out_weights
		out[Mesh.ARRAY_INDEX] = out_indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		result[key] = mesh
	_split_cache[source] = result
	return result


static func _is_bottle_color(c: Color) -> bool:
	return c.r > 0.85 and c.g > 0.3 and c.g < 0.6 and c.b < 0.15


## The glb's vertex colours (palette texture) under the shared comic shader, with an ink hull.
func _make_model_mat(source: BaseMaterial3D) -> ShaderMaterial:
	var mat: ShaderMaterial = super._make_model_mat(source if source != null else StandardMaterial3D.new())
	mat.set_shader_parameter(&"albedo_color", Color.WHITE)
	mat.set_shader_parameter(&"albedo_texture", _palette)
	return mat


## The amber bottle paint: comic shader, glows on a hit.
func _make_bottle_mat(source: BaseMaterial3D) -> ShaderMaterial:
	var mat: ShaderMaterial = _make_model_mat(source)
	mat.set_shader_parameter(&"emissive_enabled", true)
	mat.set_shader_parameter(&"emissive_color", WEAKPOINT_AMBER)
	mat.set_shader_parameter(&"emissive_energy", MASK_GLOW_IDLE)
	mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	_mat_mask_amber = mat
	return mat


## An `EnemyWeakpoint` on a `BoneAttachment3D` at `spine_03`: a capsule wraps the bottle and rides
## the bone, exactly like the bottle mesh does.
func _build_bottle(wp_id: StringName, wp_name: String, mesh: MeshInstance3D) -> void:
	var bone: int = _skeleton.find_bone(BOTTLE_BONE)
	var attachment := BoneAttachment3D.new()
	attachment.name = "%sBone" % wp_name
	attachment.bone_name = String(BOTTLE_BONE)
	_skeleton.add_child(attachment)

	var wp := EnemyWeakpoint.new()
	wp.name = wp_name
	wp.weakpoint_id = wp_id
	wp.apply_amber_material = false # the glb's own amber paint is the look
	wp.collision_layer = 4
	wp.collision_mask = 0
	var bounds: AABB = mesh.get_aabb()
	var radius: float = maxf(bounds.size.x, bounds.size.z) * 0.5 + 0.04
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = bounds.size.y + 0.04
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	wp.add_child(shape)
	# Bone-local, so the capsule stands where the bottle stands in the rest pose.
	var rest: Transform3D = _skeleton.get_bone_global_rest(bone)
	var in_skeleton := Transform3D(Basis.IDENTITY, mesh.transform * bounds.get_center())
	wp.transform = rest.affine_inverse() * in_skeleton
	wp.visual_meshes = [mesh]
	attachment.add_child(wp)
	_bottles[wp_id] = wp
	_bottle_meshes[wp_id] = mesh


## The shared `ParryTell` rides the head bone; its cyan glows on the body while the crouch winds up.
func _build_tell() -> void:
	var bone: int = _skeleton.find_bone(HEAD_BONE)
	var attachment := BoneAttachment3D.new()
	attachment.name = "TellBone"
	attachment.bone_name = String(HEAD_BONE)
	_skeleton.add_child(attachment)
	var tell := ParryTell.new()
	tell.name = "ParryTell"
	var rest: Transform3D = _skeleton.get_bone_global_rest(bone)
	# Between the eyes, in the rest pose: the head bone is 1.46 m up, the snout points to -Z.
	tell.position = rest.affine_inverse() * TELL_AT_REST
	tell.glint_size_m = 0.45
	tell.light_energy = 1.0
	var meshes: Array[MeshInstance3D] = [_body_mesh]
	tell.target_meshes = meshes
	attachment.add_child(tell)
	make_glint_lazy(tell)


## The tree over the glb's own `AnimationPlayer`: `state` picks locomotion (`loco`: idle <-> run by
## speed), the pounce (`pounce`, seeked), the parry stagger or the death; `hit` lays a one-shot
## flinch over locomotion.
func _build_animation_tree() -> void:
	var player := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		push_error("JackalPouncerVisual: %s has no AnimationPlayer" % GLB_PATH_POUNCER)
		return
	for clip: StringName in [ANIM_IDLE, ANIM_RUN, ANIM_POUNCE, ANIM_STAGGER, ANIM_HIT, ANIM_DEATH]:
		if not player.has_animation(clip):
			push_error("JackalPouncerVisual: %s has no animation %s" % [GLB_PATH_POUNCER, clip])
			return
	for clip: StringName in [ANIM_IDLE, ANIM_RUN]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for clip: StringName in [ANIM_POUNCE, ANIM_STAGGER, ANIM_HIT, ANIM_DEATH]:
		player.get_animation(clip).loop_mode = Animation.LOOP_NONE

	var graph := AnimationNodeBlendTree.new()
	var idle := AnimationNodeAnimation.new()
	idle.animation = ANIM_IDLE
	var run := AnimationNodeAnimation.new()
	run.animation = ANIM_RUN
	var run_speed := AnimationNodeTimeScale.new()
	var loco := AnimationNodeBlend2.new()
	var pounce_clip := AnimationNodeAnimation.new()
	pounce_clip.animation = ANIM_POUNCE
	var pounce_seek := AnimationNodeTimeSeek.new()
	var stagger := AnimationNodeAnimation.new()
	stagger.animation = ANIM_STAGGER
	var death := AnimationNodeAnimation.new()
	death.animation = ANIM_DEATH
	var state := AnimationNodeTransition.new()
	state.input_count = 4
	state.set_input_name(0, &"loco")
	state.set_input_name(1, &"pounce")
	state.set_input_name(2, &"stagger")
	state.set_input_name(3, &"death")
	state.xfade_time = XFADE_S
	var hit_clip := AnimationNodeAnimation.new()
	hit_clip.animation = ANIM_HIT
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = HIT_FADE_S
	hit.fadeout_time = HIT_FADE_S

	graph.add_node(&"idle", idle)
	graph.add_node(&"run", run)
	graph.add_node(&"run_speed", run_speed)
	graph.add_node(&"loco", loco)
	graph.add_node(&"pounce_clip", pounce_clip)
	graph.add_node(&"pounce", pounce_seek)
	graph.add_node(&"stagger", stagger)
	graph.add_node(&"death", death)
	graph.add_node(&"state", state)
	graph.add_node(&"hit_clip", hit_clip)
	graph.add_node(&"hit", hit)
	graph.connect_node(&"run_speed", 0, &"run")
	graph.connect_node(&"loco", 0, &"idle")
	graph.connect_node(&"loco", 1, &"run_speed")
	graph.connect_node(&"pounce", 0, &"pounce_clip")
	graph.connect_node(&"state", 0, &"loco")
	graph.connect_node(&"state", 1, &"pounce")
	graph.connect_node(&"state", 2, &"stagger")
	graph.connect_node(&"state", 3, &"death")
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
	_tree.set(&"parameters/state/transition_request", "loco")
	_tree.advance(0.0)
