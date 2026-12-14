class_name BruteVisual
extends Node3D
## The Brute (D-001 heavy gunner) wears the rigged team model `brute_rigged_runtime.glb` (#957, #1005; reduced to
## at most 8k tris by `art_tools/optimise_brute_rigged.py`) under `VisualRoot`, driven by an `AnimationTree` (#1798)
## like `JackalPouncerVisual`. Faces -Z. The rigid parts (`gatling_arm`, `gatling_barrel`, `feed_drum`, `rear_tank`)
## hang on their bones; `body`, `torso` and `head` are joined into one skinned `torso` mesh (one draw, one ink hull);
## the four legs are skinned. The feed drum and rear tank are the amber weakpoints; their broken versions come from
## `brute.glb` and take their place when they break.
##
## The game's timing drives the animation: the attack clips are seeked from the progress the AI passes in, so a blow
## lands on the frame it always did. Spin-up is white-hot (`#fff4e0` glow + light), never cyan: it cannot be parried.

const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const GLB_PATH := "res://art/enemies/brute/brute_rigged_runtime.glb"
## The static model: only its two broken-weakpoint meshes are used (the rig has none).
const BROKEN_GLB_PATH := "res://art/enemies/brute/brute.glb"
## The rigged glb embeds no images; this is bound to the material named `brute`.
const BODY_ALBEDO := preload("res://art/enemies/brute/brute_brute_albedo.png")
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const PART_NAMES: Array[String] = [
	"body", "torso", "head", "leg_fl", "leg_fr", "leg_rl", "leg_rr", "gatling_arm", "gatling_barrel",
	"feed_drum", "rear_tank",
]
## Rigid parts that hang on a bone (the legs are skinned already).
const RIGID_PARTS: Array[String] = ["body", "torso", "head", "gatling_arm", "gatling_barrel", "feed_drum", "rear_tank"]
## The barrel cluster's own long axis in the `gatling_barrel` mesh (#1956): the sculpt's cluster sits about 14 degrees
## off the part's Z and beside its origin, so it is spun about this line, measured from the mesh (the centres of the
## muzzle ends and of the rear drum). `test_brute_barrel.gd` checks it against the mesh after a re-export.
const BARREL_AXIS_POINT := Vector3(0.149, 0.044, 0.0)
## Unit direction of that line, pointing from the muzzle back to the rear drum.
const BARREL_AXIS := Vector3(0.2443, 0.0713, 0.9671)
## Only these parts get the ink hull (each hull is one more draw; enemy draw budget, #1235). Legs and the broken
## variants go without; the hull still reads the silhouette at 20 m. `torso` includes `body` and `head`.
const INKED_PARTS: Array[String] = ["torso", "gatling_arm", "gatling_barrel", "feed_drum", "rear_tank"]
## Joined into the skinned `torso` at load, each vertex 100 % on its own bone.
const MERGED_INTO_TORSO: Array[String] = ["body", "head"]
const AMBER_MATERIAL_NAME := "brute_amber"
const OUTLINE_GROW_M := 0.025
const GLOW_IDLE := 0.06
const GLOW_FLASH := 1.1

const INK_COLOR := Color("#141012")
const STEEL := Color("#7c7f84")
const AMBER := Color("#ffb21f")
const AMBER_EMISSION := Color("#ff7b00")
const WHITE_HOT := Color("#fff4e0")

const DEATH_TOPPLE_DEG := 18.0
const DEATH_TOPPLE_S := 0.7
## The fade ends this long before the Brute is freed, so the last frames show nothing.
const DEATH_FADE_MARGIN_S := 0.1

## The inputs of the tree's `state` node, in this order (`loco` = the idle / walk blend).
const CLIPS: Array[StringName] = [
	&"loco", &"gatling_sweep", &"backhand", &"stomp", &"charge_windup", &"charge", &"wall_stun", &"stagger", &"death",
]
const LOOPING: Array[StringName] = [&"idle", &"walk", &"charge"]
## Seconds into each clip (30 fps) at the marks the game's timing is mapped onto.
const SPINUP_END_S := 1.0
const SWEEP_END_S := 3.0
const GATLING_END_S := 3.4
const BACKHAND_HIT_S := 0.7
const BACKHAND_END_S := 52.0 / 30.0
const STOMP_HIT_S := 1.0
const STOMP_END_S := 58.0 / 30.0
const WINDUP_END_S := 0.6
const CHARGE_LOOP_S := 14.0 / 30.0
const WALL_END_S := 2.0
const STAGGER_HOLD_FROM_S := 5.0 / 30.0
const STAGGER_HOLD_TO_S := 22.0 / 30.0
const STAGGER_END_S := 1.0
## The death clip lies flat by here; it gets this far within `DEATH_PLAY_S`.
const DEATH_DOWN_S := 46.0 / 30.0
const DEATH_PLAY_S := 1.0
## The follow-through after a blow is squeezed into `Brute.RECOVER_S`.
const FOLLOW_S := 0.7
## Ground speeds the loops were keyed at.
const WALK_CLIP_MPS := 2.2
const CHARGE_CLIP_MPS := 12.0
const XFADE_S := 0.1
const HIT_FADE_S := 0.04
const BLEND_RATE := 10.0
## Fallbacks (the real values are read off the model in `_build_rig`).
const DRUM_POS := Vector3(-0.59, 2.8, -0.57)
const MUZZLE_POS := Vector3(-0.1, 1.85, -2.7)
const TANK_POS := Vector3(-0.09, 1.93, 0.2)
## Pivot of the gatling arm in the glb; `Brute` offsets its parry tell from it.
const ARM_PIVOT := Vector3(0.522, 2.744, -0.987)
## `Brute.MUZZLE_LOCAL`, which it uses for the tell offset.
const TELL_MUZZLE_LOCAL := Vector3(0.9, 2.45, -2.5)
const SCORCH := Color("#2a1f1a")
const STOMP_RING := Color("#ff4a1c")
## Enraged: the hide turns a hot red and pulses (never cyan, amber or white-hot).
const RAGE_TINT := Color(1.0, 0.42, 0.34)
const RAGE_PULSE_HZ := 2.0
const PLATE_COLOR := Color("#4a3a34")
const PLATE_FALL_S := 0.7

var _model: Node3D
var _part_drum: MeshInstance3D
var _part_tank: MeshInstance3D
## The broken variants are not kept as nodes (a hidden mesh still costs a draw item): on break the drum / tank
## node takes over their mesh, transform and material.
var _stump_mesh: Mesh
var _mat_stump: ShaderMaterial
var _burst_mesh: Mesh
var _part_barrel: MeshInstance3D
var _arm_anchor: Node3D
var _drum_center: Vector3 = DRUM_POS
var _tank_center: Vector3 = TANK_POS
var _muzzle_pos: Vector3 = MUZZLE_POS
var _muzzle_in_barrel: Vector3 = Vector3.ZERO
var _body_meshes: Array[MeshInstance3D] = []
var _barrel_angle: float = 0.0
var _skeleton: Skeleton3D
var _tree: AnimationTree
var _clip: StringName = &"loco"
var _clip_t: float = 0.0
var _walk_blend: float = 0.0
## The blow has landed (or the sweep is over) and the follow-through plays on its own.
var _following: bool = false
var _sweeping: bool = false
## The gun is turned onto the line of fire by this much (0 = as the clip has it).
var _aim_weight: float = 0.0
var _aim_yaw: float = 0.0
var _aim_pitch: float = 0.0
## Stagger / wall stun: seconds spent and length of the game's stun.
var _stun_t: float = 0.0
var _stun_s: float = 0.0
var _heat_light: OmniLight3D
const INK_DUST := Color(0.08, 0.063, 0.071)
var _tracer: Node3D
var _sparks: CPUParticles3D
var _mat_barrel: ShaderMaterial
var _mat_drum: ShaderMaterial
var _mat_tank: ShaderMaterial
var _mat_burst: ShaderMaterial
var _arm_pivot: MeshInstance3D
var _arm_meshes: Array[MeshInstance3D] = []
var _tank_blast: CPUParticles3D
var _tank_detonated: bool = false
var _tank_flash_left: float = 0.0
var _streak: MeshInstance3D
var _streak_mat: StandardMaterial3D
var _ring_group: Node3D
var _ring_edge: MeshInstance3D
var _ring_disk: MeshInstance3D
var _ring_mat: StandardMaterial3D

## Bolted-on armour plates (boxes in this node's space), shed as he is hurt.
var _torso: MeshInstance3D
## The bare torso's surface arrays; the plates still on are added to a copy.
var _torso_arrays: Array = []
var _plate_boxes: Array[AABB] = []
## Skin bind and texture spot (gun metal) the plates use.
var _plate_bind: int = 0
var _plate_uv: Vector2 = Vector2.ZERO
## The hide materials that redden on enrage, and how long he has been enraged (< 0 = calm).
var _hide_mats: Array[ShaderMaterial] = []
var _rage_t: float = -1.0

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


## Armour plates still bolted on.
func get_armour_plates() -> int:
	return _plate_boxes.size()


## One plate tears off and falls, with sparks and a flinch.
func shed_armour() -> void:
	if _torso == null or _plate_boxes.is_empty() or _dead:
		return
	var box: AABB = _plate_boxes.pop_back()
	var debris := MeshInstance3D.new()
	debris.name = "ShedPlate"
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PLATE_COLOR
	mesh.material = mat
	debris.mesh = mesh
	debris.top_level = true
	add_child(debris)
	var from: Vector3 = to_global(box.get_center())
	debris.global_position = from
	var away: Vector3 = from - global_position
	away.y = 0.0
	var land := Vector3(from.x, global_position.y + 0.1, from.z) + away.normalized() * 1.4
	var tw := debris.create_tween().set_parallel(true)
	tw.tween_property(debris, "global_position", land, PLATE_FALL_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(debris, "rotation", Vector3(4.0, 2.0, 3.0), PLATE_FALL_S)
	tw.chain().tween_interval(1.0)
	tw.chain().tween_callback(debris.queue_free)
	_sparks.global_position = from
	_sparks.restart()
	_sparks.emitting = true
	_rebuild_torso()
	if _tree != null:
		_tree.set(&"parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Red hide from now on, and black-red smoke off his back.
func enrage() -> void:
	if _rage_t >= 0.0:
		return
	_rage_t = 0.0
	_pulse_rage(0.0)
	var smoke := CPUParticles3D.new()
	smoke.name = "RageSmoke"
	smoke.amount = 28
	smoke.lifetime = 0.9
	smoke.direction = Vector3.UP
	smoke.spread = 30.0
	smoke.initial_velocity_min = 1.5
	smoke.initial_velocity_max = 3.0
	smoke.gravity = Vector3(0.0, 1.5, 0.0)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(0.5, 0.2, 0.7)
	var puff := BoxMesh.new()
	puff.size = Vector3(0.16, 0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#5a100c")
	puff.material = mat
	smoke.mesh = puff
	smoke.position = Vector3(0.0, 2.7, 0.3)
	add_child(smoke)


func is_enraged_look() -> bool:
	return _rage_t >= 0.0


func _pulse_rage(delta: float) -> void:
	if _rage_t < 0.0:
		return
	_rage_t += delta
	var wave: float = 0.5 + 0.5 * cos(_rage_t * TAU * RAGE_PULSE_HZ)
	var tint: Color = Color.WHITE.lerp(RAGE_TINT, 0.65 + 0.35 * wave)
	for mat: ShaderMaterial in _hide_mats:
		mat.set_shader_parameter(&"albedo_color", tint)


## Three plates on the flanks and chest, in this node's space, sized to the body's mesh.
func _plan_plates(body: MeshInstance3D) -> void:
	var local: AABB = global_transform.affine_inverse() * body.global_transform * body.get_aabb()
	var centre: Vector3 = local.get_center()
	var half: Vector3 = local.size * 0.5
	# Two slabs on the flanks and one over the chest, pulled in so they sit on the hide.
	var flank := Vector3(0.07, half.y * 0.42, half.z * 0.5)
	_plate_boxes = [
		AABB(centre + Vector3(-half.x * 0.82, 0.0, half.z * 0.3) - flank * 0.5, flank),
		AABB(centre + Vector3(half.x * 0.82, 0.0, half.z * 0.3) - flank * 0.5, flank),
	]
	var chest := Vector3(half.x * 0.7, half.y * 0.32, 0.07)
	_plate_boxes.append(AABB(centre + Vector3(0.0, -half.y * 0.2, -half.z * 0.9) - chest * 0.5, chest))


## The plates are part of the skinned torso's one surface (no draw item of their own, and they get the ink hull,
## the hit flash and the rage tint): the torso mesh is the bare hide plus the plates still on.
func _rebuild_torso() -> void:
	var out: Array = _torso_arrays.duplicate()
	var verts: PackedVector3Array = (out[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals: PackedVector3Array = (out[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var uvs: PackedVector2Array = (out[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
	var bones: PackedInt32Array = (out[Mesh.ARRAY_BONES] as PackedInt32Array).duplicate()
	var weights: PackedFloat32Array = (out[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).duplicate()
	var indices: PackedInt32Array = (out[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	var to_skeleton: Transform3D = _skeleton.global_transform.affine_inverse() * global_transform
	for box: AABB in _plate_boxes:
		var plate := BoxMesh.new()
		plate.size = box.size
		var arrays: Array = plate.get_mesh_arrays()
		var xform: Transform3D = to_skeleton * Transform3D(Basis(), box.get_center())
		var base: int = verts.size()
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			verts.append(xform * v)
			uvs.append(_plate_uv)
			bones.append_array(PackedInt32Array([_plate_bind, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		for n: Vector3 in arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array:
			normals.append((xform.basis * n).normalized())
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(base + index)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = indices
	# Read back from a mesh the arrays carry tangents the plates have none of; the comic shader needs none.
	out[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var mat: Material = _torso.get_surface_override_material(0)
	_torso.mesh = mesh
	_torso.set_surface_override_material(0, mat)


func is_tracer_visible() -> bool:
	return _tracer != null and _tracer.visible


## The animation tree driving the rig (`null` when the model failed to load), for tests and proofs.
func get_animation_tree() -> AnimationTree:
	return _tree


func get_skeleton() -> Skeleton3D:
	return _skeleton


## The clip on show (`loco` is the idle / walk blend) and how far into it, for tests and proofs.
func get_clip() -> StringName:
	return _clip


func get_clip_time() -> float:
	return _clip_t


## `speed_ratio` is the Brute's speed over its walk speed: idle <-> walk blended by it. Steps the animation tree
## by `delta` (manual, so a paused or headless game agrees).
func update_pose(delta: float, speed_ratio: float) -> void:
	if not _dead:
		_pulse_rage(delta)
		if _drum_flash_left > 0.0:
			_drum_flash_left = maxf(_drum_flash_left - delta, 0.0)
			_refresh_drum_emission()
		if _tank_flash_left > 0.0:
			_tank_flash_left = maxf(_tank_flash_left - delta, 0.0)
			_refresh_tank_emission()
	if _tree == null:
		return
	_advance_clip(delta)
	var target: float = smoothstep(0.03, 0.35, speed_ratio)
	_walk_blend = target if delta <= 0.0 else lerpf(_walk_blend, target, clampf(delta * BLEND_RATE, 0.0, 1.0))
	_tree.set(&"parameters/loco/blend_amount", _walk_blend)
	var walk_scale: float = clampf(speed_ratio * Tune.data.brute_walk_speed / WALK_CLIP_MPS, 0.4, 1.6)
	_tree.set(&"parameters/walk_speed/scale", -walk_scale if _is_backing_off() else walk_scale)
	if _clip != &"loco":
		_tree.set("parameters/%s/seek_request" % _clip, _clip_t)
	_tree.advance(delta)
	_hold_barrel_bone()
	_aim_gun()
	if not _dead:
		_spin_barrels(delta)
		if _tracer.visible:
			_tracer.position = to_local(_part_barrel.to_global(_muzzle_in_barrel))
	_follow_hitboxes()


## `level` 0..1: barrels heat toward white-hot and spin faster as the gatling spools up.
func set_spinup(level: float) -> void:
	_heat = clampf(level, 0.0, 1.0)
	_spin_speed = lerpf(0.0, 22.0, _heat * _heat)
	_apply_heat()
	if _heat > 0.0 and not _dead:
		_show(&"gatling_sweep", _heat * SPINUP_END_S)
		_sweeping = false
		_following = false
		_aim_weight = _heat
		_aim_yaw = 0.0
		_aim_pitch = 0.0


## Spun up and firing: full heat, full spin. The tracer lies along `sweep_yaw` (radians off forward)
## and tilts by `pitch` (radians, positive is up) so it points at the height of what it is hitting.
## The gun is turned the same way.
func set_firing(active: bool, sweep_yaw: float = 0.0, pitch: float = 0.0) -> void:
	if active:
		_heat = 1.0
		_spin_speed = 30.0
		_apply_heat()
		_tracer.visible = true
		_tracer.position = _muzzle_pos
		_tracer.rotation = Vector3(pitch, sweep_yaw, 0.0)
		if not _dead:
			_show(&"gatling_sweep", maxf(_clip_t if _clip == &"gatling_sweep" else 0.0, SPINUP_END_S))
			_sweeping = true
			_following = false
			_aim_weight = 1.0
			_aim_yaw = sweep_yaw
			_aim_pitch = pitch
	else:
		_tracer.visible = false


## Gatling off: heat drops and barrels spin down.
func cool_down() -> void:
	_tracer.visible = false
	_heat = 0.0
	_spin_speed = 4.0
	_apply_heat()
	if _clip == &"gatling_sweep" and not _following:
		if _sweeping:
			_following = true
			_clip_t = SWEEP_END_S
		else:
			_show(&"loco", 0.0)
		_sweeping = false


func break_drum() -> void:
	if _drum_broken:
		return
	_drum_broken = true
	_swap_part(_part_drum, _stump_mesh, _mat_stump)
	_mat_drum = null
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
	if is_weakpoint:
		_tank_flash_left = 0.14
		_refresh_tank_emission()
	if _tree != null and _clip == &"loco" and not _dead:
		_tree.set(&"parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func is_tank_detonated() -> bool:
	return _tank_detonated


## Meshes of the barrel arm (the cyan backhand tell wraps these).
func get_barrel_arm_meshes() -> Array[MeshInstance3D]:
	return _arm_meshes


func get_arm_anchor() -> Node3D:
	return _arm_anchor


## 0..1 charge wind-up: head and shoulders drop, the left fore hoof paws the ground. Not cyan.
func set_charge_windup(progress: float) -> void:
	if progress > 0.0 and not _dead:
		_show(&"charge_windup", clampf(progress, 0.0, 1.0) * WINDUP_END_S)


## Thin ink-dust quad on the floor along the charge line (wind-up only). Created on demand and
## freed when `active` goes false. `progress` 0..1 fades it in.
func set_charge_streak(active: bool, length_m: float, progress: float) -> void:
	if not active:
		if _streak != null:
			_streak.queue_free()
			_streak = null
			_streak_mat = null
		return
	if _streak == null:
		_streak_mat = StandardMaterial3D.new()
		_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_streak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_streak_mat.albedo_color = Color(INK_DUST.r, INK_DUST.g, INK_DUST.b, 0.0)
		var quad := QuadMesh.new()
		quad.orientation = PlaneMesh.FACE_Y
		quad.size = Vector2(1.6, maxf(length_m, 1.0))
		quad.material = _streak_mat
		_streak = MeshInstance3D.new()
		_streak.name = "ChargeStreak"
		_streak.mesh = quad
		_streak.top_level = true
		_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_streak)
	# Lay it flat on the floor under the Brute, running along its facing (unaffected by the head-drop pitch).
	var fwd := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var origin: Vector3 = global_position
	_streak.global_transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)),
			Vector3(origin.x, 0.05, origin.z) + fwd * (length_m * 0.5))
	_streak_mat.albedo_color.a = 0.3 + 0.45 * clampf(progress, 0.0, 1.0)


## Running flat out, head low.
func set_charging(active: bool) -> void:
	if _dead:
		return
	if active:
		_show(&"charge", 0.0)
	elif _clip == &"charge":
		_show(&"loco", 0.0)


## Back to the neutral stance (after a charge, backhand or stomp). A stun plays on by itself.
func clear_attack_pose() -> void:
	set_charge_streak(false, 0.0, 0.0)
	if not _dead and _clip in [&"backhand", &"stomp", &"charge_windup", &"charge"]:
		_show(&"loco", 0.0)
	set_stomp_ring(0.0, 0.0)


## 0..1 backhand wind-up: the barrel arm swings out and back, then across so it connects as `progress` reaches 1.
func set_backhand_tell(progress: float) -> void:
	if not _dead:
		_show(&"backhand", clampf(progress, 0.0, 1.0) * BACKHAND_HIT_S)
		_following = false


## The blow has arrived: the arm follows through.
func backhand_strike() -> void:
	if not _dead:
		_show(&"backhand", BACKHAND_HIT_S)
		_following = true


## 0..1 stomp wind-up: the front rears up and the hooves land as `progress` reaches 1, while a red ground ring
## grows out to `radius_m`.
func set_stomp_tell(progress: float, radius_m: float) -> void:
	if not _dead:
		_show(&"stomp", clampf(progress, 0.0, 1.0) * STOMP_HIT_S)
		_following = false
	set_stomp_ring(progress, radius_m)


func stomp_slam() -> void:
	if not _dead:
		_show(&"stomp", STOMP_HIT_S)
		_following = true


## A stagger of `duration_s`: flinch back, hold, recover as it ends.
func play_stagger(duration_s: float) -> void:
	_play_stun(&"stagger", duration_s)


## The charge ran into a wall: a stun of `duration_s`.
func play_wall_stun(duration_s: float) -> void:
	_play_stun(&"wall_stun", duration_s)


func end_stagger() -> void:
	if not _dead and _clip in [&"stagger", &"wall_stun"]:
		_show(&"loco", 0.0)


## `progress` 0 hides the ring; the edge sweeps outward and the disk marks the danger area.
func set_stomp_ring(progress: float, radius_m: float) -> void:
	if _ring_group == null:
		if progress <= 0.0:
			return
		_build_stomp_ring() # built on the first stomp: a ring that is never drawn costs no items at spawn
	_ring_group.visible = progress > 0.0
	if progress <= 0.0:
		return
	var r: float = maxf(radius_m, 0.1)
	_ring_edge.scale = Vector3(r * progress, 1.0, r * progress)
	_ring_disk.scale = Vector3(r, 1.0, r)
	_ring_mat.albedo_color.a = 0.15 + 0.2 * progress


## The rear tank goes up: blast, flash, and a scorched stump that is still a x2.5 weakpoint.
func detonate_tank() -> void:
	if _tank_detonated:
		return
	_tank_detonated = true
	_swap_part(_part_tank, _burst_mesh, _mat_burst)
	_tank_flash_left = 0.0
	_tank_blast.restart()
	_tank_blast.emitting = true
	if _mat_burst != null: # emissive flash, no light (enemy budget: one light)
		_mat_burst.set_shader_parameter(&"emissive_enabled", true)
		_mat_burst.set_shader_parameter(&"emissive_energy", 14.0)
		var tw := create_tween()
		tw.tween_property(_mat_burst, "shader_parameter/emissive_energy", GLOW_IDLE, 0.5)


## The collapse (#749): the death clip with an 18 degree roll over `DEATH_TOPPLE_S`, the rear tank bursts if
## still whole, then the body fades out by `collapse_s` (the Brute frees itself then).
func play_death(_by_weakpoint: bool, collapse_s: float = 1.4) -> void:
	_dead = true
	_tracer.visible = false
	_heat = 0.0
	_apply_heat()
	_show(&"death", 0.0)
	set_charge_streak(false, 0.0, 0.0)
	set_stomp_ring(0.0, 0.0)
	var tw := create_tween()
	tw.tween_property(self, "rotation:z", deg_to_rad(DEATH_TOPPLE_DEG), DEATH_TOPPLE_S)
	tw.tween_callback(detonate_tank) # does nothing if the tank already burst
	var fade_s: float = maxf(collapse_s - DEATH_TOPPLE_S - DEATH_FADE_MARGIN_S, 0.05)
	tw.tween_method(_set_body_fade, 0.0, 1.0, fade_s)


## Whether the death collapse has started.
func is_dying() -> bool:
	return _dead


func _set_body_fade(amount: float) -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.transparency = amount


func _apply_heat() -> void:
	if _mat_barrel == null:
		return
	_mat_barrel.set_shader_parameter(&"emissive_energy", _heat * 4.5)
	_mat_barrel.set_shader_parameter(&"albedo_color", Color.WHITE.lerp(WHITE_HOT, _heat * 0.6))
	_heat_light.visible = _heat > 0.02
	_heat_light.light_energy = _heat * 6.0


func _refresh_tank_emission() -> void:
	if _mat_tank == null or _tank_detonated:
		return
	var flash: float = clampf(_tank_flash_left / 0.14, 0.0, 1.0)
	_mat_tank.set_shader_parameter(&"emissive_energy", lerpf(GLOW_IDLE, GLOW_FLASH, flash))


func _refresh_drum_emission() -> void:
	if _mat_drum == null:
		return
	var flash: float = clampf(_drum_flash_left / 0.14, 0.0, 1.0)
	_mat_drum.set_shader_parameter(&"emissive_energy", lerpf(GLOW_IDLE, GLOW_FLASH, flash))


func _build_rig() -> void:
	var model: Node3D = GLB_LOADER.new()
	model.name = "Model"
	model.set("glb_path", GLB_PATH)
	model.set("disable_shadows", false)
	add_child(model)
	var parts: Dictionary = {} # part name -> MeshInstance3D
	for part_name: String in PART_NAMES:
		var part := _find_mesh(model, part_name)
		if part == null:
			push_error("BruteVisual: %s has no part %s" % [GLB_PATH, part_name])
			model.queue_free()
			return
		parts[part_name] = part
	_model = model
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D

	# Materials: one comic material per source (shared), own copies for the parts that glow on their own.
	var painted := StandardMaterial3D.new()
	painted.resource_name = "brute"
	painted.albedo_texture = BODY_ALBEDO
	var shared: Dictionary = {}
	for part_name: String in PART_NAMES:
		var part: MeshInstance3D = parts[part_name]
		for i: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			if source.resource_name != AMBER_MATERIAL_NAME:
				source = painted
			var own: bool = part_name in ["feed_drum", "rear_tank", "gatling_barrel"]
			var mat: ShaderMaterial
			if own:
				mat = _make_model_mat(source, part_name)
			else:
				var key: String = "%d_%s" % [source.get_instance_id(), part_name in INKED_PARTS]
				if not shared.has(key):
					shared[key] = _make_model_mat(source, part_name)
				mat = shared[key]
			part.set_surface_override_material(i, mat)
			if part_name == "feed_drum":
				_mat_drum = mat
			elif part_name == "rear_tank":
				_mat_tank = mat
			elif part_name == "gatling_barrel":
				_mat_barrel = mat
			elif not mat in _hide_mats and source.resource_name != AMBER_MATERIAL_NAME:
				_hide_mats.append(mat)
	_load_broken_parts()

	var body_part: MeshInstance3D = parts["body"]
	_plan_plates(body_part)
	var body_bone: int = _skeleton.find_bone((body_part.get_parent() as BoneAttachment3D).bone_name)
	_plate_bind = _bind_of((parts["leg_fl"] as MeshInstance3D).skin, body_bone)
	var gun_metal: PackedVector2Array = (parts["gatling_barrel"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	_plate_uv = gun_metal[0]

	# One skinned torso replaces three rigid meshes; the other rigid parts get an upright local space.
	var joined: Array[MeshInstance3D] = [parts["torso"]]
	for part_name: String in MERGED_INTO_TORSO:
		joined.append(parts[part_name])
	parts["torso"] = _skin_together(joined, parts["leg_fl"])
	_torso = parts["torso"]
	_torso_arrays = _torso.mesh.surface_get_arrays(0)
	_rebuild_torso()
	for part_name: String in RIGID_PARTS:
		if part_name != "torso" and not part_name in MERGED_INTO_TORSO:
			_stand_upright(parts[part_name])

	_part_drum = parts["feed_drum"]
	_part_tank = parts["rear_tank"]
	_part_barrel = parts["gatling_barrel"]
	_arm_pivot = parts["gatling_arm"]
	for part_name: String in ["torso", "leg_fl", "leg_fr", "leg_rl", "leg_rr", "gatling_arm", "gatling_barrel"]:
		_body_meshes.append(parts[part_name])
	_arm_meshes.append(_arm_pivot)
	_arm_meshes.append(_part_barrel)

	# Real positions of the weakpoints, the muzzle and the pivots, in this node's space (the rest pose).
	_drum_center = _part_center(_part_drum)
	_tank_center = _part_center(_part_tank)
	var barrel_box: AABB = _part_barrel.get_aabb()
	var to_muzzle: float = (barrel_box.position.z - BARREL_AXIS_POINT.z) / BARREL_AXIS.z
	_muzzle_in_barrel = BARREL_AXIS_POINT + BARREL_AXIS * to_muzzle
	_muzzle_pos = to_local(_part_barrel.to_global(_muzzle_in_barrel))
	# `Brute` places the cyan ParryTell at MUZZLE_LOCAL - ARM_PIVOT + (0, 0, 0.8) in the arm anchor's space;
	# this anchor sits so that spot lands on the real muzzle, and it swings with the arm.
	var anchor := Node3D.new()
	anchor.name = "ArmAnchor"
	_arm_pivot.add_child(anchor)
	var wanted_in_arm: Vector3 = _arm_pivot.to_local(to_global(_muzzle_pos))
	anchor.position = wanted_in_arm - (TELL_MUZZLE_LOCAL - ARM_PIVOT + Vector3(0.0, 0.0, 0.8))
	_arm_anchor = anchor
	_fit_hitboxes()
	_build_animation_tree()

	_heat_light = OmniLight3D.new()
	_heat_light.name = "HeatLight"
	_heat_light.position = _muzzle_pos + Vector3(0, 0, 0.4)
	_heat_light.light_color = WHITE_HOT
	_heat_light.omni_range = 7.0
	_heat_light.visible = false
	add_child(_heat_light)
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
	_sparks.position = _drum_center
	add_child(_sparks)
	_build_tank_fx()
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
	_tracer.position = _muzzle_pos
	var beam_mi := MeshInstance3D.new()
	beam_mi.name = "Beam"
	beam_mi.mesh = beam
	beam_mi.position = Vector3(0.0, 0.0, -15.0)
	beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracer.add_child(beam_mi)
	add_child(_tracer)


## The first mesh called `part_name` (some bones share their part's name).
func _find_mesh(root: Node, part_name: String) -> MeshInstance3D:
	var found := root.find_children(part_name, "MeshInstance3D", true, false)
	return found[0] as MeshInstance3D if not found.is_empty() else null


## The drum stump and the burst tank from the static model. They are kept as meshes, not nodes (a hidden mesh
## still costs a draw item): on break the drum / tank node takes over their mesh and material.
func _load_broken_parts() -> void:
	var broken: Node3D = GLB_LOADER.new()
	broken.set("glb_path", BROKEN_GLB_PATH)
	add_child(broken)
	for part_name: String in ["feed_drum_stump", "rear_tank_burst"]:
		var part := _find_mesh(broken, part_name)
		if part == null:
			push_error("BruteVisual: %s has no part %s" % [BROKEN_GLB_PATH, part_name])
			continue
		var mat: ShaderMaterial = _make_model_mat(part.mesh.surface_get_material(0) as BaseMaterial3D, part_name)
		if part_name == "feed_drum_stump":
			_stump_mesh = part.mesh
			_mat_stump = mat
		else:
			_burst_mesh = part.mesh
			_mat_burst = mat
	broken.free()


## Joins rigid parts into one skinned mesh under the skeleton, each vertex 100 % on the bone its part hung on.
## `like` is a skinned mesh of the same rig (its skin is shared). Returns the new mesh, named after the first.
func _skin_together(parts: Array[MeshInstance3D], like: MeshInstance3D) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for part: MeshInstance3D in parts:
		var attachment := part.get_parent() as BoneAttachment3D
		var bone: int = _skeleton.find_bone(attachment.bone_name)
		var bind: int = _bind_of(like.skin, bone)
		var xform: Transform3D = _skeleton.get_bone_global_rest(bone) * part.transform
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var base: int = verts.size()
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			verts.append(xform * v)
			bones.append_array(PackedInt32Array([bind, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		for n: Vector3 in arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array:
			normals.append((xform.basis * n).normalized())
		uvs.append_array(arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(base + index)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var joined := MeshInstance3D.new()
	joined.mesh = mesh
	joined.skin = like.skin
	joined.set_surface_override_material(0, parts[0].get_surface_override_material(0))
	var joined_name: String = parts[0].name
	for part: MeshInstance3D in parts:
		part.free()
	joined.name = joined_name
	_skeleton.add_child(joined)
	joined.skeleton = NodePath("..")
	return joined


func _bind_of(skin: Skin, bone: int) -> int:
	for i: int in skin.get_bind_count():
		var bind_name: StringName = skin.get_bind_name(i)
		var bound: int = skin.get_bind_bone(i) if bind_name == &"" else _skeleton.find_bone(bind_name)
		if bound == bone:
			return i
	push_error("BruteVisual: no skin bind for bone %d" % bone)
	return 0


## The glTF bone attachment leaves a part turned with its bone. A holder node takes that turn, so the part's own
## basis is identity and its axes are the model's (the barrel spins about its Z; the stump drops straight in).
func _stand_upright(part: MeshInstance3D) -> void:
	var holder := Node3D.new()
	holder.name = "%sRest" % part.name
	holder.transform = part.transform
	part.get_parent().add_child(holder)
	part.reparent(holder, false)
	part.transform = Transform3D.IDENTITY


## The tree over the glb's own `AnimationPlayer`: `state` picks locomotion (`loco`: idle <-> walk by speed) or
## one of the action clips, each seeked to the game's time; `hit` lays a one-shot flinch over locomotion.
func _build_animation_tree() -> void:
	var player := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		push_error("BruteVisual: %s has no AnimationPlayer" % GLB_PATH)
		return
	var wanted: Array[StringName] = [&"idle", &"walk", &"hit_react"]
	wanted.append_array(CLIPS.slice(1))
	for clip: StringName in wanted:
		if not player.has_animation(clip):
			push_error("BruteVisual: %s has no animation %s" % [GLB_PATH, clip])
			return
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if clip in LOOPING else Animation.LOOP_NONE

	var graph := AnimationNodeBlendTree.new()
	for clip: StringName in [&"idle", &"walk", &"hit_react"]:
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node("%s_clip" % clip, node)
	graph.add_node(&"walk_speed", AnimationNodeTimeScale.new())
	graph.add_node(&"loco", AnimationNodeBlend2.new())
	graph.connect_node(&"walk_speed", 0, &"walk_clip")
	graph.connect_node(&"loco", 0, &"idle_clip")
	graph.connect_node(&"loco", 1, &"walk_speed")

	var state := AnimationNodeTransition.new()
	state.input_count = CLIPS.size()
	state.xfade_time = XFADE_S
	for i: int in CLIPS.size():
		state.set_input_name(i, CLIPS[i])
	graph.add_node(&"state", state)
	graph.connect_node(&"state", 0, &"loco")
	for i: int in range(1, CLIPS.size()):
		var clip: StringName = CLIPS[i]
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node("%s_clip" % clip, node)
		graph.add_node(clip, AnimationNodeTimeSeek.new())
		graph.connect_node(clip, 0, "%s_clip" % clip)
		graph.connect_node(&"state", i, clip)

	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = HIT_FADE_S
	hit.fadeout_time = HIT_FADE_S
	graph.add_node(&"hit", hit)
	graph.connect_node(&"hit", 0, &"state")
	graph.connect_node(&"hit", 1, &"hit_react_clip")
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


func _show(clip: StringName, time_s: float) -> void:
	_clip_t = time_s
	if clip == _clip:
		return
	_clip = clip
	_following = false
	if clip != &"gatling_sweep":
		_sweeping = false
	if _tree != null:
		_tree.set(&"parameters/state/transition_request", String(clip))
		if clip != &"loco":
			_tree.set(&"parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


func _play_stun(clip: StringName, duration_s: float) -> void:
	if _dead:
		return
	_stun_t = 0.0
	_stun_s = maxf(duration_s, 0.05)
	_show(clip, 0.0)


## Moves the clips the visual times itself (everything the AI passes no progress for).
func _advance_clip(delta: float) -> void:
	match _clip:
		&"gatling_sweep":
			if _following:
				_clip_t += delta
				_aim_weight = move_toward(_aim_weight, 0.0, delta * 4.0)
				if _clip_t >= GATLING_END_S:
					_show(&"loco", 0.0)
			elif _sweeping:
				var rate: float = (SWEEP_END_S - SPINUP_END_S) / maxf(0.1, Tune.data.brute_gatling_sweep_s)
				_clip_t = minf(_clip_t + delta * rate, SWEEP_END_S)
		&"backhand":
			if _following:
				_clip_t = minf(_clip_t + delta * (BACKHAND_END_S - BACKHAND_HIT_S) / FOLLOW_S, BACKHAND_END_S)
		&"stomp":
			if _following:
				_clip_t = minf(_clip_t + delta * (STOMP_END_S - STOMP_HIT_S) / FOLLOW_S, STOMP_END_S)
		&"charge":
			_clip_t = fmod(_clip_t + delta * Tune.data.brute_charge_speed_mps / CHARGE_CLIP_MPS, CHARGE_LOOP_S)
		&"wall_stun", &"stagger":
			_stun_t += delta
			if _stun_t >= _stun_s:
				_show(&"loco", 0.0)
			elif _clip == &"wall_stun":
				_clip_t = _stun_t * WALL_END_S / _stun_s
			else:
				_clip_t = _stagger_time(_stun_t, _stun_s - _stun_t)
		&"death":
			_clip_t = minf(_clip_t + delta * DEATH_DOWN_S / DEATH_PLAY_S, DEATH_DOWN_S)


## Into the stagger pose, rock inside the clip's hold for as long as the stun lasts, out again as it ends.
func _stagger_time(spent_s: float, left_s: float) -> float:
	var out_s: float = STAGGER_END_S - STAGGER_HOLD_TO_S
	if left_s <= out_s:
		return STAGGER_END_S - left_s
	if spent_s <= STAGGER_HOLD_FROM_S:
		return spent_s
	return STAGGER_HOLD_FROM_S + pingpong(spent_s - STAGGER_HOLD_FROM_S, STAGGER_HOLD_TO_S - STAGGER_HOLD_FROM_S)


## Turns the barrel mesh about its own long axis.
func _spin_barrels(delta: float) -> void:
	_barrel_angle = wrapf(_barrel_angle + _spin_speed * delta, -PI, PI)
	var turn := Basis(BARREL_AXIS.normalized(), _barrel_angle)
	_part_barrel.transform = Transform3D(turn, BARREL_AXIS_POINT - turn * BARREL_AXIS_POINT)


## The barrels are spun by code only: the clips key the `barrel` bone too (`gatling_sweep` up to 170 degrees) about
## the bone's own origin, which is beside the cluster, so those keys are overridden every step.
func _hold_barrel_bone() -> void:
	var barrel: int = _skeleton.find_bone("barrel")
	_skeleton.set_bone_pose_rotation(barrel, _skeleton.get_bone_rest(barrel).basis.get_rotation_quaternion())


## Turns the gun bone onto the line of fire (the clip alone would sweep it on its own arc).
func _aim_gun() -> void:
	if _clip != &"gatling_sweep" or _aim_weight <= 0.0:
		return
	var gun: int = _skeleton.find_bone("gatling")
	var parent: int = _skeleton.get_bone_parent(gun)
	var wanted: Basis = Basis.from_euler(Vector3(_aim_pitch, _aim_yaw, 0.0)) * _skeleton.get_bone_global_rest(gun).basis
	var local: Basis = _skeleton.get_bone_global_pose(parent).basis.inverse() * wanted
	var posed: Quaternion = _skeleton.get_bone_pose_rotation(gun)
	_skeleton.set_bone_pose_rotation(gun, posed.slerp(local.get_rotation_quaternion(), _aim_weight))


func _is_backing_off() -> bool:
	var host := get_parent() as CharacterBody3D
	return host != null and host.velocity.dot(-host.global_basis.z) < -0.1


func _swap_part(part: MeshInstance3D, mesh: Mesh, mat: Material) -> void:
	part.mesh = mesh
	part.set_surface_override_material(0, mat)


## Centre of a part's mesh in this node's space.
func _part_center(part: MeshInstance3D) -> Vector3:
	return to_local(part.to_global(part.get_aabb().get_center()))


## Brute's `DrumHitbox` / `TankHitbox` sit on the real drum and tank (a lone visual has no host to fit).
func _fit_hitboxes() -> void:
	var host := get_parent()
	if host == null:
		return
	_fit_hitbox(host.get_node_or_null("DrumHitbox") as Node3D, _part_drum, _drum_center)
	_fit_hitbox(host.get_node_or_null("TankHitbox") as Node3D, _part_tank, _tank_center)


## The spheres ride on the parts as the clips move them (and on the stump / burst tank once broken): a shot lands
## where the part is drawn (#1918). Run after the tree has stepped.
func _follow_hitboxes() -> void:
	var host := get_parent()
	if host == null:
		return
	_follow_hitbox(host.get_node_or_null("DrumHitbox") as Node3D, _part_drum)
	_follow_hitbox(host.get_node_or_null("TankHitbox") as Node3D, _part_tank)


## Read from the bone's pose, not the part's `global_transform`: the `BoneAttachment3D` above it only catches up at
## the end of the frame.
func _follow_hitbox(box: Node3D, part: MeshInstance3D) -> void:
	if box == null:
		return
	var holder := part.get_parent() as Node3D
	var attachment := holder.get_parent() as BoneAttachment3D
	var pose: Transform3D = _skeleton.get_bone_global_pose(_skeleton.find_bone(attachment.bone_name))
	var part_xform: Transform3D = _skeleton.global_transform * pose * holder.transform * part.transform
	box.global_position = part_xform * part.get_aabb().get_center()


func _fit_hitbox(box: Node3D, part: MeshInstance3D, center: Vector3) -> void:
	if box == null:
		return
	box.position = _host_space(center)
	for child: Node in box.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null and shape_node.shape is SphereShape3D:
			var sphere := (shape_node.shape as SphereShape3D).duplicate() as SphereShape3D
			var size: Vector3 = part.get_aabb().size
			sphere.radius = maxf(0.3, maxf(size.x, maxf(size.y, size.z)) * 0.5)
			shape_node.shape = sphere


func _host_space(local_pos: Vector3) -> Vector3:
	var host := get_parent() as Node3D
	return host.to_local(to_global(local_pos)) if host != null else local_pos


## Centre of the drum / tank in this node's space in the rest pose.
func get_drum_center() -> Vector3:
	return _drum_center


func get_tank_center() -> Vector3:
	return _tank_center


## The glb's painted material under the shared comic shader, with an ink hull. Amber parts glow.
func _make_model_mat(source: BaseMaterial3D, part_name: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", Color.WHITE if source.albedo_texture != null else source.albedo_color)
	if source.albedo_texture != null:
		mat.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	CharacterLook.apply(mat)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	mat.set_shader_parameter(&"specular_exponent", 18.0)
	if source.resource_name == AMBER_MATERIAL_NAME or part_name == "feed_drum_stump":
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER_EMISSION)
		mat.set_shader_parameter(&"emissive_energy", GLOW_IDLE)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	elif part_name == "gatling_barrel":
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", WHITE_HOT)
		mat.set_shader_parameter(&"emissive_energy", 0.0)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	if not part_name in INKED_PARTS:
		return mat
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	ink.albedo_color = INK_COLOR
	mat.next_pass = ink
	return mat


func _build_tank_fx() -> void:
	_tank_blast = CPUParticles3D.new()
	_tank_blast.name = "TankBlast"
	_tank_blast.emitting = false
	_tank_blast.one_shot = true
	_tank_blast.amount = 48
	_tank_blast.lifetime = 0.8
	_tank_blast.explosiveness = 1.0
	_tank_blast.direction = Vector3.UP
	_tank_blast.spread = 100.0
	_tank_blast.initial_velocity_min = 4.0
	_tank_blast.initial_velocity_max = 9.0
	_tank_blast.gravity = Vector3(0, -10, 0)
	var blast_mesh := BoxMesh.new()
	blast_mesh.size = Vector3(0.18, 0.18, 0.18)
	var blast_mat := StandardMaterial3D.new()
	blast_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blast_mat.albedo_color = Color("#ffd24a")
	blast_mat.emission_enabled = true
	blast_mat.emission = Color("#ff7b00")
	blast_mat.emission_energy_multiplier = 4.0
	blast_mesh.material = blast_mat
	_tank_blast.mesh = blast_mesh
	_tank_blast.position = _tank_center
	add_child(_tank_blast)


## Stomp ground ring: red-orange (never cyan, never weakpoint amber), flat on the floor.
func _build_stomp_ring() -> void:
	_ring_group = Node3D.new()
	_ring_group.name = "StompRing"
	_ring_group.visible = false
	_ring_group.position = Vector3(0, 0.06, 0)
	add_child(_ring_group)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.albedo_color = Color(STOMP_RING.r, STOMP_RING.g, STOMP_RING.b, 0.3)
	var disk_mesh := CylinderMesh.new()
	disk_mesh.top_radius = 1.0
	disk_mesh.bottom_radius = 1.0
	disk_mesh.height = 0.02
	disk_mesh.radial_segments = 48
	disk_mesh.material = _ring_mat
	_ring_disk = MeshInstance3D.new()
	_ring_disk.name = "Disk"
	_ring_disk.mesh = disk_mesh
	_ring_disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_group.add_child(_ring_disk)
	var edge_mat := StandardMaterial3D.new()
	edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_mat.albedo_color = STOMP_RING
	edge_mat.emission_enabled = true
	edge_mat.emission = STOMP_RING
	edge_mat.emission_energy_multiplier = 2.5
	var edge_mesh := TorusMesh.new()
	edge_mesh.inner_radius = 0.94
	edge_mesh.outer_radius = 1.0
	edge_mesh.rings = 48
	edge_mesh.ring_segments = 6
	edge_mesh.material = edge_mat
	_ring_edge = MeshInstance3D.new()
	_ring_edge.name = "Edge"
	_ring_edge.mesh = edge_mesh
	_ring_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_group.add_child(_ring_edge)
