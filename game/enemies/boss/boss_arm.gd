class_name BossArm
extends Node3D
## One Piston Arm of the D-004 final boss (contract `boss`, #554). A self-contained greybox part the
## BossController drives: `attack(kind)`, `set_active(on)`, `retract()`, signals `attack_started`
## and `destroyed`. The arm points down its local -Z (out of the wall socket) and is ~14 m long.
##
## Attacks, all numbers in `Tune.data.boss_arm_*`:
##  - slam:  rises (tell), a white floor circle shows the landing spot, then punches it. Not parryable.
##  - sweep: wind-up with a low horn, then swings along the floor, `boss_arm_sweep_height_m` high
##           (jump it). Not parryable.
##  - jab:   the knuckle flashes cyan with a chime (`ParryableAttack`). A parry makes the arm recoil
##           and exposes the joint for `boss_arm_expose_s` at x1.5 weakpoint damage.
## The `Joint` is the only amber `#ffb21f` part; its death tears the arm loose (falls, goes still).
##
## Look (#1006): the art lane's `boss_piston_arm_rigged_runtime.glb` (#987) under `Rig/Model`. The arm's
## own timing still decides everything; this script only seeks the glb's clips from it: the tell maps onto
## the clip's wind-up, the strike onto its hit, recoil onto the jab's rebound, a tear onto `die`. The
## `Rig` node still carries the arm to where it must reach (aim, slam travel); the clips pose the
## joints on top. The Joint (hurtbox + health) and the ParryTell ride `BoneAttachment3D`s on the
## `joint` and `fist` bones.

signal attack_started(kind: StringName)
## The attack's tell began; `seconds` is how long until the strike starts.
signal tell_started(kind: StringName, seconds: float)
## The attack's damage moment passed; `hit` says whether it hurt the target.
signal attack_landed(kind: StringName, hit: bool)
## The attack or recoil is over and the arm can be told to attack again.
signal attack_finished(kind: StringName)
signal joint_exposed(on: bool)
signal destroyed()

enum State { RETRACTED, IDLE, TELL, STRIKE, RECOIL, DEAD }

const ARM_LENGTH_M := 14.0
const RIG_HEIGHT_M := 4.0
const HIDDEN_OFFSET_M := 13.0
const KINDS: Array[StringName] = [&"slam", &"sweep", &"jab"]
const GLB_PATH := "res://art/enemies/boss/boss_piston_arm_rigged_runtime.glb"
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const JOINT_MATERIAL_NAME := "piston_knuckle"
const AMBER := Color("#ffb21f")
const INK := Color("#141012")
const OUTLINE_GROW_M := 0.03
const JOINT_GLOW_IDLE := 0.65
const JOINT_GLOW_EXPOSED := 3.0
## Where each attack's wind-up ends and its strike ends, in seconds of the glb's clip of that name
## (authored from the design's tell times: slam 1.2 s, sweep 1.0 s, jab 0.6 s).
const CLIP_TELL_END := {&"slam": 1.2, &"sweep": 1.0, &"jab": 0.6}
const CLIP_STRIKE_END := {&"slam": 1.3333, &"sweep": 1.4667, &"jab": 0.7}
## The jab clip's rebound and hold, played over the parry recoil.
const CLIP_RECOIL_END := 1.1
## Bone-space offsets of the glb's weakpoint drum and the knuckle tip from their bones.
const JOINT_OFFSET_M := Vector3(0.0, 0.0, -0.2)
const KNUCKLE_OFFSET_M := Vector3(0.0, 0.0, -3.4)
const RETRACT_S := 2.2

@onready var rig: Node3D = $Rig
@onready var joint_damageable: BossArmJoint = $Rig/Joint/JointDamageable
@onready var joint_hurtbox: Hurtbox = $Rig/Joint/JointHurtbox
@onready var parry_tell: ParryTell = $Rig/Fist/ParryTell
@onready var jab_attack: ParryableAttack = $JabAttack
@onready var circle: MeshInstance3D = $SlamCircle
@onready var audio: AudioStreamPlayer3D = $Audio

## The part id the controller reports in events, e.g. `&"arm_2"`.
@export var part_id: StringName = &"arm_0"

var target: Node3D
var state: State = State.RETRACTED
var current_kind: StringName = &""
var active: bool = false

var _t: float = 0.0
var _tell_s: float = 0.0
var _strike_s: float = 0.0
var _resolved: bool = false
var _driven: bool = false
var _expose_left: float = 0.0
var _slam_point := Vector3.ZERO
var _sweep_dir := Vector3.FORWARD
var _sweep_prev_deg: float = 0.0
var _hit_this_attack: bool = false
var _tear_t: float = 0.0
var _weakpoint_enabled: bool = true
var _joint_layer: int = 0
var _joint_mat: ShaderMaterial
var _idle_clock: float = 0.0
var _retract_t: float = RETRACT_S
var _retract_from_pos := Vector3.ZERO
var _retract_from_rot := Vector3.ZERO

## The glb's meshes: the arm (the parry tell's rim goes on it) and the amber weakpoint drum.
var joint_mesh: MeshInstance3D
var fist_mesh: MeshInstance3D
var skeleton: Skeleton3D
var _anim: AnimationPlayer


func _ready() -> void:
	_joint_layer = joint_hurtbox.collision_layer
	joint_damageable.max_health = Tune.data.boss_joint_hp
	joint_damageable.died.connect(_on_joint_died)
	jab_attack.damage = Tune.data.boss_arm_jab_damage
	jab_attack.attacker = self
	jab_attack.parried.connect(_on_jab_parried)
	jab_attack.landed.connect(func(_who: Node) -> void: _hit_this_attack = true)
	_build_model()
	circle.top_level = true
	circle.visible = false
	_pose_retracted()


func set_target(node: Node3D) -> void:
	target = node


## Arm may attack. `false` pulls it back into the wall and cancels any attack.
func set_active(on: bool) -> void:
	if state == State.DEAD:
		return
	active = on
	if on:
		if state == State.RETRACTED:
			state = State.IDLE
	else:
		var was_out: bool = state != State.RETRACTED
		_cancel_attack()
		state = State.RETRACTED
		if was_out:
			_retract_t = 0.0
			_retract_from_pos = rig.position
			_retract_from_rot = rig.rotation


## Pulls the arm back into the wall now (cancels any attack).
func retract() -> void:
	set_active(false)


## Controller API (the #553 stub's names), thin wrappers over this arm's own methods.
func is_attacking() -> bool:
	return is_busy()


## The controller steps the arm with this; once it does, the arm stops stepping itself in
## `_physics_process` so time is never counted twice.
func advance(delta: float) -> void:
	_driven = true
	_step(delta)


## Shows or hides the joint's hit area (the controller opens it only while it wants it shootable).
func set_weakpoint_enabled(on: bool) -> void:
	if state == State.DEAD:
		return
	_weakpoint_enabled = on
	joint_hurtbox.collision_layer = _joint_layer if on else 0


## Marks the arm gone without events (debug start at a later phase).
func retire() -> void:
	if state == State.DEAD:
		return
	retract()
	state = State.DEAD
	_tear_t = Tune.data.boss_arm_tear_fall_s
	_tick_tear(0.0)
	joint_hurtbox.set_deferred(&"collision_layer", 0)


## Test helper: a lethal hit on the joint through the damage contract.
func kill_weakpoint() -> void:
	if state != State.DEAD:
		joint_damageable.apply_damage(1.0e6, null, true)


func is_busy() -> bool:
	return state == State.TELL or state == State.STRIKE or state == State.RECOIL


func is_destroyed() -> bool:
	return state == State.DEAD


func is_joint_exposed() -> bool:
	return _expose_left > 0.0


func is_parryable(kind: StringName) -> bool:
	return kind == &"jab"


func tell_seconds(kind: StringName) -> float:
	match kind:
		&"slam": return Tune.data.boss_slam_tell_s
		&"sweep": return Tune.data.boss_sweep_tell_s
		&"jab": return Tune.data.boss_jab_tell_s
	return 0.0


## Starts an attack (`&"slam"`, `&"sweep"` or `&"jab"`). False if the arm is inactive, busy or dead.
func attack(kind: StringName) -> bool:
	if not active or state != State.IDLE or not kind in KINDS:
		return false
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group(&"player") as Node3D
	current_kind = kind
	state = State.TELL
	_t = 0.0
	_tell_s = tell_seconds(kind)
	_hit_this_attack = false
	_resolved = false
	var aim: Vector3 = _target_pos()
	match kind:
		&"slam":
			_strike_s = Tune.data.boss_arm_slam_strike_s
			_slam_point = Vector3(aim.x, global_position.y, aim.z)
			circle.global_position = _slam_point + Vector3(0.0, 0.05, 0.0)
			var r: float = Tune.data.boss_arm_slam_radius_m
			circle.scale = Vector3(r, 1.0, r)
			circle.visible = true
			_play_tone(220.0, 0.5, 0.25)
		&"sweep":
			_strike_s = Tune.data.boss_arm_sweep_swing_s
			var flat: Vector3 = aim - global_position
			flat.y = 0.0
			_sweep_dir = flat.normalized() if flat.length() > 0.01 else -global_basis.z
			_sweep_prev_deg = -Tune.data.boss_arm_sweep_arc_deg * 0.5
			_play_tone(70.0, _tell_s, 0.5) # low horn
		&"jab":
			_strike_s = Tune.data.boss_arm_jab_strike_s
			jab_attack.arm()
			parry_tell.start_tell(_tell_s)
			_play_tone(1320.0, 0.35, 0.3) # chime
	attack_started.emit(kind)
	tell_started.emit(kind, _tell_s)
	return true


func _physics_process(delta: float) -> void:
	if not _driven:
		_step(delta)


func _step(delta: float) -> void:
	_tick_exposure(delta)
	match state:
		State.TELL:
			_t += delta
			_pose_tell()
			if _t >= _tell_s:
				state = State.STRIKE
				_t = 0.0
		State.STRIKE:
			_t += delta
			_pose_strike()
			_update_strike()
			if _t >= _strike_s and state == State.STRIKE:
				_finish_attack()
		State.RECOIL:
			_t += delta
			_pose_recoil()
			if _t >= Tune.data.boss_arm_recoil_s:
				_end_attack()
		State.DEAD:
			_tick_tear(delta)
		State.RETRACTED:
			_pose_retracted(delta)
		State.IDLE:
			_pose_idle(delta)


# --- attack resolution -------------------------------------------------------------------------

func _update_strike() -> void:
	match current_kind:
		&"slam":
			if not _resolved and _t >= _strike_s * 0.5:
				_resolved = true
				var hit: bool = _target_in_circle() and _hurt_target(Tune.data.boss_arm_slam_damage)
				attack_landed.emit(&"slam", hit)
		&"sweep":
			_update_sweep()
		&"jab":
			if not _resolved and _t >= _strike_s * 0.5:
				_resolved = true
				if _target_within_reach():
					jab_attack.strike(target)
				else:
					jab_attack.disarm()
				# a parry moves the arm to RECOIL inside strike(); the signal still reports no hit
				attack_landed.emit(&"jab", _hit_this_attack)


func _update_sweep() -> void:
	var half: float = Tune.data.boss_arm_sweep_arc_deg * 0.5
	var deg: float = lerpf(-half, half, clampf(_t / _strike_s, 0.0, 1.0))
	if not _hit_this_attack and is_instance_valid(target):
		var rel: Vector3 = target.global_position - global_position
		var flat := Vector3(rel.x, 0.0, rel.z)
		var dist: float = flat.length()
		if dist >= Tune.data.boss_arm_sweep_reach_min_m and dist <= Tune.data.boss_arm_sweep_reach_max_m \
				and rel.y < Tune.data.boss_arm_sweep_height_m:
			var ang: float = rad_to_deg(_sweep_dir.signed_angle_to(flat.normalized(), Vector3.UP))
			# `deg` is the swing's bearing from the direction the target was in when the tell began
			if ang >= minf(_sweep_prev_deg, deg) - 6.0 and ang <= maxf(_sweep_prev_deg, deg) + 6.0:
				_hit_this_attack = _hurt_target(Tune.data.boss_arm_sweep_damage)
	_sweep_prev_deg = deg


func _finish_attack() -> void:
	if current_kind == &"sweep":
		attack_landed.emit(&"sweep", _hit_this_attack)
	circle.visible = false
	jab_attack.disarm()
	_end_attack()


func _end_attack() -> void:
	var kind: StringName = current_kind
	current_kind = &""
	state = State.IDLE if active else State.RETRACTED
	attack_finished.emit(kind)


func _cancel_attack() -> void:
	circle.visible = false
	jab_attack.disarm()
	parry_tell.stop_tell()
	current_kind = &""


func _on_jab_parried(_by: Node) -> void:
	if state == State.DEAD:
		return
	parry_tell.stop_tell()
	_hit_this_attack = false
	state = State.RECOIL
	_t = 0.0
	_expose_left = Tune.data.boss_arm_expose_s
	_set_exposed(true)


func _tick_exposure(delta: float) -> void:
	if _expose_left <= 0.0:
		return
	_expose_left -= delta
	if _expose_left <= 0.0:
		_expose_left = 0.0
		_set_exposed(false)


func _set_exposed(on: bool) -> void:
	joint_damageable.exposed = on
	_set_joint_glow(JOINT_GLOW_EXPOSED if on else JOINT_GLOW_IDLE)
	joint_exposed.emit(on)


func _hurt_target(amount: float) -> bool:
	if is_instance_valid(target) and target.has_method(&"apply_damage"):
		target.call(&"apply_damage", amount, self)
		return true
	return false


func _target_pos() -> Vector3:
	if is_instance_valid(target):
		return target.global_position
	return global_position + global_basis * Vector3(0.0, 0.0, -ARM_LENGTH_M)


func _target_in_circle() -> bool:
	if not is_instance_valid(target):
		return false
	var d: Vector3 = target.global_position - _slam_point
	return Vector2(d.x, d.z).length() <= Tune.data.boss_arm_slam_radius_m and d.y < 3.0


## The jab is flat like the slam: a target 3 m or more above the arm (the catwalk) is out of reach,
## so the outer 2 m of the catwalk stays the refuge (#1255).
func _target_within_reach() -> bool:
	if not is_instance_valid(target):
		return false
	var rel: Vector3 = target.global_position - global_position
	return rel.y < 3.0 and rel.length() <= ARM_LENGTH_M + Tune.data.boss_arm_jab_hit_radius_m


# --- death -----------------------------------------------------------------------------------

func _on_joint_died(_source: Node, _by_weakpoint: bool) -> void:
	if state == State.DEAD:
		return
	_cancel_attack()
	_expose_left = 0.0
	state = State.DEAD
	active = false
	_tear_t = 0.0
	joint_hurtbox.set_deferred(&"collision_layer", 0)
	_play_tone(55.0, 1.0, 0.6)
	destroyed.emit()


func _tick_tear(delta: float) -> void:
	_tear_t = minf(_tear_t + delta, Tune.data.boss_arm_tear_fall_s)
	var k: float = _tear_t / Tune.data.boss_arm_tear_fall_s
	var fall: float = k * k # accelerating fall, then still
	rig.position = Vector3(0.0, lerpf(RIG_HEIGHT_M, 1.0, fall), lerpf(0.0, 3.0, fall))
	rig.rotation = Vector3(deg_to_rad(lerpf(0.0, -20.0, fall)), 0.0, deg_to_rad(lerpf(0.0, 12.0, fall)))
	_set_joint_glow(lerpf(JOINT_GLOW_IDLE, 0.0, k))
	_play_clip(&"die", k * _clip_length(&"die"))


# --- greybox poses (rig is the arm's pivot at the wall socket) ----------------------------------

## Pulled back into the wall: the `retract` clip plays while the rig slides to its hidden spot.
func _pose_retracted(delta: float = 0.0) -> void:
	if rig == null or state == State.DEAD:
		return
	var hidden_pos := Vector3(0.0, RIG_HEIGHT_M, HIDDEN_OFFSET_M)
	if _retract_t < RETRACT_S:
		_retract_t = minf(_retract_t + delta, RETRACT_S)
		var k: float = _retract_t / RETRACT_S
		rig.position = _retract_from_pos.lerp(hidden_pos, k * k)
		rig.rotation = _retract_from_rot.lerp(Vector3.ZERO, k)
	else:
		rig.position = hidden_pos
		rig.rotation = Vector3.ZERO
	_play_clip(&"retract", _retract_t / RETRACT_S * _clip_length(&"retract"))


func _pose_idle(delta: float = 0.0) -> void:
	rig.position = Vector3(0.0, RIG_HEIGHT_M, 2.0)
	rig.rotation = Vector3(deg_to_rad(8.0), 0.0, 0.0)
	_idle_clock += delta
	_play_clip(&"idle", fposmod(_idle_clock, maxf(_clip_length(&"idle"), 0.01)))


func _yaw_toward(dir: Vector3) -> float:
	var local: Vector3 = global_basis.inverse() * dir
	return atan2(-local.x, -local.z)


func _pose_tell() -> void:
	var k: float = clampf(_t / maxf(_tell_s, 0.01), 0.0, 1.0)
	_play_clip(current_kind, k * float(CLIP_TELL_END.get(current_kind, 0.0)))
	match current_kind:
		&"slam":
			var yaw: float = _yaw_toward(_slam_point - global_position)
			rig.position = Vector3(0.0, lerpf(RIG_HEIGHT_M, RIG_HEIGHT_M + 5.0, k), 0.0)
			rig.rotation = Vector3(deg_to_rad(lerpf(8.0, 55.0, k)), yaw, 0.0)
		&"sweep":
			var half: float = deg_to_rad(Tune.data.boss_arm_sweep_arc_deg * 0.5)
			rig.position = Vector3(0.0, lerpf(RIG_HEIGHT_M, 1.0, k), 0.0)
			rig.rotation = Vector3(0.0, _yaw_toward(_sweep_dir) - half * k, 0.0)
		&"jab":
			var yaw: float = _yaw_toward(_target_pos() - global_position)
			rig.position = Vector3(0.0, RIG_HEIGHT_M, lerpf(2.0, 5.0, k)) # cocks back
			rig.rotation = Vector3(deg_to_rad(8.0), yaw, 0.0)


func _pose_strike() -> void:
	var k: float = clampf(_t / maxf(_strike_s, 0.01), 0.0, 1.0)
	_play_clip(current_kind, lerpf(float(CLIP_TELL_END.get(current_kind, 0.0)), float(CLIP_STRIKE_END.get(current_kind, 0.0)), k))
	match current_kind:
		&"slam":
			var yaw: float = _yaw_toward(_slam_point - global_position)
			var reach: float = Vector2(_slam_point.x - global_position.x, _slam_point.z - global_position.z).length()
			var pitch: float = -asin(clampf((RIG_HEIGHT_M - 1.0) / ARM_LENGTH_M, 0.0, 0.9))
			var fwd: float = maxf(reach - ARM_LENGTH_M * cos(pitch), -HIDDEN_OFFSET_M)
			var from_pos := Vector3(0.0, RIG_HEIGHT_M + 5.0, 0.0)
			var to_pos := Vector3(0.0, 1.0, 0.0) + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -fwd)
			rig.position = from_pos.lerp(to_pos, k)
			rig.rotation = Vector3(lerpf(deg_to_rad(55.0), pitch, k), yaw, 0.0)
		&"sweep":
			var half: float = Tune.data.boss_arm_sweep_arc_deg * 0.5
			rig.position = Vector3(0.0, 1.0, 0.0)
			rig.rotation = Vector3(0.0, _yaw_toward(_sweep_dir) + deg_to_rad(lerpf(-half, half, k)), 0.0)
		&"jab":
			var yaw: float = _yaw_toward(_target_pos() - global_position)
			rig.position = Vector3(0.0, RIG_HEIGHT_M, lerpf(5.0, -3.0, k))
			rig.rotation = Vector3(deg_to_rad(8.0), yaw, 0.0)


func _pose_recoil() -> void:
	var k: float = clampf(_t / maxf(Tune.data.boss_arm_recoil_s, 0.01), 0.0, 1.0)
	rig.position = Vector3(0.0, RIG_HEIGHT_M, lerpf(7.0, 2.0, k * k))
	rig.rotation.x = deg_to_rad(lerpf(20.0, 8.0, k))
	_play_clip(&"jab", lerpf(float(CLIP_STRIKE_END[&"jab"]), CLIP_RECOIL_END, k))


# --- the glb ---------------------------------------------------------------------------------

func _build_model() -> void:
	var model: Node = rig.get_node_or_null(^"Model")
	if model == null:
		return
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	fist_mesh = model.find_child("boss_piston_arm", true, false) as MeshInstance3D
	joint_mesh = model.find_child("boss_piston_arm_joint", true, false) as MeshInstance3D
	if skeleton == null or fist_mesh == null or joint_mesh == null:
		push_error("BossArm: %s is missing its skeleton or meshes" % GLB_PATH)
		return
	if _anim != null:
		_anim.speed_scale = 0.0 # never advances by itself: `_play_clip` seeks it from the arm's own clock
	_apply_comic_materials()
	_attach_to_bone($Rig/Joint, &"joint", JOINT_OFFSET_M)
	_attach_to_bone($Rig/Fist, &"fist", KNUCKLE_OFFSET_M)
	parry_tell.target_meshes = [fist_mesh]


## Moves `node` under a `BoneAttachment3D` on `bone`, `offset` away along the bone's own axes.
func _attach_to_bone(node: Node3D, bone: StringName, offset: Vector3) -> void:
	var idx: int = skeleton.find_bone(bone)
	if idx < 0:
		push_error("BossArm: no bone %s in %s" % [bone, GLB_PATH])
		return
	var attach := BoneAttachment3D.new()
	attach.name = "Bone_%s" % bone
	skeleton.add_child(attach)
	attach.bone_name = bone
	node.reparent(attach, false)
	node.transform = Transform3D(Basis.IDENTITY, skeleton.get_bone_global_rest(idx).basis.inverse() * offset)


## The glb's painted materials under the shared comic shader (by name), each with an ink hull. The
## `piston_knuckle` drum is the weakpoint: the only amber.
func _apply_comic_materials() -> void:
	var made: Dictionary = {} # source material -> ShaderMaterial
	for mesh_node: MeshInstance3D in [fist_mesh, joint_mesh]:
		for i: int in mesh_node.mesh.get_surface_count():
			var source := mesh_node.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			if not made.has(source):
				made[source] = _make_comic_mat(source)
			mesh_node.set_surface_override_material(i, made[source])


func _make_comic_mat(source: BaseMaterial3D) -> ShaderMaterial:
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
	if source.resource_name == JOINT_MATERIAL_NAME:
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", JOINT_GLOW_IDLE)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
		_joint_mat = mat
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	ink.albedo_color = INK
	mat.next_pass = ink
	return mat


func _set_joint_glow(energy: float) -> void:
	if _joint_mat != null:
		_joint_mat.set_shader_parameter(&"emissive_energy", energy)


func _clip_length(clip: StringName) -> float:
	return _anim.get_animation(clip).length if _anim != null and _anim.has_animation(clip) else 0.0


## Poses the glb at `seconds` into `clip`. The game's clock decides `seconds`, never the player.
func _play_clip(clip: StringName, seconds: float) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if _anim.assigned_animation != clip:
		_anim.play(clip)
	_anim.seek(clampf(seconds, 0.0, _anim.get_animation(clip).length), true)


# --- audio -----------------------------------------------------------------------------------

func _play_tone(freq: float, seconds: float, volume: float) -> void:
	if audio == null:
		return
	var rate := 22050
	var count: int = int(rate * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var env: float = minf(1.0, float(count - i) / float(rate) * 6.0) * minf(1.0, float(i) / 200.0)
		data.encode_s16(i * 2, int(sin(TAU * freq * float(i) / float(rate)) * env * volume * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	audio.stream = wav
	audio.play()
