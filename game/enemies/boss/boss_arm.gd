class_name BossArm
extends Node3D
## One Piston Arm of the D-004 final boss (contract `boss`, #554). A self-contained greybox part the
## BossController drives: `attack(kind)`, `set_active(on)`, `retract()`, signals `attack_started`
## and `destroyed`. The arm points down its local -Z (out of the wall socket) and is ~14 m long.
##
## Attacks, all numbers in `Tune.data.boss_arm_*`:
##  - slam:  rises (tell), a white floor circle shows the landing spot, then punches it. Not parryable.
##  - sweep: wind-up with a low horn, then swings along the floor, `boss_arm_sweep_height_m` high
##           above the floor under the player, not above the arm's mount (jump it). Not parryable.
##  - jab:   the knuckle flashes cyan with a chime (`ParryableAttack`). A parry makes the arm recoil
##           and exposes the joint for `boss_arm_expose_s` at x1.5 weakpoint damage.
## The `Joint` is the only amber `#ffb21f` part; its death tears the arm loose (falls, goes still).
## The torn arm comes to rest under a slag heap (`BossSlagRamp`, #1547) that runs up to the catwalk.
##
## Motion (#1006): the attacks play the glb's own clips. The arm's clock (tell, strike, recoil) seeks
## them: the tell plays a clip's wind-up, the strike its blow, and the pull-back after an attack its
## recovery. The `Rig` node only carries the clip to where the blow must land, so the fist ends on the
## slam circle, on the jab's target and along the sweep's arc. `Joint` (the weakpoint) and `Fist`
## (the parry tell) ride the knuckle bone. Damage, timings and hit shapes are the attack code's own.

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
## How far below the target the slam and sweep look for the floor, and the layer they look on.
const FLOOR_PROBE_M := 40.0
const FLOOR_MASK := 1
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const AMBER := Color("#ffb21f")
const DIE_ANIM_S := 3.75
const GLOW_IDLE := 0.65
const GLOW_EXPOSED := 3.0
const JOINT_TINT := Color(0.78, 0.74, 0.7)
const KINDS: Array[StringName] = [&"slam", &"sweep", &"jab"]
## The arm's wall socket is this far above the floor ring; the catwalk is this high (the boss hall).
const SOCKET_HEIGHT_M := 2.2
const CATWALK_HEIGHT_M := 6.5
## How far under the ramp's surface the fallen arm's axis lies.
const REST_DEPTH_M := 2.8
## Marks in `piston_arm.glb`'s clips, in seconds, read off its knuckle bone (#1006): where each
## attack's wind-up peaks (the tell ends there) and where the blow lands (the strike's damage moment;
## for the sweep, the end of the swing). `test_boss_arm_rig.gd` measures them again from the glb.
const CLIP_TELL_END := {&"slam": 1.12, &"sweep": 0.59, &"jab": 0.68}
const CLIP_HIT := {&"slam": 1.44, &"sweep": 1.77, &"jab": 0.93}
## How high the fist stops above the slam circle's floor (the fist is about 1.5 m thick).
const SLAM_FIST_ABOVE_FLOOR_M := 0.8
## The jab aims this far above the target's feet, and never higher than this above the arm's mount.
const JAB_AIM_UP_M := 1.0
const JAB_AIM_MAX_M := 3.0
## How far a parried jab is knocked back before it eases home.
const RECOIL_KNOCK_M := 3.0
const IDLE_PITCH_DEG := 8.0

@onready var rig: Node3D = $Rig
@onready var joint_damageable: BossArmJoint = $Rig/Joint/JointDamageable
@onready var joint_hurtbox: Hurtbox = $Rig/Joint/JointHurtbox
@onready var model: Node3D = $Rig/Model
@onready var parry_tell: ParryTell = $Rig/Fist/ParryTell
@onready var joint_node: Node3D = $Rig/Joint
@onready var fist_node: Node3D = $Rig/Fist
@onready var jab_attack: ParryableAttack = $JabAttack
@onready var circle: MeshInstance3D = $SlamCircle
@onready var audio: AudioStreamPlayer3D = $Audio

## The part id the controller reports in events, e.g. `&"arm_2"`.
@export var part_id: StringName = &"arm_0"

var target: Node3D
## The walkable slag left by a torn arm, `null` until it has fallen and nobody is in the way.
var slag_ramp: BossSlagRamp
var _ramp_due: bool = false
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
## Height of the floor the sweep swings along, found under the target when the tell begins.
var _sweep_floor_y: float = 0.0
var _sweep_dir := Vector3.FORWARD
var _sweep_prev_deg: float = 0.0
var _hit_this_attack: bool = false
var _tear_t: float = 0.0
var _weakpoint_enabled: bool = true
var _joint_layer: int = 0
var _joint_mat: ShaderMaterial
## The model's parts (`piston_arm.glb`, #851). The meshes themselves are shared by all four arms.
var joint_mesh: MeshInstance3D
var fist_mesh: MeshInstance3D
var torn_mesh: MeshInstance3D
## Where `torn_mesh` goes back when the arm tears: it stays out of the tree until then, so an intact arm
## doesn't carry the torn cables' triangles (`test_perf_budget` counts every mesh, drawn or not).
var _torn_parent: Node
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _knuckle_bone: int = -1
## The skeleton's transform in `Rig` space, and `Joint` / `Fist` in the knuckle bone's space.
var _skel_in_rig := Transform3D()
var _joint_on_bone := Transform3D()
var _fist_on_bone := Transform3D()
## The rig's pose when the tell began, so the arm moves from wherever it was.
var _from := Transform3D()
## The pull-back after an attack: the clip it plays the rest of, the time into it, and the rig's start.
var _recover_kind: StringName = &""
var _recover_t: float = 0.0
var _recover_from := Transform3D()
## Sliding into or out of the wall: the `retract` clip folds the arm on the way in, unfolds it on the way out.
var _slide_t: float = 0.0
var _slide_s: float = 0.0
var _slide_from := Transform3D()
var _slide_to := Transform3D()
var _fold_from: float = 0.0
var _fold_to: float = 0.0
var _idle_t: float = 0.0
static var _body_mat: ShaderMaterial
## The fist's place in `Rig` space at each clip's `CLIP_HIT`, the same for every arm (one glb).
static var _hit_fist: Dictionary = {}


func _ready() -> void:
	# On the effects bus, so the SOUND EFFECTS slider turns the arms down (#1626).
	audio.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_joint_layer = joint_hurtbox.collision_layer
	joint_damageable.max_health = Tune.data.boss_joint_hp
	joint_damageable.died.connect(_on_joint_died)
	jab_attack.damage = Tune.data.boss_arm_jab_damage
	jab_attack.attacker = self
	jab_attack.parried.connect(_on_jab_parried)
	jab_attack.landed.connect(func(_who: Node) -> void: _hit_this_attack = true)
	_setup_model()
	parry_tell.target_meshes = [fist_mesh]
	BossTellLight.attach(parry_tell)
	circle.top_level = true
	circle.visible = false
	rig.transform = _hidden_xf()
	_follow_bone()
	Events.player_respawned.connect(_on_player_respawned)


## Finds the glb's parts and gives them the comic look. The body material is one resource for all
## arms; only the knuckle gets its own (its glow changes per arm).
func _setup_model() -> void:
	joint_mesh = model.find_child("knuckle_joint", true, false) as MeshInstance3D
	fist_mesh = model.find_child("fist", true, false) as MeshInstance3D
	torn_mesh = model.find_child("torn_cables", true, false) as MeshInstance3D
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	if _body_mat == null:
		_body_mat = _comic_material(joint_mesh.mesh.surface_get_material(0) as BaseMaterial3D, false)
	_joint_mat = _comic_material(joint_mesh.mesh.surface_get_material(0) as BaseMaterial3D, true)
	for mi: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.set_surface_override_material(0, _body_mat)
	joint_mesh.set_surface_override_material(0, _joint_mat)
	torn_mesh.visible = false
	_torn_parent = torn_mesh.get_parent()
	_torn_parent.remove_child(torn_mesh)
	_setup_bones()


## The clips never play by themselves: the arm seeks them from its own clock (`_clip`). `Joint` and
## `Fist` keep their place on the knuckle bone from the scene's rest pose.
func _setup_bones() -> void:
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_skel = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_knuckle_bone = _skel.find_bone("knuckle")
	var n: Node = _skel
	while n != rig and n != null:
		_skel_in_rig = (n as Node3D).transform * _skel_in_rig
		n = n.get_parent()
	var bone_rest: Transform3D = _skel_in_rig * _skel.get_bone_global_rest(_knuckle_bone)
	_joint_on_bone = bone_rest.affine_inverse() * joint_node.transform
	_fist_on_bone = bone_rest.affine_inverse() * fist_node.transform
	if _hit_fist.is_empty():
		for kind: StringName in [&"slam", &"jab"]:
			_clip(kind, CLIP_HIT[kind])
			_hit_fist[kind] = fist_point()
	_clip(&"idle", 0.0)


## Poses the arm at `seconds` into `clip` now.
func _clip(clip: StringName, seconds: float) -> void:
	if _anim.assigned_animation != String(clip):
		_anim.play(clip)
	_anim.seek(clampf(seconds, 0.0, _clip_length(clip)), true)


func _clip_length(clip: StringName) -> float:
	return _anim.get_animation(clip).length


func _knuckle_in_rig() -> Transform3D:
	return _skel_in_rig * _skel.get_bone_global_pose(_knuckle_bone)


## Where the fist is in `Rig` space in the clip's current pose.
func fist_point() -> Vector3:
	return (_knuckle_in_rig() * _fist_on_bone).origin


## Moves the weakpoint and the parry tell with the knuckle bone.
func _follow_bone() -> void:
	var knuckle: Transform3D = _knuckle_in_rig()
	joint_node.transform = knuckle * _joint_on_bone
	fist_node.transform = knuckle * _fist_on_bone


func _comic_material(source: BaseMaterial3D, glow: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", Color.WHITE)
	mat.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	mat.set_shader_parameter(&"band_mid_brightness", 0.70)
	mat.set_shader_parameter(&"band_shadow_brightness", 0.48)
	mat.set_shader_parameter(&"shadow_tint_strength", 0.30)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	mat.set_shader_parameter(&"specular_exponent", 18.0)
	if glow:
		mat.set_shader_parameter(&"albedo_color", JOINT_TINT)
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", GLOW_IDLE)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	return mat


func _set_glow(energy: float) -> void:
	if _joint_mat != null:
		_joint_mat.set_shader_parameter(&"emissive_energy", energy)


## The torn-out look: intact fist hidden, torn cables shown, knuckle dark, `die` pose.
func _show_torn(k: float) -> void:
	if fist_mesh.visible:
		fist_mesh.visible = false
		if torn_mesh.get_parent() == null:
			_torn_parent.add_child(torn_mesh)
		torn_mesh.visible = true
		_joint_mat.set_shader_parameter(&"emissive_enabled", false)
		_joint_mat.set_shader_parameter(&"albedo_color", Color(0.25, 0.2, 0.2))
	_clip(&"die", DIE_ANIM_S * k)


## Undoes `_show_torn`: fist back, torn cables out of the tree again, knuckle lit, `idle` pose.
func _show_intact() -> void:
	if not fist_mesh.visible:
		fist_mesh.visible = true
		torn_mesh.visible = false
		if torn_mesh.get_parent() != null:
			_torn_parent.remove_child(torn_mesh)
		_joint_mat.set_shader_parameter(&"emissive_enabled", true)
		_joint_mat.set_shader_parameter(&"albedo_color", JOINT_TINT)
	_clip(&"idle", 0.0)


func _notification(what: int) -> void:
	# the torn cables are out of the tree until the arm tears, so free them with the arm
	if what == NOTIFICATION_PREDELETE and torn_mesh != null and torn_mesh.get_parent() == null:
		torn_mesh.free()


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
			_recover_kind = &""
			_start_slide(_idle_xf(), _fold_to, 0.0)
	else:
		if state != State.RETRACTED:
			_cancel_attack()
			_recover_kind = &""
			state = State.RETRACTED
			_start_slide(_hidden_xf(), 0.0, _clip_length(&"retract"))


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
	_ramp_due = true
	joint_hurtbox.set_deferred(&"collision_layer", 0)


## Brings the arm back whole after a Phase 1 restart, destroyed or not: joint at full health and
## hittable again, fist on, idle and inactive until `set_active(true)`.
func revive() -> void:
	_cancel_attack()
	_expose_left = 0.0
	_set_exposed(false)
	_t = 0.0
	_tear_t = 0.0
	active = false
	state = State.IDLE
	joint_damageable.max_health = Tune.data.boss_joint_hp # the setter refills and clears "dead"
	_weakpoint_enabled = true
	# deferred like the zeroing on death, so a death in this same frame can't land after it
	joint_hurtbox.set_deferred(&"collision_layer", _joint_layer)
	_show_intact()
	_recover_kind = &""
	_slide_t = _slide_s
	rig.transform = _idle_xf()
	_follow_bone()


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
	_from = rig.transform
	_recover_kind = &""
	_slide_t = _slide_s
	_tell_s = tell_seconds(kind)
	_hit_this_attack = false
	_resolved = false
	var aim: Vector3 = _target_pos()
	match kind:
		&"slam":
			_strike_s = Tune.data.boss_arm_slam_strike_s
			_slam_point = Vector3(aim.x, _floor_y_below(aim), aim.z)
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
			_sweep_floor_y = _floor_y_below(aim)
			_sweep_prev_deg = _sweep_deg(0.0)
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
	_sync_ramp() # also for a driven arm: the controller stops stepping it once the fight ends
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
			_follow_bone() # before the hit is judged, so the fist is where the blow lands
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
			_tick_slide(delta)
		State.IDLE:
			_pose_idle(delta)
	if state != State.DEAD:
		_follow_bone()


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


## The sweep's bearing from `_sweep_dir` at `k` of the swing. It runs the way the glb's `sweep` clip
## swings (from the arm's left, local -X, to its right), so the fist leads the hit.
func _sweep_deg(k: float) -> float:
	var half: float = Tune.data.boss_arm_sweep_arc_deg * 0.5
	return lerpf(half, -half, clampf(k, 0.0, 1.0))


func _update_sweep() -> void:
	var deg: float = _sweep_deg(_t / _strike_s)
	if not _hit_this_attack and is_instance_valid(target):
		var rel: Vector3 = target.global_position - global_position
		var flat := Vector3(rel.x, 0.0, rel.z)
		var dist: float = flat.length()
		if dist >= Tune.data.boss_arm_sweep_reach_min_m and dist <= Tune.data.boss_arm_sweep_reach_max_m \
				and target.global_position.y - _sweep_floor_y < Tune.data.boss_arm_sweep_height_m:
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
	_recover_kind = current_kind
	_recover_t = 0.0
	_recover_from = rig.transform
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
	_recover_from = rig.transform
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
	_set_glow(GLOW_EXPOSED if on else GLOW_IDLE)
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


## The floor under `pos`: the first level surface (layer 1 static geometry, not the boss itself) below
## it. The arms are mounted metres above the hall floor, so the slam circle and the sweep's height
## are measured from here, not from the arm. With nothing below (a bare test), the arm's own height.
func _floor_y_below(pos: Vector3) -> float:
	if not is_inside_tree():
		return global_position.y
	var space := get_world_3d().direct_space_state
	# Never from above the arm's own mount: the outer catwalk up there stays out of reach (test_boss_fairness.gd).
	var from := Vector3(pos.x, minf(pos.y, global_position.y) + 0.5, pos.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * FLOOR_PROBE_M, FLOOR_MASK)
	var exclude: Array[RID] = []
	if target is CollisionObject3D:
		exclude.append((target as CollisionObject3D).get_rid())
	var boss: Node = get_parent()
	for _i: int in 8:
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			break
		var collider: Object = hit.get("collider")
		var is_boss: bool = collider is Node and boss != null and boss.is_ancestor_of(collider as Node)
		if not is_boss and (collider is StaticBody3D or collider is CSGShape3D or collider is GridMap):
			return (hit.position as Vector3).y
		exclude.append(hit.rid)
	return global_position.y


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
	_ramp_due = true
	joint_hurtbox.set_deferred(&"collision_layer", 0)
	_play_tone(55.0, 1.0, 0.6)
	destroyed.emit()


func _tick_tear(delta: float) -> void:
	_tear_t = minf(_tear_t + delta, Tune.data.boss_arm_tear_fall_s)
	var k: float = _tear_t / Tune.data.boss_arm_tear_fall_s
	var fall: float = k * k # accelerating fall, then still
	# comes to rest from the socket down along the ramp's slope, just under its surface
	var rise: float = CATWALK_HEIGHT_M / BossSlagRamp.RUN_M
	var rest_y: float = _floor_local_y() + CATWALK_HEIGHT_M - REST_DEPTH_M
	rig.position = Vector3(0.0, lerpf(RIG_HEIGHT_M, rest_y, fall), 0.0)
	rig.rotation = Vector3(-atan(rise) * fall, 0.0, deg_to_rad(12.0 * fall))
	_show_torn(k)


# --- the slag ramp (#1547) -------------------------------------------------------------------

## The floor ring's height in the arm's space: the boss stage's, or the socket height below the arm.
func _floor_local_y() -> float:
	var stage := get_tree().get_first_node_in_group(&"boss_stage") as Node3D if is_inside_tree() else null
	if stage == null:
		return -SOCKET_HEIGHT_M
	return stage.global_position.y - global_position.y


## Puts the ramp out once the arm has landed and no player or enemy stands where it goes, and takes
## it away if the arm is whole again.
func _sync_ramp() -> void:
	if state != State.DEAD:
		_remove_ramp()
		return
	if not _ramp_due or _tear_t < Tune.data.boss_arm_tear_fall_s:
		return
	var ramp := BossSlagRamp.new()
	var floor_y: float = _floor_local_y()
	ramp.setup(floor_y, floor_y + CATWALK_HEIGHT_M)
	if _anyone_under(ramp):
		ramp.free()
		return
	_ramp_due = false
	slag_ramp = ramp
	add_child(ramp)


## Any character body (player or enemy) caught inside where `ramp` would go.
func _anyone_under(ramp: BossSlagRamp) -> bool:
	var box := BoxShape3D.new()
	var bottom: float = ramp.floor_y
	box.size = Vector3(BossSlagRamp.WIDTH_M + 2.0, ramp.top_y - bottom + 2.0,
			BossSlagRamp.RUN_M + BossSlagRamp.LIP_M + 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 0xFFFFFFFF
	query.transform = global_transform * Transform3D(Basis.IDENTITY,
			Vector3(0.0, (bottom + ramp.top_y) * 0.5, (BossSlagRamp.LIP_M - BossSlagRamp.RUN_M) * 0.5))
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 64):
		var body := hit["collider"] as CharacterBody3D
		if body != null and ramp.would_trap(to_local(body.global_position)):
			return true
	return false


func _remove_ramp() -> void:
	if slag_ramp == null:
		return
	remove_child(slag_ramp)
	slag_ramp.queue_free()
	slag_ramp = null


## A restart from the start clears the ramp. A Phase 2 or 3 checkpoint keeps the arms torn off.
func _on_player_respawned() -> void:
	var heart := get_parent() as BossController
	if heart != null and heart.checkpoint_phase() >= 2:
		return
	_ramp_due = false
	_remove_ramp()


# --- poses (rig is the arm's pivot at the wall socket; the clips bend the arm on top) ------------

func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _idle_xf() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(IDLE_PITCH_DEG), 0.0, 0.0)), Vector3(0.0, RIG_HEIGHT_M, 2.0))


func _hidden_xf() -> Transform3D:
	return Transform3D(Basis(), Vector3(0.0, RIG_HEIGHT_M, HIDDEN_OFFSET_M))


func _start_slide(to: Transform3D, fold_from: float, fold_to: float) -> void:
	_slide_from = rig.transform
	_slide_to = to
	_fold_from = fold_from
	_fold_to = fold_to
	_slide_t = 0.0
	_slide_s = _clip_length(&"retract")


## Into or out of the wall over the `retract` clip's length. True while still moving.
func _tick_slide(delta: float) -> bool:
	if _slide_t >= _slide_s:
		return false
	_slide_t = minf(_slide_t + delta, _slide_s)
	var k: float = _slide_t / _slide_s
	rig.transform = _slide_from.interpolate_with(_slide_to, _ease(k))
	_clip(&"retract", lerpf(_fold_from, _fold_to, k))
	return true


func _yaw_toward(dir: Vector3) -> float:
	var local: Vector3 = global_basis.inverse() * dir
	return atan2(-local.x, -local.z)


## Rig pose that puts the fist at `point` (arm space) when the clip is at `fist` (rig space), aimed
## straight at it and kept within `max_reach` of the socket.
func _reach_xf(point: Vector3, fist: Vector3, max_reach: float) -> Transform3D:
	var yaw: float = atan2(-point.x, -point.z)
	var fist_reach: float = Vector2(fist.x, fist.z).length()
	var fwd: float = clampf(Vector2(point.x, point.z).length() - fist_reach, -HIDDEN_OFFSET_M, max_reach - fist_reach)
	var basis := Basis(Vector3.UP, yaw)
	return Transform3D(basis, Vector3(0.0, point.y - fist.y, 0.0) + basis * Vector3(0.0, 0.0, -fwd))


## Where the slam's fist lands, in arm space: on the circle's floor.
func _slam_aim() -> Vector3:
	return global_transform.affine_inverse() * (_slam_point + Vector3(0.0, SLAM_FIST_ABOVE_FLOOR_M, 0.0))


## Where the jab's fist lands, in arm space: the target's chest, or as close as the arm reaches.
func _jab_aim() -> Vector3:
	var aim: Vector3 = global_transform.affine_inverse() * _target_pos()
	aim.y = minf(aim.y + JAB_AIM_UP_M, JAB_AIM_MAX_M)
	return aim


## The rig at the moment the blow lands.
func _strike_xf(kind: StringName) -> Transform3D:
	match kind:
		&"slam":
			return _reach_xf(_slam_aim(), _hit_fist[&"slam"], INF)
		&"jab":
			return _reach_xf(_jab_aim(), _hit_fist[&"jab"], ARM_LENGTH_M + Tune.data.boss_arm_jab_hit_radius_m)
	return _idle_xf()


## The sweep's rig for the clip's current pose: turned so the fist's bearing is `bearing_deg` from
## `_sweep_dir`, and set so the fist runs half the sweep's hit height above the floor it swings along.
func _sweep_xf(bearing_deg: float) -> Transform3D:
	var fist: Vector3 = fist_point()
	var yaw: float = _yaw_toward(_sweep_dir) + deg_to_rad(bearing_deg) - atan2(-fist.x, -fist.z)
	var fist_y: float = _sweep_floor_y - global_position.y + Tune.data.boss_arm_sweep_height_m * 0.5
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(0.0, fist_y - fist.y, 0.0))


func _pose_idle(delta: float) -> void:
	if _tick_slide(delta):
		return
	if _recover_kind != &"":
		_recover_t += delta
		var length: float = _clip_length(_recover_kind) - float(CLIP_HIT[_recover_kind])
		var k: float = _recover_t / maxf(length, 0.01)
		_clip(_recover_kind, float(CLIP_HIT[_recover_kind]) + length * minf(k, 1.0))
		rig.transform = _recover_from.interpolate_with(_idle_xf(), _ease(k))
		if k >= 1.0:
			_recover_kind = &""
			_idle_t = 0.0
		return
	_idle_t += delta
	_clip(&"idle", fposmod(_idle_t, _clip_length(&"idle")))
	rig.transform = _idle_xf()


func _pose_tell() -> void:
	var k: float = clampf(_t / maxf(_tell_s, 0.01), 0.0, 1.0)
	_clip(current_kind, k * float(CLIP_TELL_END[current_kind]))
	var goal: Transform3D
	if current_kind == &"sweep":
		goal = _sweep_xf(_sweep_deg(0.0) * k)
	else:
		goal = _strike_xf(current_kind)
	rig.transform = _from.interpolate_with(goal, _ease(k))


func _pose_strike() -> void:
	var k: float = clampf(_t / maxf(_strike_s, 0.01), 0.0, 1.0)
	var tell_end: float = CLIP_TELL_END[current_kind]
	var hit: float = CLIP_HIT[current_kind]
	if current_kind == &"sweep":
		_clip(&"sweep", lerpf(tell_end, hit, k))
		rig.transform = _sweep_xf(_sweep_deg(k))
	else:
		# the blow lands at the strike's midpoint, when the attack code deals its damage, and holds
		_clip(current_kind, lerpf(tell_end, hit, minf(k * 2.0, 1.0)))
		rig.transform = _strike_xf(current_kind)


## A parried jab is knocked back, then eases home while the clip plays its rebound.
func _pose_recoil() -> void:
	var k: float = clampf(_t / maxf(Tune.data.boss_arm_recoil_s, 0.01), 0.0, 1.0)
	_clip(&"jab", lerpf(CLIP_HIT[&"jab"], _clip_length(&"jab"), k))
	var knocked: Transform3D = _recover_from.translated_local(Vector3(0.0, 0.0, RECOIL_KNOCK_M))
	rig.transform = knocked.interpolate_with(_idle_xf(), _ease(k))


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


## Where the attack visibly starts; the shared token pool's on-screen check reads it.
func get_attack_visibility_point() -> Vector3:
	return ($Rig/Fist as Node3D).global_position # the knuckle; the skinned `fist_mesh` sits at the socket
