class_name JackalClaw
extends "res://enemies/base/enemy_base.gd"
## Jackal Claw (fodder A, Level 1) — melee swarm rusher from council D-001 Proposal A.
## Extends `EnemyBase` for shared `Damageable` + `Hurtbox` health, `AttackTokenPool` caps,
## shared `ParryTell` electric cyan (`#36f0ff`) claw tells, stagger, and explosion knockback.
## Rushes slightly slower than player run speed, fans into a front half-ring in packs,
## and executes a parryable 2-swipe claw combo with a ~0.5 s cyan tell on each swipe.

const JackalClawVisualScript := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")

const GROUP_ENEMIES := &"enemies"
const GROUP_JACKAL_CLAW := &"jackal_claw"
const NAV_REFRESH_S := 0.15
const TELL_YAW_LOCK_TAIL_S := 0.12
const PACK_COHESION_RANGE_M := 30.0
const SLOT_ARRIVE_TOLERANCE_M := 0.35
const SWIPE_FRONT_DOT_MIN := 0.25
## Highest height gap a swipe can land across (#1593): the hit check and the combo start share it,
## so a Claw below a ledge never starts a swipe (or holds a melee token) it cannot land.
const SWIPE_MAX_HEIGHT_GAP_M := 2.0
## The swipe is checked for walls along a line this high above the Claw and the target (#1658).
const MELEE_LINE_HEIGHT_M := 1.0

enum State {
	CHASE,
	SWIPE_1_TELL,
	SWIPE_1_ACTIVE,
	COMBO_GAP,
	SWIPE_2_TELL,
	SWIPE_2_ACTIVE,
	RECOVERY,
	STAGGERED,
	DEAD,
}

signal swipe_tell_started(swipe_index: int, duration_s: float)
signal swipe_tell_ended(swipe_index: int, parried: bool)
signal swipe_struck(swipe_index: int, hit_target: bool)
signal parried(parrier: Node, stagger_s: float)

## Optional explicit target node; if empty, auto-discovers `Player` in the active scene tree.
@export var target_path: NodePath = NodePath("")
## Disables autonomous movement/attacking when false (useful for staged inspection).
@export var ai_enabled: bool = true

var _state: State = State.CHASE
var _state_timer: float = 0.0
var _state_duration: float = 0.0
var _attack_cooldown: float = 0.0
var _nav_refresh_left: float = 0.0
var _current_swipe_index: int = 0
var _swipe_hit_checked: bool = false
var _target: Node3D
var _last_slot_position: Vector3 = Vector3.ZERO
var _ai_velocity: Vector3 = Vector3.ZERO
## True once this Claw has reached its fan-out standoff point (#699) and may close in.
var _standoff_reached: bool = false
## The single cyan bounce light both claws' tells share (#1233), and the tell it is following.
var _tell_light: OmniLight3D
var _tell_light_source: ParryTellScript

@onready var _nav_agent: NavigationAgent3D = %NavAgent
@onready var _visual: JackalClawVisualScript = %VisualRoot as JackalClawVisualScript


func _ready() -> void:
	add_to_group(GROUP_ENEMIES)
	add_to_group(GROUP_JACKAL_CLAW)
	EnemyBase.invalidate_group_cache()
	if max_health <= 0.0:
		max_health = Tune.data.jackal_claw_max_health
	super._ready()
	_setup_visual_components()
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = _find_player_target()
	_last_slot_position = global_position


func _physics_process(delta: float) -> void:
	if not is_dead:
		if _attack_cooldown > 0.0:
			_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
		if not is_instance_valid(_target):
			_target = _find_player_target()

	super._physics_process(delta)
	_tick_tell_light()

	if _visual != null:
		if is_dead:
			_visual.update_pose(delta, 0.0)
		else:
			var flat_speed: float = Vector2(velocity.x, velocity.z).length()
			var speed_ratio: float = flat_speed / maxf(0.1, Tune.data.jackal_claw_run_speed)
			_visual.update_pose(delta, speed_ratio)


## Effective maximum health, defaulting to `Tune.data.jackal_claw_max_health`.
func get_effective_max_health() -> float:
	return max_health if max_health > 0.0 else Tune.data.jackal_claw_max_health


## Assigns the pursuit/combat target explicitly (used by spawners, proof scenes, and tests).
func set_target(node: Node3D) -> void:
	_target = node


## Returns the current target node, if any.
func get_target() -> Node3D:
	return _target


## Returns the active AI state enum value.
func get_state() -> State:
	return _state


## Returns `1` or `2` during a swipe tell/strike, or `0` outside active swipes.
func get_current_swipe_index() -> int:
	return _current_swipe_index


## Returns `true` while the electric cyan (`#36f0ff`) parryable swipe tell is active.
func is_cyan_tell_active() -> bool:
	return _state == State.SWIPE_1_TELL or _state == State.SWIPE_2_TELL


## Parryable hook (D-001 / Task #125): true during either swipe's cyan tell or active strike.
func is_parryable() -> bool:
	return (
		_state == State.SWIPE_1_TELL
		or _state == State.SWIPE_1_ACTIVE
		or _state == State.SWIPE_2_TELL
		or _state == State.SWIPE_2_ACTIVE
	)


## Parryable hook: interrupts the current swipe combo, releases the melee token, and staggers
## for `Tune.data.parry_stagger_s` (1.5 s) with extra weakpoint vulnerability via `EnemyBase`.
func try_parry(parrier: Node = null) -> bool:
	if is_dead or not is_parryable():
		return false
	var interrupted_swipe: int = _current_swipe_index
	var was_tell: bool = is_cyan_tell_active()
	_current_swipe_index = 0
	_swipe_hit_checked = false
	_attack_cooldown = Tune.data.jackal_claw_attack_cooldown_s
	var stagger_s: float = Tune.data.parry_stagger_s
	apply_stagger(stagger_s, Tune.data.parry_weakpoint_mult)
	if was_tell:
		swipe_tell_ended.emit(interrupted_swipe, true)
	parried.emit(parrier, stagger_s)
	return true


## Returns the world-space half-ring slot position assigned to this Claw around its target.
func get_ring_slot_position() -> Vector3:
	if not is_instance_valid(_target):
		return global_position
	_last_slot_position = _compute_half_ring_slot()
	return _last_slot_position


## Forces the visual and state directly into a swipe tell for proof/inspection scenes.
func start_combo_now() -> bool:
	if is_dead or is_staggered():
		return false
	if not request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera()):
		return false
	_enter_swipe_tell(1)
	return true


func _compute_ai_velocity(delta: float) -> Vector3:
	if not ai_enabled:
		_steer_horizontal(Vector3.ZERO, delta)
		return _ai_velocity
	_tick_state_machine(delta)
	return _ai_velocity


func _on_damaged(_amount: float, _source: Node, is_weakpoint: bool) -> void:
	if _visual != null:
		_visual.trigger_hit_flash(is_weakpoint)


func _on_stagger_started(_duration_s: float, _extra_wp_mult: float) -> void:
	_state = State.STAGGERED
	_ai_velocity = Vector3.ZERO
	_current_swipe_index = 0
	_swipe_hit_checked = false
	if _visual != null:
		_visual.set_swipe_tell(false, 0, 0.0)
		_visual.set_swipe_strike(false, 0, 0.0)
		_visual.set_staggered(true)


func _on_stagger_ended() -> void:
	if not is_dead:
		_state = State.CHASE
	if _visual != null:
		_visual.set_staggered(false)


func _on_died(_source: Node, by_weakpoint: bool) -> void:
	var was_tell: bool = is_cyan_tell_active()
	var prev_swipe: int = _current_swipe_index
	_current_swipe_index = 0
	_state = State.DEAD
	_ai_velocity = Vector3.ZERO
	if _visual != null:
		_visual.play_death(by_weakpoint)
	if was_tell:
		swipe_tell_ended.emit(prev_swipe, false)


func _setup_visual_components() -> void:
	if _visual == null:
		return
	if body_meshes.is_empty():
		body_meshes.assign(_visual.get_body_meshes())

	var right_anchor: Node3D = _visual.get_right_claw_tell_anchor()
	if right_anchor != null:
		var tell_right := ParryTellScript.new()
		tell_right.name = "RightClawParryTell"
		tell_right.glint_size_m = 0.72
		tell_right.target_meshes.assign(_visual.get_right_claw_meshes())
		tell_right.enable_light = false
		right_anchor.add_child(tell_right)
		JackalClawVisualScript.make_glint_lazy(tell_right)
		_connect_tell_light(tell_right, right_anchor)
		register_parry_tell(tell_right)

	var left_anchor: Node3D = _visual.get_left_claw_tell_anchor()
	if left_anchor != null:
		var tell_left := ParryTellScript.new()
		tell_left.name = "LeftClawParryTell"
		tell_left.glint_size_m = 0.72
		tell_left.target_meshes.assign(_visual.get_left_claw_meshes())
		tell_left.enable_light = false
		left_anchor.add_child(tell_left)
		JackalClawVisualScript.make_glint_lazy(tell_left)
		_connect_tell_light(tell_left, left_anchor)
		register_parry_tell(tell_left)


## One cyan bounce light serves both claws (#1233, 1 omni/spot per enemy): it hops to the claw whose
## tell is running and follows the same pop-in / crescendo as the tell's own light did.
func _connect_tell_light(tell: ParryTellScript, anchor: Node3D) -> void:
	if _tell_light == null:
		_tell_light = OmniLight3D.new()
		_tell_light.name = "ParryLight"
		_tell_light.light_color = ParryTellScript.PARRY_CYAN
		_tell_light.omni_range = 2.8
		_tell_light.light_energy = 2.2
		_tell_light.shadow_enabled = false
		_tell_light.distance_fade_enabled = true
		_tell_light.distance_fade_begin = 25.0
		_tell_light.distance_fade_length = 10.0
		_tell_light.visible = false
		anchor.add_child(_tell_light)
	tell.tell_started.connect(func(_duration_s: float) -> void:
		_tell_light_source = tell
		_tell_light.reparent(anchor, false)
		_tell_light.visible = true
		_tick_tell_light())
	tell.tell_ended.connect(func(_completed: bool) -> void:
		if _tell_light_source == tell:
			_tell_light_source = null
			_tell_light.visible = false)


func _tick_tell_light() -> void:
	if _tell_light_source == null or not is_instance_valid(_tell_light_source):
		return
	var progress: float = _tell_light_source.get_progress()
	var pop_in: float = clampf(progress / 0.15, 0.45, 1.0)
	var crescendo: float = 1.3 if _tell_light_source.is_crescendo() else 1.0
	_tell_light.light_energy = 2.2 * pop_in * crescendo


func _tick_state_machine(delta: float) -> void:
	match _state:
		State.CHASE:
			_tick_chase(delta)
		State.SWIPE_1_TELL:
			_tick_swipe_tell(delta, 1, State.SWIPE_1_ACTIVE)
		State.SWIPE_1_ACTIVE:
			_tick_swipe_active(delta, 1, State.COMBO_GAP)
		State.COMBO_GAP:
			_tick_combo_gap(delta)
		State.SWIPE_2_TELL:
			_tick_swipe_tell(delta, 2, State.SWIPE_2_ACTIVE)
		State.SWIPE_2_ACTIVE:
			_tick_swipe_active(delta, 2, State.RECOVERY)
		State.RECOVERY:
			_tick_recovery(delta)
		State.STAGGERED:
			_steer_horizontal(Vector3.ZERO, delta)
		State.DEAD:
			_steer_horizontal(Vector3.ZERO, delta)


func _tick_chase(delta: float) -> void:
	var tune := Tune.data
	if not is_instance_valid(_target):
		_steer_horizontal(Vector3.ZERO, delta)
		return

	var to_target: Vector3 = _target.global_position - global_position
	var flat_to_target := Vector3(to_target.x, 0.0, to_target.z)
	var dist_to_target: float = flat_to_target.length()

	# Check whether we can initiate the 2-swipe combo (range + cooldown + on-screen + shared melee token).
	if (
		_attack_cooldown <= 0.0
		and dist_to_target <= tune.jackal_claw_attack_range_m
		and absf(to_target.y) <= SWIPE_MAX_HEIGHT_GAP_M
		and request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera())
	):
		_enter_swipe_tell(1)
		return

	var slot_pos: Vector3 = _compute_half_ring_slot()
	_last_slot_position = slot_pos
	var steer_goal: Vector3 = slot_pos
	var pool: AttackTokenPoolScript = get_attack_token_pool()
	if dist_to_target > AttackTokenPoolScript.STANDOFF_M + 4.0:
		_standoff_reached = false
	if pool != null and not _standoff_reached:
		var standoff: Vector3 = pool.get_approach_point(self, _target, AttackTokenPoolScript.SlotRole.FRONT)
		var standoff_gap: float = Vector2(standoff.x - global_position.x, standoff.z - global_position.z).length()
		if standoff_gap < 1.0 or dist_to_target <= AttackTokenPoolScript.STANDOFF_M:
			_standoff_reached = true
		else:
			steer_goal = standoff
	var move_goal: Vector3 = _resolve_navigation_waypoint(steer_goal, delta)
	var to_goal := Vector3(move_goal.x - global_position.x, 0.0, move_goal.z - global_position.z)
	var dist_to_slot: float = Vector2(steer_goal.x - global_position.x, steer_goal.z - global_position.z).length()

	var desired_dir := Vector3.ZERO
	if dist_to_slot > SLOT_ARRIVE_TOLERANCE_M and to_goal.length_squared() > 0.0004:
		desired_dir = to_goal.normalized()

	var separation: Vector3 = _compute_pack_separation()
	var combined: Vector3 = desired_dir + separation
	var desired_vel := Vector3.ZERO
	if combined.length_squared() > 0.0004:
		var speed_scale: float = 1.0
		if dist_to_slot <= SLOT_ARRIVE_TOLERANCE_M:
			# Holding half-ring slot: only apply gentle separation nudge.
			speed_scale = clampf(separation.length(), 0.0, 0.45)
		desired_vel = combined.normalized() * (tune.jackal_claw_run_speed * speed_scale)

	_steer_horizontal(desired_vel, delta)
	if flat_to_target.length_squared() > 0.001:
		_face_direction(flat_to_target.normalized(), delta)


func _enter_swipe_tell(swipe_index: int) -> void:
	_state = State.SWIPE_1_TELL if swipe_index == 1 else State.SWIPE_2_TELL
	_current_swipe_index = swipe_index
	_swipe_hit_checked = false
	_state_duration = Tune.data.jackal_claw_swipe_tell_s
	_state_timer = _state_duration
	start_parry_tell(_state_duration, swipe_index - 1)
	if _visual != null:
		_visual.set_swipe_tell(true, swipe_index, 0.0)
	swipe_tell_started.emit(swipe_index, _state_duration)


func _tick_swipe_tell(delta: float, swipe_index: int, next_state: State) -> void:
	_steer_horizontal(Vector3.ZERO, delta)
	# Track target yaw early in wind-up, then lock in final 0.12 s so sidestepping works fairly.
	if is_instance_valid(_target) and _state_timer > TELL_YAW_LOCK_TAIL_S:
		var flat_to_target := Vector3(
			_target.global_position.x - global_position.x,
			0.0,
			_target.global_position.z - global_position.z,
		)
		if flat_to_target.length_squared() > 0.001:
			_face_direction(flat_to_target.normalized(), delta)

	_state_timer -= delta
	var progress: float = 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)
	if _visual != null:
		_visual.set_swipe_tell(true, swipe_index, progress)

	if _state_timer <= 0.0:
		stop_parry_tell()
		swipe_tell_ended.emit(swipe_index, false)
		_state = next_state
		_state_duration = Tune.data.jackal_claw_swipe_active_s
		_state_timer = _state_duration
		_swipe_hit_checked = false
		if _visual != null:
			_visual.set_swipe_strike(true, swipe_index, 0.0)


func _tick_swipe_active(delta: float, swipe_index: int, next_state: State) -> void:
	var tune := Tune.data
	var forward := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z)
	if forward.length_squared() > 0.0001:
		forward = forward.normalized()
	_steer_horizontal(forward * tune.jackal_claw_lunge_speed_mps, delta)

	if not _swipe_hit_checked:
		_swipe_hit_checked = true
		var did_hit: bool = _try_hit_target()
		swipe_struck.emit(swipe_index, did_hit)
		if _state == State.STAGGERED:
			return # parried as it connected (#1593): the stagger already cleared the strike visual

	_state_timer -= delta
	var progress: float = 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)
	if _visual != null:
		_visual.set_swipe_strike(true, swipe_index, progress)

	if _state_timer <= 0.0:
		if _visual != null:
			_visual.set_swipe_strike(false, swipe_index, 0.0)
		_state = next_state
		if next_state == State.COMBO_GAP:
			_state_duration = tune.jackal_claw_combo_gap_s
			_state_timer = _state_duration
		else:
			release_attack_token()
			_current_swipe_index = 0
			_state_duration = tune.jackal_claw_recovery_s
			_state_timer = _state_duration
			_attack_cooldown = tune.jackal_claw_attack_cooldown_s


func _tick_combo_gap(delta: float) -> void:
	_steer_horizontal(Vector3.ZERO, delta)
	if is_instance_valid(_target):
		var flat_to_target := Vector3(
			_target.global_position.x - global_position.x,
			0.0,
			_target.global_position.z - global_position.z,
		)
		if flat_to_target.length_squared() > 0.001:
			_face_direction(flat_to_target.normalized(), delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_swipe_tell(2)


func _tick_recovery(delta: float) -> void:
	_steer_horizontal(Vector3.ZERO, delta)
	if is_instance_valid(_target):
		var flat_to_target := Vector3(
			_target.global_position.x - global_position.x,
			0.0,
			_target.global_position.z - global_position.z,
		)
		if flat_to_target.length_squared() > 0.001:
			_face_direction(flat_to_target.normalized(), delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state = State.CHASE


func _try_hit_target() -> bool:
	if not is_instance_valid(_target):
		return false
	var tune := Tune.data
	var to_target: Vector3 = _target.global_position - global_position
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = flat.length()
	if dist > tune.jackal_claw_hit_reach_m or absf(to_target.y) > SWIPE_MAX_HEIGHT_GAP_M:
		return false
	var forward := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
	if dist > 0.05 and forward.dot(flat.normalized()) < SWIPE_FRONT_DOT_MIN:
		return false
	if _swipe_blocked_by_wall():
		return false
	if _target.has_method(&"apply_damage"):
		_target.call(&"apply_damage", tune.jackal_claw_swipe_damage, self)
		return true
	return false


## True when level geometry (a StaticBody3D, CSG or GridMap wall) sits between this Claw and the
## target, cast 1 m up at both ends. Characters, hurtboxes and other moving bodies never block (#1658).
func _swipe_blocked_by_wall() -> bool:
	if not is_inside_tree() or not is_instance_valid(_target):
		return false
	var up := Vector3.UP * MELEE_LINE_HEIGHT_M
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	if _target is CollisionObject3D:
		exclude.append((_target as CollisionObject3D).get_rid())
	for _i: int in 8:
		var query := PhysicsRayQueryParameters3D.create(global_position + up, _target.global_position + up, 0xFFFFFFFF, exclude)
		var result: Dictionary = space.intersect_ray(query)
		if result.is_empty():
			return false
		var collider: Object = result.get("collider")
		if collider is StaticBody3D or collider is CSGShape3D or collider is GridMap:
			return true
		exclude.append(result.get("rid") as RID)
	return false


func _compute_half_ring_slot() -> Vector3:
	var tune := Tune.data
	var target_pos: Vector3 = _target.global_position
	var pack: Array[JackalClaw] = _gather_packmates()
	if pack.size() <= 1:
		var direct := Vector3(global_position.x - target_pos.x, 0.0, global_position.z - target_pos.z)
		var dir: Vector3 = direct.normalized() if direct.length_squared() > 0.001 else _target_front_axis()
		return Vector3(target_pos.x, global_position.y, target_pos.z) + dir * tune.jackal_claw_ring_radius_m

	var center_axis: Vector3 = _ring_center_axis(pack, target_pos)
	var right_axis: Vector3 = Vector3.UP.cross(center_axis).normalized()
	if right_axis.length_squared() < 0.001:
		right_axis = Vector3.RIGHT

	# Sort packmates smoothly by signed angle around `center_axis` so slots never cross over.
	var entries: Array[Dictionary] = []
	for mate: JackalClaw in pack:
		var rel := Vector3(mate.global_position.x - target_pos.x, 0.0, mate.global_position.z - target_pos.z)
		var angle: float = 0.0
		if rel.length_squared() > 0.0004:
			var rel_dir: Vector3 = rel.normalized()
			angle = atan2(center_axis.cross(rel_dir).y, center_axis.dot(rel_dir))
		var lateral: float = right_axis.dot(rel)
		entries.append({
			"node": mate,
			"angle": angle,
			"lateral": lateral,
			"id": mate.get_instance_id(),
		})
	entries.sort_custom(_sort_pack_entry)

	var my_idx: int = 0
	for i: int in entries.size():
		if entries[i]["node"] == self:
			my_idx = i
			break

	var half_arc_rad: float = deg_to_rad(tune.jackal_claw_ring_half_arc_deg)
	var t: float = float(my_idx) / float(maxi(1, entries.size() - 1))
	var slot_angle: float = lerpf(-half_arc_rad, half_arc_rad, t)
	var slot_dir: Vector3 = center_axis.rotated(Vector3.UP, slot_angle).normalized()
	return Vector3(target_pos.x, global_position.y, target_pos.z) + slot_dir * tune.jackal_claw_ring_radius_m


func _ring_center_axis(pack: Array[JackalClaw], target_pos: Vector3) -> Vector3:
	# If the target is a live Player with an active camera, fan across the player's front view.
	var cam: Camera3D = _get_target_camera()
	if cam != null and cam.current:
		return _target_front_axis()
	# Otherwise (headless tests or fixed rig cameras), center the half-ring on the pack's approach side.
	var centroid := Vector3.ZERO
	for mate: JackalClaw in pack:
		centroid += mate.global_position
	centroid /= float(pack.size())
	var from_target := Vector3(centroid.x - target_pos.x, 0.0, centroid.z - target_pos.z)
	if from_target.length_squared() > 0.01:
		return from_target.normalized()
	return _target_front_axis()


func _target_front_axis() -> Vector3:
	var f := Vector3(-_target.global_basis.z.x, 0.0, -_target.global_basis.z.z)
	if f.length_squared() > 0.0001:
		return f.normalized()
	return Vector3.FORWARD


func _gather_packmates() -> Array[JackalClaw]:
	var result: Array[JackalClaw] = []
	var tree: SceneTree = get_tree()
	if tree == null:
		result.append(self)
		return result
	var target_pos: Vector3 = _target.global_position
	for node: Node in EnemyBase.get_group_cached(tree, GROUP_JACKAL_CLAW):
		if not (node is JackalClaw):
			continue
		var mate: JackalClaw = node as JackalClaw
		if mate.is_dead or not mate.is_inside_tree():
			continue
		if mate.global_position.distance_to(target_pos) <= PACK_COHESION_RANGE_M:
			result.append(mate)
	if not result.has(self):
		result.append(self)
	return result


func _compute_pack_separation() -> Vector3:
	var tune := Tune.data
	var sep_radius: float = tune.jackal_claw_separation_radius_m
	var push := Vector3.ZERO
	var tree: SceneTree = get_tree()
	if tree == null or sep_radius <= 0.0:
		return push
	for node: Node in EnemyBase.get_group_cached(tree, GROUP_JACKAL_CLAW):
		if node == self or not (node is JackalClaw):
			continue
		var mate: JackalClaw = node as JackalClaw
		if mate.is_dead or not mate.is_inside_tree():
			continue
		var diff := Vector3(global_position.x - mate.global_position.x, 0.0, global_position.z - mate.global_position.z)
		var d: float = diff.length()
		if d < sep_radius:
			var away: Vector3
			if d > 0.001:
				away = diff / d
			else:
				# Deterministic lateral tie-break if two packmates spawn on identical coordinates.
				var sign_x: float = 1.0 if get_instance_id() > mate.get_instance_id() else -1.0
				away = Vector3(sign_x, 0.0, 0.0)
			var strength: float = (sep_radius - d) / sep_radius
			push += away * (strength * tune.jackal_claw_separation_weight)
	return push


func _resolve_navigation_waypoint(goal: Vector3, delta: float) -> Vector3:
	if _nav_agent == null or not is_inside_tree():
		return goal
	var nav_map: RID = _nav_agent.get_navigation_map()
	if not EnemyBase.nav_map_has_regions(nav_map):
		return goal
	_nav_refresh_left -= delta
	if _nav_refresh_left <= 0.0 or _nav_agent.target_position.distance_squared_to(goal) > 0.16:
		_nav_agent.target_position = goal
		_nav_refresh_left = NAV_REFRESH_S
	if _nav_agent.is_navigation_finished():
		return goal
	return _nav_agent.get_next_path_position()


func _get_target_camera() -> Camera3D:
	if not is_instance_valid(_target):
		return null
	return _target.get_node_or_null(^"Camera") as Camera3D


func _steer_horizontal(desired_vel: Vector3, delta: float) -> void:
	var accel: float = Tune.data.jackal_claw_accel_mps2 * delta
	var flat := Vector3(_ai_velocity.x, 0.0, _ai_velocity.z)
	flat = flat.move_toward(Vector3(desired_vel.x, 0.0, desired_vel.z), accel)
	_ai_velocity = Vector3(flat.x, 0.0, flat.z)


func _face_direction(flat_dir: Vector3, delta: float) -> void:
	var target_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	var diff: float = wrapf(target_yaw - rotation.y, -PI, PI)
	var max_step: float = Tune.data.jackal_claw_turn_speed_rad * delta
	rotation.y = wrapf(rotation.y + clampf(diff, -max_step, max_step), -PI, PI)


func _find_player_target() -> Node3D:
	return EnemyBase.find_player_cached(get_tree())


static func _sort_pack_entry(a: Dictionary, b: Dictionary) -> bool:
	var angle_a: float = float(a["angle"])
	var angle_b: float = float(b["angle"])
	if not is_equal_approx(angle_a, angle_b):
		return angle_a < angle_b
	var lat_a: float = float(a["lateral"])
	var lat_b: float = float(b["lateral"])
	if not is_equal_approx(lat_a, lat_b):
		return lat_a < lat_b
	return int(a["id"]) < int(b["id"])
