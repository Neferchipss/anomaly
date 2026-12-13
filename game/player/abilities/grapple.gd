extends Node
## Sekiro-style grapple (`Player/Abilities/Grapple`, DESIGN → Grapple, D-002).
## Targets placed nodes in group `&"grapple_point"` inside range, aim cone and line of sight,
## pulls the player along a collision-checked upward arc, and launches with preserved momentum.

const GRAPPLE_GROUP := &"grapple_point"
const TIME_EPSILON := 0.0001
const LOS_END_MARGIN_M := 0.15
## Normalization factor (27/4) so `ARC_NORM * u * (1 - u)^2` peaks at 1.0 (u = 1/3) with zero end slope.
const ARC_NORM := 6.75
const OBSTRUCT_PROGRESS_RATIO := 0.25
const OBSTRUCT_TICKS := 2
## Arriving at the end of the arc this far short of it is a snag too: a lip often catches only the
## last tick, which the two-tick check never sees (#728).
const ARRIVAL_SHORT_M := 0.25
const MANTLE_STEP_M := 0.1
## Below this horizontal exit speed (a vertical pull) there is no direction for the speed floor.
const EXIT_FLOOR_MIN_DIR_MPS := 0.5
## The mid-pull scan for the next hook runs at 10 Hz (perf, #777); a press rescans at once.
const PULL_SCAN_INTERVAL_S := 0.1

## A press this far outside the aim cone (x the cone) finds no candidate and never buffers.
const BUFFER_CONE_MULT := 1.5
const FLICK_LENGTH_M := 3.0
const FLICK_TIME_S := 0.12
const FLASH_TIME_S := 0.1
const CLACK_DB := -12.0
const AIM_GROUP := &"grapple_ability"

const ROPE_COLOR := Color(0.6157, 1.0, 0.2902, 1.0) # #9dff4a (art bible)
const INK_COLOR := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012 (art bible)
const ROPE_HAND_OFFSET := Vector3(-0.34, -0.24, -0.45)
const ROPE_RADIUS_M := 0.022
const ROPE_OUTLINE_GROW := 0.014

## A press found nothing to hook: `reason` is `&"too_far"`, `&"blocked"`, `&"locked"` or `&"none"`.
signal press_failed(reason: StringName)

## Currently highlighted candidate in sight, or `null` when nothing is targetable.
## While pulling this is the next hook (never `active_point`).
var current_target: Node3D = null
## Point currently being pulled toward, or `null` when idle.
var active_point: Node3D = null
## Arrival velocity sampled on the last completed/released pull (before exit scaling).
var last_arrival_velocity: Vector3 = Vector3.ZERO
## Velocity passed to `Player.launch()` on the last completed/released pull.
var last_exit_velocity: Vector3 = Vector3.ZERO

var _pull_start_pos: Vector3 = Vector3.ZERO
var _pull_target_pos: Vector3 = Vector3.ZERO
var _pull_duration: float = 0.0
var _pull_elapsed: float = 0.0
var _pull_arc_height: float = 0.0
var _obstructed_ticks: int = 0

var _global_cooldown_left: float = 0.0
var _point_cooldowns: Dictionary[int, float] = {}
var _buffer_left: float = 0.0
var _scan_left: float = 0.0
var _queued_point: Node3D = null
## A jump pressed during this pull, waiting for early release to be allowed (#729).
var _jump_buffered: bool = false

## Hook a press made during the current pull is holding for arrival (read-only), or `null`.
var queued_point: Node3D:
	get:
		return _queued_point if is_instance_valid(_queued_point) else null

## Line-of-sight checks made by the last `refresh_target()` (capped by `grapple_los_checks_max`).
var last_scan_los_checks: int = 0

var _fov_offset_deg: float = 0.0
var _rope: MeshInstance3D = null
var _flick_left: float = 0.0
var _flash_left: float = 0.0
var _flash_point: Node3D = null
var _clack_player: AudioStreamPlayer = null

@onready var _player: Player = owner as Player
@onready var _camera: Camera3D = _player.get_node(^"Camera") as Camera3D
@onready var _look: Node = _player.get_node_or_null(^"Look")


func _ready() -> void:
	Events.player_died.connect(reset)
	var dash: Node = get_parent().get_node_or_null(^"RageDash")
	if dash != null:
		# a dash cuts the rope (D-002); `started` fires before the dash takes `motion_locked`
		dash.connect(&"started", cut_rope.unbind(1))
	add_to_group(AIM_GROUP)
	_build_rope()


func _process(delta: float) -> void:
	_update_fov(delta)
	if is_pulling():
		_update_rope()
	elif _flick_left > 0.0:
		_flick_left = maxf(0.0, _flick_left - delta)
		_update_flick()


func _physics_process(delta: float) -> void:
	step(delta)


## Advances cooldowns, target scanning, input buffering, or the active pull by `delta` seconds.
func step(delta: float) -> void:
	_tick_cooldowns(delta)
	if _buffer_left > 0.0:
		_buffer_left = maxf(0.0, _buffer_left - delta)

	var pressed: bool = is_instance_valid(_player) and _player.input_enabled \
			and InteractGate.just_pressed(&"grapple") \
			and ToolUnlocks.allows(self, &"grapple")
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
	if pressed and not _cone_candidates(BUFFER_CONE_MULT).is_empty():
		_buffer_left = maxf(Tune.data.grapple_input_buffer_s, 0.0)

	if is_pulling():
		# keep scanning so the next hook lights up; a press then is held, not dropped
		_scan_left -= delta
		if pressed or _scan_left <= TIME_EPSILON:
			refresh_target()
		if pressed:
			_try_queue()
		_drop_queue_if_dead()
		_step_pull(delta)
		return

	refresh_target()

	if pressed or _buffer_left > 0.0:
		if try_grapple():
			_buffer_left = 0.0
		elif pressed:
			_fail_press()


func is_pulling() -> bool:
	return active_point != null


func is_on_global_cooldown() -> bool:
	return _global_cooldown_left > TIME_EPSILON


func global_cooldown_left() -> float:
	return _global_cooldown_left


func is_point_locked(point: Node3D) -> bool:
	if not is_instance_valid(point):
		return true
	return float(_point_cooldowns.get(point.get_instance_id(), 0.0)) > TIME_EPSILON


func point_cooldown_left(point: Node3D) -> float:
	if not is_instance_valid(point):
		return 0.0
	return float(_point_cooldowns.get(point.get_instance_id(), 0.0))


## Scans group `grapple_point`, sets the look of every point (#725), and emits
## `Events.grapple_target_changed` whenever the candidate changes.
func refresh_target() -> Node3D:
	_scan_left = PULL_SCAN_INTERVAL_S
	last_scan_los_checks = 0
	var points: Array[Node] = get_tree().get_nodes_in_group(GRAPPLE_GROUP)
	var visible: Dictionary[Node, bool] = {}
	var best: Node3D = null
	if _can_scan():
		best = _scan_points(points, visible)

	for node: Node in points:
		if not is_instance_valid(node):
			continue
		var pt := node as Node3D
		var locked: bool = pt != null and is_point_locked(pt)
		var state: StringName = &"out_of_range"
		if node == best or (node == _flash_point and _flash_left > 0.0):
			state = &"target"
		elif locked:
			state = &"locked"
		elif node == active_point or visible.has(node):
			state = &"in_range"
		_set_point_state(node, state)
		if locked and node.has_method(&"set_drain"):
			node.call(&"set_drain", point_cooldown_left(pt) / maxf(_relock_s(), TIME_EPSILON))

	var prev: Node3D = current_target if is_instance_valid(current_target) else null
	if best != prev or (current_target != null and not is_instance_valid(current_target)):
		current_target = best
		Events.grapple_target_changed.emit(current_target)

	return current_target


## Hooks (enabled, not enemies) within `mult` x the aim cone of the crosshair, at any distance.
func _cone_candidates(mult: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if not is_instance_valid(_camera) or not _camera.is_inside_tree() or not is_inside_tree():
		return found
	var tune := Tune.data
	var origin: Vector3 = _camera.global_position
	var forward: Vector3 = -_camera.global_basis.z.normalized()
	var using_pad: bool = is_instance_valid(_look) and bool(_look.get(&"using_gamepad"))
	var cone: float = deg_to_rad(
			tune.grapple_aim_cone_gamepad_deg if using_pad else tune.grapple_aim_cone_deg) * mult
	var world: World3D = _camera.get_world_3d()
	for node: Node in get_tree().get_nodes_in_group(GRAPPLE_GROUP):
		var pt := node as Node3D
		if pt == null or not is_instance_valid(pt) or not pt.is_inside_tree() or pt == active_point:
			continue
		if pt.get_world_3d() != world:
			continue
		if &"enabled" in pt and not bool(pt.get(&"enabled")):
			continue
		if pt.is_in_group(&"enemies") or pt.get_node_or_null(^"Damageable") != null:
			continue
		var to_point: Vector3 = pt.global_position - origin
		if to_point.length() <= TIME_EPSILON:
			continue
		if forward.angle_to(to_point) <= cone + TIME_EPSILON:
			found.append(pt)
	return found


## Why a press hit nothing: the worst blocker among hooks in the cone (RELOADING > BLOCKED > TOO FAR).
func _diagnose_press() -> Dictionary:
	var tune := Tune.data
	var max_range: float = minf(tune.grapple_range_m, tune.grapple_state_scan_range_m)
	var origin: Vector3 = _camera.global_position
	var best_rank: int = 0
	var reason: StringName = &"none"
	var culprit: Node3D = null
	for pt: Node3D in _cone_candidates(1.0):
		var rank: int = 0
		var r: StringName = &"none"
		var dist: float = origin.distance_to(pt.global_position)
		if is_point_locked(pt) or is_on_global_cooldown():
			rank = 3
			r = &"locked"
		elif dist > max_range or dist < tune.grapple_min_range_m:
			rank = 1
			r = &"too_far"
		elif not _has_line_of_sight(origin, pt):
			rank = 2
			r = &"blocked"
		if rank > best_rank:
			best_rank = rank
			reason = r
			culprit = pt
	return {"reason": reason, "point": culprit}


func _fail_press() -> void:
	if not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return
	var info: Dictionary = _diagnose_press()
	var point: Node3D = info["point"] as Node3D
	if point != null:
		_flash_point = point
		_flash_left = FLASH_TIME_S
		_set_point_state(point, &"target")
	_flick_left = FLICK_TIME_S
	_update_flick()
	_play_clack()
	press_failed.emit(info["reason"] as StringName)


func _play_clack() -> void:
	if _clack_player == null:
		_clack_player = AudioStreamPlayer.new()
		_clack_player.name = "ClackPlayer"
		_clack_player.stream = GrappleSfxSynth.get_clack_stream()
		_clack_player.volume_db = CLACK_DB
		_clack_player.bus = &"sfx" if AudioServer.get_bus_index(&"sfx") >= 0 else &"Master"
		add_child(_clack_player)
	_clack_player.play()


func is_clack_playing() -> bool:
	return _clack_player != null and _clack_player.playing


func is_flicking() -> bool:
	return _flick_left > 0.0


## Visual only: a 3 m rope along the crosshair, retracting toward the hand.
func _update_flick() -> void:
	if _rope == null or not is_instance_valid(_camera) or is_pulling():
		return
	var start: Vector3 = _camera.global_transform * ROPE_HAND_OFFSET
	var forward: Vector3 = -_camera.global_basis.z.normalized()
	var aim_end: Vector3 = _camera.global_position + forward * FLICK_LENGTH_M
	var k: float = clampf(_flick_left / FLICK_TIME_S, 0.0, 1.0)
	_place_rope(start, start.lerp(aim_end, k))


func _set_point_state(node: Node, state: StringName) -> void:
	if node.has_method(&"set_state"):
		node.call(&"set_state", state)
	elif node.has_method(&"set_highlighted"):
		node.call(&"set_highlighted", state == &"target")


## Starts a grapple pull toward the current candidate (refreshing if needed).
func try_grapple() -> bool:
	if is_pulling() or not _can_target():
		return false
	var target: Node3D = refresh_target()
	if target == null:
		return false
	_start_pull(target)
	return true


## Early `jump` release (D-002): allowed after `grapple_early_release_min_s`, keeps pull velocity + upward boost.
func release_early() -> bool:
	if not is_pulling():
		return false
	var tune := Tune.data
	if _pull_elapsed < tune.grapple_early_release_min_s - TIME_EPSILON:
		return false
	var u: float = clampf(_pull_elapsed / maxf(_pull_duration, TIME_EPSILON), 0.0, 1.0)
	var cur_vel: Vector3 = _sample_arc_velocity(u)
	var release_vel: Vector3 = cur_vel + Vector3.UP * tune.grapple_early_release_lift_mps
	var point: Node3D = active_point
	active_point = null
	_jump_buffered = false
	_clear_queue()
	last_arrival_velocity = cur_vel
	last_exit_velocity = release_vel
	_start_cooldowns(point)
	_player.motion_locked = false
	_player.launch(release_vel, &"grapple")
	_apply_held_blast()
	_hide_rope()
	Events.grapple_ended.emit()
	refresh_target()
	return true


## Cuts the rope immediately without overwriting player velocity (e.g. when Rage dash starts).
func cut_rope() -> void:
	if not is_pulling():
		return
	var point: Node3D = active_point
	active_point = null
	_jump_buffered = false
	_clear_queue()
	_start_cooldowns(point)
	if is_instance_valid(_player):
		_player.motion_locked = false
		_apply_held_blast()
	_hide_rope()
	Events.grapple_ended.emit()
	refresh_target()


## Resets pull state, cooldowns, highlights and FOV (called on player death/respawn).
func reset() -> void:
	var was_pulling: bool = is_pulling()
	active_point = null
	_jump_buffered = false
	_clear_queue()
	_global_cooldown_left = 0.0
	_point_cooldowns.clear()
	_buffer_left = 0.0
	_obstructed_ticks = 0
	_hide_rope()
	if _fov_offset_deg > 0.0 and is_instance_valid(_camera):
		_camera.fov = Tune.data.player_fov_deg
		_fov_offset_deg = 0.0
	if was_pulling:
		if is_instance_valid(_player):
			_player.motion_locked = false
		Events.grapple_ended.emit()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(GRAPPLE_GROUP):
			if is_instance_valid(node):
				_set_point_state(node, &"in_range")
	if current_target != null:
		current_target = null
		Events.grapple_target_changed.emit(null)


func _can_target() -> bool:
	return not is_pulling() and _can_scan()


## Scanning is allowed during a pull too (the next hook lights up); starting a pull is not.
func _can_scan() -> bool:
	return ToolUnlocks.allows(self, &"grapple") \
			and is_instance_valid(_player) and _player.input_enabled \
			and is_instance_valid(_camera) and _camera.is_inside_tree() \
			and not is_on_global_cooldown()


## Fills `visible` with every hook in range and sight and returns the one to target.
## Rays go to the hooks nearest the crosshair first; the rest of a crowded scan, and hooks past
## the range, count as out of range without one.
func _scan_points(points: Array[Node], visible: Dictionary[Node, bool]) -> Node3D:
	var tune := Tune.data
	var origin: Vector3 = _camera.global_position
	var forward: Vector3 = -_camera.global_basis.z.normalized()
	var using_pad: bool = is_instance_valid(_look) and bool(_look.get(&"using_gamepad"))
	var cone_deg: float = tune.grapple_aim_cone_gamepad_deg if using_pad else tune.grapple_aim_cone_deg
	var max_angle: float = deg_to_rad(cone_deg)
	var max_range: float = minf(tune.grapple_range_m, tune.grapple_state_scan_range_m)
	var min_range: float = tune.grapple_min_range_m
	var world: World3D = _camera.get_world_3d()

	var nearby: Array[Dictionary] = []
	for node: Node in points:
		var pt := node as Node3D
		if pt == null or not is_instance_valid(pt) or not pt.is_inside_tree():
			continue
		if pt.get_world_3d() != world:
			continue
		if pt == active_point:
			continue
		if &"enabled" in pt and not bool(pt.get(&"enabled")):
			continue
		if pt.is_in_group(&"enemies") or pt.get_node_or_null(^"Damageable") != null:
			continue
		if is_point_locked(pt):
			continue

		var to_point: Vector3 = pt.global_position - origin
		var dist: float = to_point.length()
		if dist > max_range or dist <= TIME_EPSILON:
			continue
		nearby.append({"point": pt, "dist": dist, "angle": forward.angle_to(to_point / dist)})

	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["angle"] == b["angle"]:
			return a["dist"] < b["dist"]
		return a["angle"] < b["angle"])

	var best: Node3D = null
	var best_angle: float = INF
	var best_dist: float = INF
	for entry: Dictionary in nearby:
		if last_scan_los_checks >= tune.grapple_los_checks_max:
			break
		var pt: Node3D = entry["point"]
		last_scan_los_checks += 1
		if not _has_line_of_sight(origin, pt):
			continue
		visible[pt] = true

		var dist: float = entry["dist"]
		var angle: float = entry["angle"]
		if dist < min_range or angle > max_angle + TIME_EPSILON:
			continue
		if angle > best_angle + TIME_EPSILON:
			continue
		if absf(angle - best_angle) <= TIME_EPSILON and dist >= best_dist:
			continue
		best = pt
		best_angle = angle
		best_dist = dist

	return best


func _has_line_of_sight(origin: Vector3, point: Node3D) -> bool:
	var target_pos: Vector3 = point.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, target_pos)
	query.collide_with_areas = false
	var skipped: Array[RID] = [_player.get_rid()]
	var space: PhysicsDirectSpaceState3D = _camera.get_world_3d().direct_space_state
	while true:
		query.exclude = skipped
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return true
		var collider: Node = hit["collider"] as Node
		if collider == point or (collider != null and point.is_ancestor_of(collider)):
			skipped.append(hit["rid"])
			continue
		var hit_pos: Vector3 = hit["position"] as Vector3
		return hit_pos.distance_to(target_pos) <= LOS_END_MARGIN_M
	return true


func _start_pull(point: Node3D) -> void:
	var tune := Tune.data
	active_point = point
	_pull_start_pos = _player.global_position
	_pull_target_pos = point.global_position
	var dist: float = _pull_start_pos.distance_to(_pull_target_pos)
	var ref_dist: float = maxf(tune.grapple_ref_distance_m, 0.01)
	_pull_duration = clampf(
			tune.grapple_pull_time_s * (dist / ref_dist),
			tune.grapple_min_pull_time_s,
			tune.grapple_max_pull_time_s)
	var arc_scale: float = clampf(
			dist / maxf(tune.grapple_arc_height_ref_distance_m, 0.01), 0.0, 1.0)
	_pull_arc_height = tune.grapple_arc_height_m * arc_scale
	_pull_elapsed = 0.0
	_obstructed_ticks = 0
	_scan_left = 0.0 # look for the next hook on the first pull tick

	for node: Node in get_tree().get_nodes_in_group(GRAPPLE_GROUP):
		if is_instance_valid(node) and node.has_method(&"set_highlighted"):
			node.call(&"set_highlighted", false)
	if current_target != null:
		current_target = null
		Events.grapple_target_changed.emit(null)

	_player.motion_locked = true
	_rearm_dash()
	_update_rope()
	Events.grapple_started.emit(point)


func _step_pull(delta: float) -> void:
	if not is_instance_valid(active_point) or not is_instance_valid(_player) or not _player.input_enabled:
		cut_rope()
		return

	if Input.is_action_just_pressed(&"jump"):
		_jump_buffered = true
	if _jump_buffered and release_early(): # refused until `grapple_early_release_min_s`
		return

	_pull_target_pos = active_point.global_position
	_pull_elapsed += delta
	var u: float = clampf(_pull_elapsed / maxf(_pull_duration, TIME_EPSILON), 0.0, 1.0)
	var desired_pos: Vector3 = _sample_arc(u)
	var prev_pos: Vector3 = _player.global_position
	var intended_move: Vector3 = desired_pos - prev_pos

	_player.velocity = intended_move / maxf(delta, TIME_EPSILON)
	var saved_snap: float = _player.floor_snap_length
	_player.floor_snap_length = 0.0
	_player.move_and_slide()
	_player.floor_snap_length = saved_snap

	var intended_len: float = intended_move.length()
	var actual_move: Vector3 = _player.global_position - prev_pos
	if intended_len > 0.02 and actual_move.length() < intended_len * OBSTRUCT_PROGRESS_RATIO:
		_obstructed_ticks += 1
		if _obstructed_ticks >= OBSTRUCT_TICKS:
			_finish_snagged(u, _player.velocity)
			return
	else:
		_obstructed_ticks = 0

	if u >= 1.0 - TIME_EPSILON:
		if _player.global_position.distance_to(desired_pos) > ARRIVAL_SHORT_M:
			_finish_snagged(u, _player.velocity)
		else:
			_finish_pull(_sample_arc_velocity(1.0), false)


## A blocked pull: late enough in it, climb over the lip and arrive normally; otherwise stop with
## no hop. Neither locks the hook, so a snag can be retried at once (#728).
func _finish_snagged(u: float, blocked_vel: Vector3) -> void:
	if u >= Tune.data.grapple_mantle_min_progress - TIME_EPSILON and _try_mantle():
		_finish_pull(_sample_arc_velocity(1.0), false, false)
	else:
		_finish_pull(blocked_vel, true, false)


## Moves the player up (as little as possible) and forward onto a ledge, if the capsule fits.
func _try_mantle() -> bool:
	var tune := Tune.data
	var dir: Vector3 = _pull_target_pos - _pull_start_pos
	dir.y = 0.0
	if dir.length() <= TIME_EPSILON:
		return false
	var forward: Vector3 = dir.normalized() * tune.grapple_mantle_forward_m
	var max_up: float = tune.grapple_mantle_max_up_m
	var start: Transform3D = _player.global_transform
	for i: int in range(1, ceili(max_up / MANTLE_STEP_M - TIME_EPSILON) + 1):
		var up: float = minf(i * MANTLE_STEP_M, max_up)
		if _player.test_move(start, Vector3.UP * up):
			return false # a ceiling: higher steps are blocked too
		var raised: Transform3D = start.translated(Vector3.UP * up)
		if not _player.test_move(raised, forward):
			_player.global_position = raised.origin + forward
			return true
	return false


func _finish_pull(arrival_vel: Vector3, obstructed: bool, lock_point: bool = true) -> void:
	var tune := Tune.data
	var point: Node3D = active_point
	active_point = null
	_jump_buffered = false
	last_arrival_velocity = arrival_vel
	var queued: Node3D = queued_point
	_clear_queue()

	var exit_vel: Vector3 = arrival_vel * tune.grapple_exit_speed_scale
	var flat := Vector2(exit_vel.x, exit_vel.z)
	if not obstructed and flat.length() >= EXIT_FLOOR_MIN_DIR_MPS \
			and flat.length() < tune.grapple_exit_speed_min_mps:
		flat = flat.normalized() * tune.grapple_exit_speed_min_mps
		exit_vel = Vector3(flat.x, exit_vel.y, flat.y)
	if not obstructed and tune.grapple_exit_hop_mps > 0.0:
		exit_vel.y = maxf(exit_vel.y, tune.grapple_exit_hop_mps)
	last_exit_velocity = exit_vel

	if lock_point:
		_start_cooldowns(point)
	_player.motion_locked = false
	_player.launch(exit_vel, &"grapple")
	_hide_rope()
	Events.grapple_ended.emit()
	# a press held during the pull starts the next one on arrival (not after a blocked pull)
	if queued != null and not obstructed and _queued_still_valid(queued):
		_start_pull(queued)
		return
	_apply_held_blast()
	refresh_target()


## A press during a pull with a highlighted next hook holds it until arrival (queue, not redirect).
func _try_queue() -> void:
	var next: Node3D = current_target if is_instance_valid(current_target) else null
	if next == null or next == active_point:
		return
	if next == _queued_point:
		return
	_clear_queue()
	_queued_point = next
	if next.has_method(&"set_queued"):
		next.call(&"set_queued", true)
	_buffer_left = 0.0


func _clear_queue() -> void:
	if is_instance_valid(_queued_point) and _queued_point.has_method(&"set_queued"):
		_queued_point.call(&"set_queued", false)
	_queued_point = null


func _drop_queue_if_dead() -> void:
	if _queued_point == null:
		return
	if not is_instance_valid(_queued_point) or not _queued_point.is_inside_tree() \
			or (&"enabled" in _queued_point and not bool(_queued_point.get(&"enabled"))):
		_clear_queue()


## At arrival: still enabled, unlocked, in range and in line of sight (aim cone not required).
func _queued_still_valid(point: Node3D) -> bool:
	if not is_instance_valid(point) or not point.is_inside_tree():
		return false
	if &"enabled" in point and not bool(point.get(&"enabled")):
		return false
	if not _can_scan() or is_point_locked(point):
		return false
	var origin: Vector3 = _camera.global_position
	var dist: float = origin.distance_to(point.global_position)
	var tune := Tune.data
	if dist < tune.grapple_min_range_m or dist > tune.grapple_range_m or dist <= TIME_EPSILON:
		return false
	return _has_line_of_sight(origin, point)


func _sample_arc(u: float) -> Vector3:
	var m1: float = clampf(Tune.data.grapple_arrival_speed_ratio, 0.1, 1.5)
	var k: float = m1 - 1.0
	var s: float = k * u * u * u - k * u * u + u
	var arc: float = ARC_NORM * u * (1.0 - u) * (1.0 - u) * _pull_arc_height
	return _pull_start_pos + (_pull_target_pos - _pull_start_pos) * s + Vector3.UP * arc


func _sample_arc_velocity(u: float) -> Vector3:
	var m1: float = clampf(Tune.data.grapple_arrival_speed_ratio, 0.1, 1.5)
	var k: float = m1 - 1.0
	var ds_du: float = 3.0 * k * u * u - 2.0 * k * u + 1.0
	var darc_du: float = ARC_NORM * (1.0 - u) * (1.0 - 3.0 * u) * _pull_arc_height
	var inv_t: float = 1.0 / maxf(_pull_duration, TIME_EPSILON)
	return ((_pull_target_pos - _pull_start_pos) * ds_du + Vector3.UP * darc_du) * inv_t


func _start_cooldowns(point: Node3D) -> void:
	var tune := Tune.data
	_global_cooldown_left = maxf(tune.grapple_cooldown_s, 0.0)
	var relock_s: float = _relock_s()
	if is_instance_valid(point) and relock_s > 0.0:
		_point_cooldowns[point.get_instance_id()] = relock_s


## How long a used hook stays locked: 2 s, or 0.8 s with Quick Winch. Also the lock ring's full
## length, so a just-used hook always shows a full ring (#1598).
func _relock_s() -> float:
	var tune := Tune.data
	var relock_s: float = tune.grapple_same_point_cooldown_s
	if Skills.owns(&"quick_winch"):  # D-005 A §3, asked at the moment the point locks
		relock_s = minf(relock_s, tune.skill_quick_winch_relock_s)
	return relock_s


func _tick_cooldowns(delta: float) -> void:
	if _global_cooldown_left > 0.0:
		_global_cooldown_left -= delta
		if _global_cooldown_left <= TIME_EPSILON:
			_global_cooldown_left = 0.0
	if _point_cooldowns.is_empty():
		return
	var expired: Array[int] = []
	for id: int in _point_cooldowns.keys():
		var left: float = _point_cooldowns[id] - delta
		if left <= TIME_EPSILON:
			expired.append(id)
		else:
			_point_cooldowns[id] = left
	for id: int in expired:
		_point_cooldowns.erase(id)


## A satchel that went off under the player mid-pull launches them now (#1826).
func _apply_held_blast() -> void:
	var satchel: Node = get_parent().get_node_or_null(^"Satchel")
	if satchel != null:
		satchel.call(&"apply_held_blast")


## D-002: mid-air grapple re-arms the Rage dash; a running dash lets go of the player.
func _rearm_dash() -> void:
	var abilities: Node = get_parent()
	if abilities == null:
		return
	var dash: Node = abilities.get_node_or_null(^"RageDash")
	if dash == null:
		return
	dash.call(&"interrupt")
	dash.call(&"rearm")


func _update_fov(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	if get_tree().has_group(&"grapple_fx"):
		return # GrappleFx owns the FOV kick (#702); writing it here too kicked twice
	var tune := Tune.data
	var target_offset: float = tune.grapple_fov_kick_deg if is_pulling() else 0.0
	if is_equal_approx(_fov_offset_deg, target_offset):
		return
	var rate: float = tune.grapple_fov_kick_deg / maxf(tune.grapple_fov_recover_s, 0.02)
	if is_pulling():
		rate *= 3.0
	_fov_offset_deg = move_toward(_fov_offset_deg, target_offset, maxf(rate, 1.0) * delta)
	_camera.fov = tune.player_fov_deg + _fov_offset_deg


func _build_rope() -> void:
	var outline := StandardMaterial3D.new()
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.albedo_color = INK_COLOR
	outline.grow = true
	outline.grow_amount = ROPE_OUTLINE_GROW

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = ROPE_COLOR
	mat.emission_enabled = true
	mat.emission = ROPE_COLOR
	mat.emission_energy_multiplier = 1.6
	mat.next_pass = outline

	var cyl := CylinderMesh.new()
	cyl.top_radius = ROPE_RADIUS_M
	cyl.bottom_radius = ROPE_RADIUS_M
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	cyl.material = mat

	_rope = MeshInstance3D.new()
	_rope.name = "GrappleRope"
	_rope.mesh = cyl
	_rope.top_level = true
	_rope.visible = false
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rope)


func _update_rope() -> void:
	if _rope == null or not is_instance_valid(_camera) or not is_instance_valid(active_point):
		return
	_place_rope(_camera.global_transform * ROPE_HAND_OFFSET, active_point.global_position)


func _place_rope(start: Vector3, end: Vector3) -> void:
	var delta_vec: Vector3 = end - start
	var length: float = delta_vec.length()
	if length < 0.05:
		_rope.visible = false
		return
	var up_dir: Vector3 = delta_vec / length
	var ref: Vector3 = Vector3.RIGHT if absf(up_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var right_dir: Vector3 = up_dir.cross(ref).normalized()
	var fwd_dir: Vector3 = right_dir.cross(up_dir).normalized()
	_rope.global_transform = Transform3D(
			Basis(right_dir, up_dir * length, fwd_dir),
			(start + end) * 0.5)
	_rope.visible = true


func _hide_rope() -> void:
	_flick_left = 0.0
	if _rope != null:
		_rope.visible = false
