class_name Rage
extends Node
## Player Rage meter and activation (D-002). Child of `Player`.
## Fills from `Events.hit_landed` weakpoint damage, a bonus for a weakpoint kill, and
## `register_parry()` (called by the parry ability, so don't also connect `parry_succeeded`). Every number is in `Tune.data.rage_*`.
## The meter lives as long as the player, so it carries between arenas and a new level starts at 0.
## `Player/Health` keeps it in its checkpoint with `snapshot()` / `restore()`.

## Summed physics deltas can land slightly above or below an exact duration.
const TIME_EPSILON := 0.0001
## Set on an enemy for as long as a stagger from a parry or the Burst lasts (Cold Read).
const LEVEL_1 := &"level_1"
## Level 1's arena 2: the arena built to teach Rage.
const UNLOCK_ARENA := &"l1_a2_windmill_basin"
## How often the draining display value goes out while Rage is active.
const DISPLAY_STEP_S := 0.1
const COLD_READ_META := &"cold_read_stagger"
## Set on an enemy whose lethal hit landed during Rage, for a death announced after Rage ended.
const RAGE_KILL_META := &"rage_kill"

## Current meter value in `[0, Tune.data.rage_max]`.
var meter: float = 0.0
## True while the Rage power spike is running.
var is_active: bool = false
## Seconds remaining in the current Rage activation (`0.0` when inactive).
var active_time_left: float = 0.0
## True once `meter` has reached `Tune.data.rage_drain_floor`; cleared when Rage ends.
var has_passed_floor: bool = false
## True while hits must not fill the meter (a reflected shot landing).
var gain_blocked: bool = false

var _time_since_gain: float = 0.0
## False while Rage is not given yet (Level 1's first run, before the Windmill Basin locks).
var _unlocked: bool = true
## Weakpoint kills during the current activation (Embers).
var _weak_kills: int = 0
## `Events.rage_ending` has gone out for this activation.
var _ending_sent: bool = false
## Seconds since the last draining `rage_changed` while active (#741).
var _display_acc: float = 0.0
## True from entering `UNLOCK_ARENA` until it is cleared: a retry then gets the start again.
var _in_unlock_arena: bool = false


func _ready() -> void:
	add_child(RageChord.new())
	Events.hit_landed.connect(_on_hit_landed)
	Events.player_died.connect(_on_player_died)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	# sent after `Player/Health` has restored the checkpoint meter
	Events.player_respawned.connect(_on_player_respawned)
	# D-003 C, L1 A2: Rage unlocks in the Windmill Basin on a first run of Level 1
	if _is_level_1_first_run():
		set_unlocked(false)


## Locked Rage is dark: meter 0, no gain, no activation, no physics processing (so
## `Skills.is_tool_available(&"rage")` is false). Unlocking is silent; the arena rule announces it.
func set_unlocked(on: bool) -> void:
	_unlocked = on
	set_physics_process(on)
	if not on:
		if is_active:
			_end_rage()
		has_passed_floor = false
		_time_since_gain = 0.0
		_set_meter(0.0)


func is_unlocked() -> bool:
	return _unlocked


func _physics_process(delta: float) -> void:
	# a dead player can't activate: `Player/Health` turns input off
	if get_parent().get(&"input_enabled") and RageChord.just_pressed() and try_activate():
		return
	step(delta)


## Activates Rage if the meter is full and Rage is not already active.
func try_activate() -> bool:
	if not _unlocked or is_active or meter < Tune.data.rage_max - TIME_EPSILON:
		return false
	is_active = true
	_weak_kills = 0
	_ending_sent = false
	_display_acc = 0.0
	active_time_left = Tune.data.rage_duration_s
	Events.rage_activated.emit()
	return true


## Awards Rage for a successful parry; a perfect one gets `parry_perfect_rage_gain` on top.
func register_parry(perfect: bool = false) -> void:
	var amount: float = Tune.data.skill_riposte_parry_gain if Skills.owns(&"riposte") \
			else Tune.data.rage_gain_parry
	if perfect:
		amount += Tune.data.parry_perfect_rage_gain
	_add_gain(amount)


## Called by the parry and the Burst right after they stagger `target`, so Cold Read can tell their
## stagger from any other. The mark goes when that stagger ends.
func mark_cold_read(target: Node) -> void:
	if target == null or target.has_meta(COLD_READ_META) or not _is_staggered(target):
		return
	target.set_meta(COLD_READ_META, true)
	if target.has_signal(&"stagger_ended"):
		target.connect(&"stagger_ended", target.remove_meta.bind(COLD_READ_META), CONNECT_ONE_SHOT)


## Ends a running Rage without paying Embers, for an arena restart; the caller then `restore()`s.
func reset() -> void:
	_weak_kills = 0
	if is_active:
		_end_rage()


## What a checkpoint needs to remember. A bar spent on a running Rage is gone, so dying mid-Rage
## never hands a full bar back (#1581).
func snapshot() -> float:
	return 0.0 if is_active else meter


## Puts the meter back to a `snapshot()`, with a fresh drain delay.
func restore(value: float) -> void:
	if not _unlocked:
		value = 0.0
	has_passed_floor = value >= Tune.data.rage_drain_floor - TIME_EPSILON
	_time_since_gain = 0.0
	_set_meter(value)


## Advances active duration or idle drain by `delta` seconds.
func step(delta: float) -> void:
	if delta <= 0.0:
		return
	var tune := Tune.data
	if is_active:
		active_time_left -= delta
		if active_time_left <= TIME_EPSILON:
			_end_rage()
		elif not _ending_sent and active_time_left <= tune.rage_end_warning_s + TIME_EPSILON:
			_ending_sent = true
			Events.rage_ending.emit()
			Events.rage_ending_soon.emit()
		_emit_display_drain(delta)
		return

	var floor_value: float = tune.rage_drain_floor if has_passed_floor else 0.0
	if meter <= floor_value + TIME_EPSILON:
		return
	var prev_time: float = _time_since_gain
	_time_since_gain += delta
	var delay_s: float = tune.skill_slow_burn_drain_delay_s if Skills.owns(&"slow_burn") \
			else tune.rage_drain_delay_s
	if _time_since_gain > delay_s + TIME_EPSILON:
		var drain_dt: float = _time_since_gain - maxf(prev_time, delay_s)
		_set_meter(maxf(floor_value, meter - tune.rage_drain_per_s * drain_dt))


## While active the real meter stays at max; the HUD gets a value draining linearly to 0 over
## `rage_duration_s`, every `DISPLAY_STEP_S` (display only, `meter` is untouched).
func _emit_display_drain(delta: float) -> void:
	if not is_active:
		return
	_display_acc += delta
	if _display_acc + TIME_EPSILON < DISPLAY_STEP_S:
		return
	_display_acc = 0.0
	var duration: float = maxf(Tune.data.rage_duration_s, 0.001)
	Events.rage_changed.emit(clampf(active_time_left / duration, 0.0, 1.0) * Tune.data.rage_max)


func _add_gain(amount: float) -> void:
	if not _unlocked or is_active or amount <= 0.0:
		return
	_time_since_gain = 0.0
	var next_meter: float = minf(meter + amount, Tune.data.rage_max)
	# float sums of 0.1 per point can stop a hair short of full
	if next_meter >= Tune.data.rage_max - TIME_EPSILON:
		next_meter = Tune.data.rage_max
	if next_meter >= Tune.data.rage_drain_floor - TIME_EPSILON:
		has_passed_floor = true
	_set_meter(next_meter)


func _set_meter(new_value: float) -> void:
	if new_value == meter:
		return
	meter = new_value
	Events.rage_changed.emit(meter)


func _end_rage() -> void:
	is_active = false
	active_time_left = 0.0
	has_passed_floor = false
	_time_since_gain = 0.0
	# Embers (D-005) pays only now that the spike is over (D-002: no gain while active)
	var restart: float = 0.0
	if _weak_kills >= Tune.data.skill_embers_kills and Skills.owns(&"embers"):
		restart = Tune.data.skill_embers_restart
	_weak_kills = 0
	_set_meter(restart)
	Events.rage_ended.emit()


func _is_level_1_first_run() -> bool:
	var tree: SceneTree = get_tree()
	var scene: Node = tree.current_scene if tree != null else null
	if scene == null:
		return false
	var id: Variant = scene.get(&"level_id")
	if not ((id is StringName or id is String) and String(id) != ""):
		id = scene.name.to_lower()
	return StringName(id) == LEVEL_1 and not Progress.shared().is_completed(LEVEL_1)


func _on_arena_started(arena_id: StringName) -> void:
	if arena_id != UNLOCK_ARENA:
		_in_unlock_arena = false
		return
	if not _unlocked:
		set_unlocked(true)
		Events.tool_unlocked.emit(&"rage")
	if not _in_unlock_arena:
		_in_unlock_arena = true
		_grant_arena_start()


func _on_arena_cleared(arena_id: StringName) -> void:
	if arena_id != UNLOCK_ARENA:
		return
	_in_unlock_arena = false
	# a loaded save clears the Basin without ever starting it (#2109); no start grant here
	if not _unlocked:
		set_unlocked(true)
		# already had, so no new-tool sound (#2349)
		ToolUnlocks.restoring = true
		Events.tool_unlocked.emit(&"rage")
		ToolUnlocks.restoring = false


func _on_player_respawned() -> void:
	if _in_unlock_arena:
		_grant_arena_start()


## Raises the meter to the Windmill Basin's start; a fuller carried meter is kept.
func _grant_arena_start() -> void:
	restore(maxf(meter, Tune.data.rage_unlock_arena_start))


## The kill bonus: only for a weakpoint killing hit that was not reflected or made during Rage.
func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	if not by_weakpoint:
		return
	if is_active:
		_weak_kills += 1
		return
	# a reflected shooter whose death is announced late keeps its mark until then
	if gain_blocked or (enemy != null and (enemy.has_meta(RAGE_KILL_META)
			or enemy.has_meta(ParryableAttack.REFLECTED_HIT_META))):
		return
	_add_gain(Tune.data.rage_gain_weakpoint_kill)


func _on_player_died() -> void:
	_weak_kills = 0
	if is_active:
		_end_rage()


## `damage` is what the hit actually deals, so overkill is already left out.
func _on_hit_landed(
	target: Node,
	_point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	_is_rage_shot: bool,
) -> void:
	if is_active and is_weakpoint and target != null:
		var left: Variant = target.get(&"health")
		if left is float and damage >= left:
			target.set_meta(RAGE_KILL_META, true)
	if is_weakpoint and not gain_blocked and not _is_secret_padlock(target):
		var amount: float = damage * Tune.data.rage_gain_per_weakpoint_damage
		if Skills.owns(&"cold_read") and target != null and target.has_meta(COLD_READ_META) \
				and _is_staggered(target):
			amount *= Tune.data.skill_cold_read_rage_mult
		_add_gain(amount)


## A secret padlock's weakpoint never dies, so it would be a free Rage farm (#1581).
func _is_secret_padlock(target: Node) -> bool:
	var node: Node = target
	while node != null:
		if node is SecretPadlock:
			return true
		node = node.get_parent()
	return false


func _is_staggered(target: Node) -> bool:
	return target.has_method(&"is_staggered") and bool(target.call(&"is_staggered"))
