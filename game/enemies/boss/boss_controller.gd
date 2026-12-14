class_name BossController
extends Node3D
## The brain of the D-004 final boss, the Heart of the Wreck (contract `boss`, #553).
## Phases: 0 intro, 1 Strip (4 arm joints), window, 2 Climb (3 valves), window, 3 Cut (4 cable
## anchors, then the iris opens for `boss_iris_open_s`), 4 defeated. One arm attacks at a time in
## Phase 1 (a second joins after `boss_second_arm_after_s`). A death in Phase 2 or 3 resumes at the
## start of that phase. All time runs through `advance(delta)`, so tests step it by hand
## (`auto_advance = false`); in the game `_process` calls it.

const WEAKPOINTS_PER_PHASE: Array[int] = [4, 3, 4]
const ARM_KINDS: Array[StringName] = [&"slam", &"sweep", &"jab"]
## Balance targets for the phase lengths, seconds from the phase start to its last weakpoint (D-004).
const PHASE_TARGETS_S: Array[float] = [80.0, 90.0, 70.0]
## Where the cables meet the core: the reactor-heart shell's centre, metres above the Core's `Body`
## origin (#850 model). Was the tuning field `boss_core_body_center_y_m`, deleted as unread in #1220.
const CABLE_ATTACH_Y_M := 4.8
const WeakMarks := preload("res://enemies/boss/boss_weak_marks.gd")

## Tests turn this off and call `advance()` themselves.
@export var auto_advance: bool = true

var arms: Array[BossArm] = []
var cables: Array[BossCable] = []
var core: BossCore

var _phase: int = 0
## While a damage window runs: the phase it leads to. 0 otherwise.
var _next_phase: int = 0
var _window_left: float = 0.0
## Weakpoints left per phase, index = phase - 1.
var _remaining: Array[int] = [4, 3, 4]
## Start of the latest Phase 2 or 3 reached; a restart resumes there. 0 = none yet.
var _checkpoint: int = 0
var _iris_stage: bool = false
var _phase_time: float = 0.0
var _arm_gap_left: float = 0.0
var _arm_cursor: int = 0
var _kind_cursor: int = 0
var _core_gap_left: float = 0.0
var _core_cursor: int = 0
var _swing_gap_left: float = 0.0
var _held: Array[Node3D] = []

## One entry per finished phase: {phase, seconds, target} (balance pass; also printed).
var phase_log: Array[Dictionary] = []
var _token_pool: AttackTokenPool
var _player: Node3D


func _ready() -> void:
	for i: int in 4:
		var arm := get_node("Arm%d" % i) as BossArm
		arm.part_id = StringName("arm_%d" % i)
		# arms reach toward the core (their local -Z), whatever the heart is rotated to
		arm.look_at(core_target_for(arm), Vector3.UP)
		arm.destroyed.connect(_on_weakpoint_destroyed.bind(arm.part_id, 1))
		arms.append(arm)
		var cable := get_node("Cable%d" % i) as BossCable
		cable.part_id = StringName("anchor_%d" % i)
		cable.cut.connect(_on_cable_cut.bind(i))
		cable.set_weakpoint_enabled(false) # dark until Phase 3: amber means "shoot this"
		cable.set_core_point(to_global(Vector3(0.0, 3.0, 0.0)))
		cables.append(cable)
	core = get_node("Core") as BossCore
	# the cables hang from the core's centre, wherever the core has glided to
	var attach := Marker3D.new()
	attach.name = "CableAttach"
	attach.position = Vector3(0.0, CABLE_ATTACH_Y_M, 0.0)
	core.get_node("Body").add_child(attach)
	for cable: BossCable in cables:
		cable.core_target = attach
		cable.set_core_point(attach.global_position)
	core.valve_destroyed.connect(_on_valve_destroyed)
	core.iris_killed.connect(_on_iris_killed)
	core.swing_ended.connect(_on_swing_ended)
	Events.restart_requested.connect(_on_restart_requested)
	var marks: Node3D = WeakMarks.new()
	marks.name = "WeakMarks"
	add_child(marks)


## The player the fight is aimed at, or null before it begins.
func target_player() -> Node3D:
	return _player if is_instance_valid(_player) else null


## The point an arm faces: the heart's axis at the arm's own height.
func core_target_for(arm: Node3D) -> Vector3:
	return to_global(Vector3(0.0, arm.position.y, 0.0))


func _exit_tree() -> void:
	release_all_tokens()
	if Events.restart_requested.is_connected(_on_restart_requested):
		Events.restart_requested.disconnect(_on_restart_requested)


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


## 0 intro, 1 Strip, 2 Climb, 3 Cut, 4 defeated. During a damage window it is still the phase just finished.
func current_phase() -> int:
	return _phase


## Seats the parts in the stage (call before the heart enters the tree): arms in the wall sockets,
## cables under the ring anchors, the core on the plinth. `anchor_xform` is the world transform the
## heart will have; `floor_y` the stage floor's world height.
func mount(sockets: Array[Marker3D], ring_anchors: Array[Marker3D], anchor_xform: Transform3D,
		floor_y: float) -> void:
	var inverse: Transform3D = anchor_xform.affine_inverse()
	for i: int in mini(sockets.size(), 4):
		(get_node("Arm%d" % i) as Node3D).transform = inverse * sockets[i].global_transform
	for i: int in mini(ring_anchors.size(), 4):
		var a: Vector3 = ring_anchors[i].global_position
		(get_node("Cable%d" % i) as Node3D).transform = Transform3D(Basis.IDENTITY,
				inverse * Vector3(a.x, floor_y, a.z))
	(get_node("Core") as Node3D).transform = Transform3D.IDENTITY


## Called by the stage when the player drops in: announces the fight and starts Phase 1.
func begin(player: Node3D = null) -> void:
	if _phase != 0:
		return
	_acquire_target(player)
	Events.boss_started.emit(WEAKPOINTS_PER_PHASE.duplicate())
	start_phase(1)


## Debug and checkpoint resume: jumps to the start of phase `n` (1 to 4) with that phase's
## weakpoints at full health and the earlier phases' parts gone.
func start_phase(n: int) -> void:
	n = clampi(n, 1, 4)
	_next_phase = 0
	_window_left = 0.0
	_iris_stage = false
	release_all_tokens()
	for i: int in 3:
		if i + 1 >= n:
			_remaining[i] = WEAKPOINTS_PER_PHASE[i]
	_reset_parts_for(n)
	_enter_phase(n)


func checkpoint_phase() -> int:
	return _checkpoint


func is_in_window() -> bool:
	return _next_phase != 0


func window_left() -> float:
	return _window_left


## Weakpoints still to destroy in `phase` (1 to 3).
func remaining_in_phase(phase: int) -> int:
	return _remaining[clampi(phase, 1, 3) - 1]


func is_iris_stage() -> bool:
	return _iris_stage


## Number of arms mid-attack right now.
func arms_attacking() -> int:
	var count: int = 0
	for arm: BossArm in arms:
		if arm.is_attacking():
			count += 1
	return count


func advance(delta: float) -> void:
	# before the early return: a driven cable no longer steps itself, and one still falling when
	# the boss dies must land (#1819)
	for cable: BossCable in cables:
		cable.advance(delta)
	if _phase == 0 or _phase == 4:
		return
	for arm: BossArm in arms:
		arm.advance(delta)
	core.advance(delta)
	_sync_tokens()
	if _window_left > 0.0:
		_window_left -= delta
		if _window_left <= 0.0:
			_end_window()
		return
	_phase_time += delta
	match _phase:
		1:
			_update_arms(delta)
		2:
			_update_core(delta)
		3:
			if _iris_stage:
				if not core.is_iris_open():
					core.open_iris(Tune.data.boss_iris_open_s) # missed it: it opens again
			else:
				_update_swing(delta)
				_update_core(delta)


# --- phases --------------------------------------------------------------------------------

func _enter_phase(n: int) -> void:
	release_all_tokens()
	_phase = n
	_phase_time = 0.0
	_arm_gap_left = 1.0
	_core_gap_left = Tune.data.boss_core_attack_gap_s
	_swing_gap_left = Tune.data.boss_swing_first_s
	if n == 2 or n == 3:
		_checkpoint = n
	_enable_weakpoints(n)
	if n == 3:
		_retire_brutes()
	Events.boss_phase_changed.emit(n)
	_call_stage(n)
	if n == 4:
		Events.boss_defeated.emit()


## Brings every part into the state phase `n` expects, for a fresh start (debug or checkpoint).
## Weakpoints of later phases start dark and unshootable: `_enable_weakpoints` opens them in their
## phase or the window before it, so none can be destroyed early and soft-lock the fight (#1568).
func _reset_parts_for(n: int) -> void:
	if n >= 2:
		for arm: BossArm in arms:
			arm.retire()
	if n == 2 or n == 3:
		core.reset() # valves come back disabled
		for cable: BossCable in cables:
			cable.reset()
	if n == 1:
		core.set_valves_enabled(false)
	if n <= 2:
		for cable: BossCable in cables:
			cable.set_weakpoint_enabled(false)
	if n == 3:
		core.retire_valves()
	if n == 4:
		core.retire_valves()
		for cable: BossCable in cables:
			cable.retire()


## Makes the weakpoints of phase `n` shootable and arms/cables behave for it.
func _enable_weakpoints(n: int) -> void:
	match n:
		1:
			for arm: BossArm in arms:
				arm.set_active(true)
				arm.set_weakpoint_enabled(true)
		2:
			core.drop_petals()
			core.set_valves_enabled(true)
		3:
			core.set_hang_height(_hang_for_cuts())
			for cable: BossCable in cables:
				cable.set_weakpoint_enabled(true)


func _hang_for_cuts() -> float:
	return 8.0 - 1.5 * float(4 - _remaining[2])


func _begin_window(next: int) -> void:
	release_all_tokens()
	_next_phase = next
	_window_left = Tune.data.boss_window_s
	for arm: BossArm in arms:
		arm.set_active(false)
	core.cancel_wind_up()
	Events.boss_window.emit(_window_left)
	# the next phase's weakpoints glow during the window: free damage, and Rage
	_enable_weakpoints(next)


func _end_window() -> void:
	var next: int = _next_phase
	_next_phase = 0
	_window_left = 0.0
	_enter_phase(next)
	if next <= 3 and _remaining[next - 1] <= 0:
		_phase_cleared(next) # everything was already shot during the window


func _log_phase(phase: int) -> void:
	var target: float = PHASE_TARGETS_S[phase - 1]
	phase_log.append({"phase": phase, "seconds": _phase_time, "target": target})
	print("[boss-timing] phase %d: %.1f s (target %.0f s)" % [phase, _phase_time, target])


func _phase_cleared(phase: int) -> void:
	if phase == _phase and _next_phase == 0:
		if phase <= 2:
			_log_phase(phase)
		match phase:
			1, 2:
				_begin_window(phase + 1)
			3:
				_iris_stage = true
				core.cancel_wind_up()
				core.set_hang_height(0.0)
				core.open_iris(Tune.data.boss_iris_open_s)
	# a phase cleared during its lead-in window waits for `_end_window()`


## The Phase 2 Brute leaves with the Phase 2 slag: Phase 3 sends its own Brute late, and the design
## never has two on the floor at once (#1255).
func _retire_brutes() -> void:
	if not is_inside_tree():
		return
	for brute: Node in get_tree().get_nodes_in_group(&"brute"):
		brute.queue_free()


func _call_stage(n: int) -> void:
	if not is_inside_tree():
		return
	var stage: Node = get_tree().get_first_node_in_group(&"boss_stage")
	if stage != null and stage.has_method(&"start_phase"):
		stage.call(&"start_phase", n)


# --- weakpoints ----------------------------------------------------------------------------

func _on_weakpoint_destroyed(part_id: StringName, phase: int) -> void:
	# only the live phase, or the one a window leads into, counts
	var live: bool = phase == _phase and _next_phase == 0
	if not live and phase != _next_phase:
		return
	_remaining[phase - 1] = maxi(_remaining[phase - 1] - 1, 0)
	Events.boss_weakpoint_destroyed.emit(part_id, _remaining[phase - 1])
	if _remaining[phase - 1] == 0:
		_phase_cleared(phase)


func _on_valve_destroyed(index: int) -> void:
	_on_weakpoint_destroyed(StringName("valve_%d" % index), 2)


func _on_cable_cut(index: int) -> void:
	_on_weakpoint_destroyed(StringName("anchor_%d" % index), 3)
	# the 4th cut starts the iris stage, which has already set the core down on the plinth (#1577)
	if _phase == 3 and not _iris_stage:
		core.set_hang_height(_hang_for_cuts())
	core.stagger(cables[index].get_cut_stagger_s())


func _on_iris_killed() -> void:
	if _phase != 3 or not _iris_stage:
		return
	Events.boss_weakpoint_destroyed.emit(&"iris", 0)
	_log_phase(3)
	start_phase(4)


func _on_restart_requested() -> void:
	# a Phase 1 restart swaps in a fresh heart while this signal is still being emitted
	if not is_inside_tree() or _phase == 0 or _phase == 4:
		return
	# Phase 1 has the normal arena restart; only 2 and 3 have a checkpoint
	if _checkpoint < 2:
		_reset_to_intro()
		return
	var stage: Node = get_tree().get_first_node_in_group(&"boss_stage")
	if stage != null and stage.has_method(&"begin_alive_restart"):
		stage.call(&"begin_alive_restart") # keep the checkpoint's loadout, not the current one
	start_phase(_checkpoint)


## Undoes a Phase 1 fight so `begin()` can start it again.
func _reset_to_intro() -> void:
	_phase = 0
	_next_phase = 0
	_window_left = 0.0
	_checkpoint = 0
	_iris_stage = false
	_remaining = WEAKPOINTS_PER_PHASE.duplicate()
	_phase_time = 0.0
	_arm_gap_left = 0.0
	_arm_cursor = 0
	_kind_cursor = 0
	_core_gap_left = 0.0
	_core_cursor = 0
	_swing_gap_left = 0.0
	for arm: BossArm in arms:
		arm.revive()
	core.reset()
	core.set_hang_height(0.0)
	for cable: BossCable in cables:
		cable.reset()
	_retire_brutes()


# --- attacks -------------------------------------------------------------------------------

## Phase 1: one arm at a time (two after `boss_second_arm_after_s`), round robin over living arms.
## Each attack needs a MELEE token from the shared pool; a refused arm hands the turn to the next one.
func _update_arms(delta: float) -> void:
	var allowed: int = 2 if _phase_time >= Tune.data.boss_second_arm_after_s else 1
	if arms_attacking() >= allowed:
		return
	_arm_gap_left -= delta
	if _arm_gap_left > 0.0:
		return
	for step: int in 4:
		var arm: BossArm = arms[(_arm_cursor + step) % 4]
		if arm.is_destroyed() or arm.is_attacking():
			continue
		if not _take_token(arm, AttackTokenPool.AttackKind.MELEE):
			continue
		var kind: StringName = ARM_KINDS[_kind_cursor % ARM_KINDS.size()]
		if not arm.attack(kind):
			_release_token(arm)
			continue
		_arm_cursor = (_arm_cursor + step + 1) % 4
		_kind_cursor += 1
		_arm_gap_left = Tune.data.boss_arm_gap_s
		return


## Phase 2: plasma bolts. Phase 3: furnace breath, then a cable lash, alternating.
## Bolt and breath take the RANGED token, a lash a MELEE one; when refused the core tries again next frame.
func _update_core(delta: float) -> void:
	if core.is_attacking():
		return
	_core_gap_left -= delta
	if _core_gap_left > 0.0:
		return
	if _phase == 2:
		if _take_token(core, AttackTokenPool.AttackKind.RANGED):
			_core_gap_left = Tune.data.boss_core_attack_gap_s
			if not core.attack(&"plasma"):
				_release_token(core)
		return
	if (_core_cursor + 1) % 2 == 1:
		if _take_token(core, AttackTokenPool.AttackKind.RANGED):
			_core_cursor += 1
			_core_gap_left = Tune.data.boss_core_attack_gap_s
			if not core.attack(&"breath"):
				_release_token(core)
		return
	for cable: BossCable in cables:
		if cable.is_cut() or cable.is_lashing():
			continue
		if _take_token(cable, AttackTokenPool.AttackKind.MELEE):
			_core_cursor += 1
			_core_gap_left = Tune.data.boss_core_attack_gap_s
			cable.lash()
			return


# --- pendulum swing (Phase 3) ---------------------------------------------------------------

## Waits for the core and the cables to be free, then tells and swings toward the player's side. The
## cables on that side go taut and groan for `boss_cable_groan_s` before the core moves.
func _update_swing(delta: float) -> void:
	if core.is_swinging():
		return
	_swing_gap_left -= delta
	if _swing_gap_left > 0.0 or core.is_attacking() or _any_cable_lashing():
		return
	var direction: Vector3 = _swing_side()
	if direction == Vector3.ZERO or not _take_token(core, AttackTokenPool.AttackKind.RANGED):
		return
	var cuts: int = WEAKPOINTS_PER_PHASE[2] - _remaining[2]
	var arcs: Array[float] = Tune.data.boss_swing_arc_m
	if not core.swing(direction, arcs[clampi(cuts, 0, arcs.size() - 1)],
			Tune.data.boss_cable_groan_s, cables[0].global_position.y):
		_release_token(core)
		return
	for cable: BossCable in cables:
		if not cable.is_cut() and _toward(cable).dot(direction) > 0.5:
			cable.set_taut(true)


## The side the core swings to: halfway between two neighbouring live cables (they both groan), or
## straight at a lone one; whichever is nearest the player. ZERO when no cable is left.
func _swing_side() -> Vector3:
	var live: Array[Vector3] = []
	for cable: BossCable in cables:
		if not cable.is_cut():
			live.append(_toward(cable))
	var sides: Array[Vector3] = []
	for i: int in live.size():
		for j: int in range(i + 1, live.size()):
			if absf(live[i].dot(live[j])) < 0.5:
				sides.append((live[i] + live[j]).normalized())
	if sides.is_empty():
		sides = live
	if sides.is_empty():
		return Vector3.ZERO
	var wanted := Vector3.FORWARD
	if is_instance_valid(_player):
		wanted = _player.global_position - global_position
		wanted.y = 0.0
		wanted = wanted.normalized()
	var best: Vector3 = sides[0]
	for side: Vector3 in sides:
		if side.dot(wanted) > best.dot(wanted):
			best = side
	return best


func _toward(cable: BossCable) -> Vector3:
	var to: Vector3 = cable.global_position - global_position
	to.y = 0.0
	return to.normalized()


func _any_cable_lashing() -> bool:
	for cable: BossCable in cables:
		if cable.is_lashing():
			return true
	return false


func _on_swing_ended() -> void:
	_swing_gap_left = Tune.data.boss_swing_gap_s
	for cable: BossCable in cables:
		cable.set_taut(false)


# --- shared attack tokens ------------------------------------------------------------------

## The arena's pool. Inside the boss stage one is made (under the stage, so it goes with it) when the
## fodder has not made it yet; a bare heart in a test has none and attacks freely.
func _pool() -> AttackTokenPool:
	if _token_pool != null and is_instance_valid(_token_pool):
		return _token_pool
	if not is_inside_tree():
		return null
	var found: Node = get_tree().get_first_node_in_group(AttackTokenPool.POOL_GROUP)
	if found is AttackTokenPool:
		_token_pool = found as AttackTokenPool
		return _token_pool
	var stage: Node = get_tree().get_first_node_in_group(&"boss_stage")
	if stage == null:
		return null
	_token_pool = AttackTokenPool.new()
	_token_pool.name = "AttackTokenPool"
	stage.add_child(_token_pool)
	return _token_pool


## Asks the shared pool (the same one the fodder uses) for a token before a boss attack starts.
## A refused attack does not start. `_sync_tokens` lets the token go as soon as the attacker is idle.
func _take_token(part: Node3D, kind: AttackTokenPool.AttackKind) -> bool:
	var pool: AttackTokenPool = _pool()
	if pool == null:
		return true
	if not pool.request_token(part, kind):
		return false
	if not _held.has(part):
		_held.append(part)
	return true


func _release_token(part: Node3D) -> void:
	_held.erase(part)
	var pool: AttackTokenPool = _pool()
	if pool != null:
		pool.release_token(part)


## Gives back every token the boss holds (phase change, window, restart, leaving the tree).
func release_all_tokens() -> void:
	for part: Node3D in _held.duplicate():
		_release_token(part)
	_held.clear()


## Each frame: parts still mid-attack keep their lease fresh; finished, destroyed or cut parts let go.
func _sync_tokens() -> void:
	if _held.is_empty():
		return
	var pool: AttackTokenPool = _pool()
	for part: Node3D in _held.duplicate():
		var busy: bool = false
		if part is BossArm:
			busy = (part as BossArm).is_attacking()
		elif part is BossCable:
			busy = (part as BossCable).is_lashing() and not (part as BossCable).is_cut()
		elif part is BossCore:
			busy = (part as BossCore).is_attacking()
		if busy and pool != null:
			pool.refresh_token(part)
		elif not busy:
			_release_token(part)


# --- targets ---------------------------------------------------------------------------------

func _acquire_target(player: Node3D) -> void:
	_player = player
	if _player == null and is_inside_tree():
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player == null:
		return
	for arm: BossArm in arms:
		arm.set_target(_player)
	core.set_target(_player)
