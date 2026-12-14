class_name BossBot
extends BotRunner
## Bot that fights the real final boss (task #1251): the Level 5 boss hall with its `BossController`.
## It walks into the fight trigger, then shoots the live weakpoints in order: arm joints (Strip),
## valves (Climb, grappling to a crane hook for a clear line when the gallery has none), cable
## anchors and finally the iris (Cut). It uses the runner's accuracy / weakpoint-share / reaction
## settings: a shot rolled "hit" aims at the weakpoint centre, a "weakpoint share" miss lands on the
## part's casing next to it (hits, but is no progress); a shot rolled "miss" misses wide.
## It survives by the same tells a player sees (#1539): runs out of a slam circle, geyser glow or
## furnace breath, jumps a floor sweep or lash, parries bolts and cyan swipes it faces, takes the
## supply-station pickups, keeps moving on the gallery and blast-jumps with satchels in Climb and Cut.
## Telemetry comes from `BotTelemetry.boss_report()` (phase seconds, total, damage, satchels).

const HALL_SCENE := "res://levels/level5/l5_boss_heart.tscn"
const RIG_SCENE := preload("res://enemies/boss/boss_heart.tscn")
const GALLERY_RADIUS_M := 23.5
const STANCE_COUNT := 16
const EYE_HEIGHT_M := 1.7
## How far the casing offset sits from a weakpoint's centre.
const CASING_OFFSET_M := 1.4
## Fodder this close is shot before the boss.
const FODDER_PRIORITY_M := 14.0
const GRAPPLE_MAX_TRIES := 400
## Physics ticks a fallen bot looks for a hook in one way before it moves on to another spot.
const FALLEN_LEG_TICKS := 90
const ENTRY_FALLBACK_S := 6.0
## Gap between a bolt and the body at which the bot presses parry (window 0.15 s at ~9 m/s).
const PARRY_GAP_M := 0.9
## A cyan swipe is only worth parrying this close.
const SWIPE_PARRY_M := 3.5
## Flying adds are shot from this far: they are what hurts on the gallery.
const FLYER_PRIORITY_M := 35.0
## Below this share of full health the bot goes for a health pickup.
const HEAL_BELOW := 0.7
## Longest walk along the ring for a pickup.
const SUPPLY_MAX_M := 45.0
## Walking radius band on the gallery.
const RING_MIN_M := 23.8
const RING_MAX_M := 26.0
const GALLERY_Y := 3.0
## Seconds between two satchel blast-jumps.
const BLAST_EVERY_S := 10.0
## One leg of the ring run. Longer than a bolt flight (~2.5 s), or the bot is back where it was fired at.
const STRAFE_LEG_S := 4.0
## Seconds between the player dying and the bot pressing "restart" on its stand-in death screen.
const RESTART_DELAY_S := 1.0
## Seconds on one gun mode before this bot tries the next one.
const BOSS_ROTATE_INTERVAL_S := 5.0

enum Blast { IDLE, DETONATE_JUMP, AIRBORNE, DETONATE_THROW }

## The scene this run loads. The assembled boss stage (`res://levels/boss/boss_stage.tscn`, the hall as
## its `BossHall` child, with its real death screen) works as well as the bare hall.
var hall_scene: String = HALL_SCENE
## The stage's own death screen, or null on the bare hall (the bot then stands in for it).
var real_death_screen: DeathScreen = null

var _stage: Node3D = null
var _boss: BossController = null
var _fight_started: bool = false
var _boss_aim_point: Vector3 = Vector3.ZERO
var _stance_goal: Vector3 = Vector3.ZERO
var _grapple_cd: float = 0.0
var _boss_target_node: Node3D = null
var _parry_tried: Dictionary = {}
var _rig_wired: bool = false
var _entry_wait_s: float = 0.0
var _dodge_dir: float = 1.0
var _dodge_left: float = 0.0
var _death_screen: Node = null
var _restart_left: float = -1.0
var _hook_tries: int = 0
var _grappled_phase: int = 0
var _blocked_s: float = 0.0
var _detour_left: float = 0.0
var _detour_side: float = 1.0
var _breath_wait_s: float = -1.0
var _swiping: Dictionary = {}
var _jabbing: Dictionary = {}
var _blast: Blast = Blast.IDLE
var _blast_t: float = 0.0
var _blast_cd: float = 0.0
var _blast_target := Vector3.ZERO
var _strafe_left: float = 0.0
## Grapples the bot started in this run.
var grapples_used: int = 0
var grapples_used_in_phase: int = 0
## Times the fight had to be started by hand because walking in did not trigger it.
var entry_fallbacks: int = 0
## Prints phase changes and deaths while it runs (`--verbose`).
var verbose: bool = false
var _last_damage_source: String = ""
var _mode_held_s: float = 0.0


func _init() -> void:
	scene_path = HALL_SCENE
	max_duration_s = 420.0


## DESIGN.md (Final boss): Strip ~80 s, Climb ~90 s, Cut ~70 s, about 4:00 in all.
const TARGET_PHASE_S: Array[float] = [80.0, 90.0, 70.0]
const TARGET_TOTAL_S := 240.0
const TOLERANCE := 0.30


## True when `measured` is within +-30% of `target` (a phase never reached is -1).
static func within_target(measured: float, target: float) -> bool:
	return measured >= 0.0 and absf(measured - target) <= TOLERANCE * target


static func table_header() -> String:
	return "| accuracy | weakpoint | phase 1 Strip (80) | phase 2 Climb (90) | phase 3 Cut (70) | total (240) | deaths | damage taken | satchels |\n" \
			+ "|---|---|---|---|---|---|---|---|---|"


## One table row from a `BotTelemetry.boss_report()`: seconds with a mark for within / outside +-30%.
static func table_row(accuracy: float, weakpoint: float, report: Dictionary) -> String:
	var cells: Array[String] = []
	var phases: Array = report.get("phase_seconds", [-1.0, -1.0, -1.0]) as Array
	for i: int in 3:
		cells.append(_seconds_cell(float(phases[i]), TARGET_PHASE_S[i]))
	cells.append(_seconds_cell(float(report.get("total_s", -1.0)), TARGET_TOTAL_S))
	return "| %d%% | %d%% | %s | %d | %.0f | %d |" % [roundi(accuracy * 100.0), roundi(weakpoint * 100.0),
			" | ".join(cells), int(report.get("deaths", 0)), float(report.get("damage_taken", 0.0)),
			int(report.get("satchels_used", 0))]


static func _seconds_cell(measured: float, target: float) -> String:
	if measured < 0.0:
		return "not reached"
	return "%.0f s %s (%+.0f%%)" % [measured, "OK" if within_target(measured, target) else "OUT",
			(measured - target) / target * 100.0]


func _finish_run(completed: bool) -> Dictionary:
	if _telemetry != null:
		print(table_header())
		print(table_row(aim_accuracy, weakpoint_chance, _telemetry.boss_report()))
	return super._finish_run(completed)


func start_run() -> void:
	verbose = verbose or "--verbose" in OS.get_cmdline_user_args()
	scene_path = hall_scene
	_fight_started = false
	_boss = null
	_boss_target_node = null
	_grapple_cd = 0.0
	super.start_run()
	if _world_root == null or _player == null:
		return
	_stage = _world_root.get_node_or_null(^"BossHall") as Node3D
	if _stage == null:
		_stage = _world_root as Node3D
	_enemies_container = _stage.get_node_or_null("Enemies")
	_telemetry.arena_id = "boss_heart"
	# the HUD only fills the log with input-glyph errors in a headless run
	var hud: Node = _stage.get_node_or_null("HUD")
	if hud != null and attached_world == null:
		_stage.remove_child(hud)
		hud.free()
	# the hall brings its own heart (#565); a hall without one gets the rig here
	_boss = _stage_heart()
	if _boss == null:
		_boss = RIG_SCENE.instantiate() as BossController
		_stage.add_child(_boss)
	_rig_wired = false
	if _stage.has_signal(&"fight_started"):
		_stage.connect(&"fight_started", _on_fight_started)
	# the bot plays the death screen: the player stays dead until it asks for a restart
	real_death_screen = _world_root.get_node_or_null(^"DeathScreen") as DeathScreen
	if real_death_screen != null:
		# the real screen pauses the tree: the bot keeps ticking to press Restart, the world does not
		process_mode = Node.PROCESS_MODE_ALWAYS
		_world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	elif _death_screen == null:
		_death_screen = Node.new()
		_death_screen.add_to_group(&"death_screen")
		add_child(_death_screen)
	_restart_left = -1.0
	_hook_tries = 0
	_grappled_phase = 0
	grapples_used = 0
	grapples_used_in_phase = 0
	_breath_wait_s = -1.0
	_parry_tried.clear()
	_swiping.clear()
	_jabbing.clear()
	_blast = Blast.IDLE
	_blast_cd = 0.0
	Events.player_died.connect(_on_player_died_bot)
	Events.player_respawned.connect(_on_player_respawned_bot)
	Events.grapple_started.connect(_on_grapple_started)
	Events.player_damaged.connect(_on_player_damaged_bot)
	Events.grapple_ended.connect(_on_grapple_ended)
	Events.boss_phase_changed.connect(_on_phase_print)
	# the standing cover list is not used here; stances are picked each tick
	_cover_points.clear()


func _exit_tree() -> void:
	for pair: Array in [[Events.player_died, _on_player_died_bot],
			[Events.player_respawned, _on_player_respawned_bot],
			[Events.grapple_started, _on_grapple_started],
			[Events.player_damaged, _on_player_damaged_bot],
			[Events.grapple_ended, _on_grapple_ended],
			[Events.boss_phase_changed, _on_phase_print]]:
		var sig: Signal = pair[0]
		var cb: Callable = pair[1]
		if sig.is_connected(cb):
			sig.disconnect(cb)
	super._exit_tree()


## The boss the stage made for itself, or null.
func _stage_heart() -> BossController:
	if _stage == null or not _stage.has_method(&"get_heart"):
		return null
	return _stage.call(&"get_heart") as BossController


## A new attempt gets a new heart from the stage: follow it.
func _sync_heart() -> void:
	var heart: BossController = _stage_heart()
	if heart != null and heart != _boss:
		_boss = heart
		_rig_wired = false
		_wire_rig()


func _on_fight_started(_body: Node3D) -> void:
	_fight_started = true
	_sync_heart()
	_wire_rig()
	if _stage_heart() != null:
		return # the stage starts its own heart and keeps the phase in step
	_boss.begin() # a no-op when the fight is already on (the player came back after a death)
	if _boss.current_phase() >= 1:
		# the stage re-enters Phase 1 after this signal; put it back where the boss is
		_restore_stage_phase.call_deferred(_boss.current_phase())


## Points the arms and the core at the player. Done once the rig has run its own `_ready` (a test
## that starts the bot inside `_initialize` has not run it yet when `start_run` returns).
func _wire_rig() -> void:
	if _rig_wired or _boss == null or _boss.core == null:
		return
	_rig_wired = true
	for arm: BossArm in _boss.arms:
		arm.set_target(_player)
	_boss.core.set_target(_player)
	_boss.core.attack_started.connect(_on_core_attack)


## The breath's roar and white glow: the bot starts running after its reaction time.
func _on_core_attack(kind: StringName) -> void:
	if kind == &"breath":
		_breath_wait_s = reaction_time_s
		_dodge_dir = -_dodge_dir


func _restore_stage_phase(phase: int) -> void:
	if _stage != null and is_instance_valid(_stage) and phase <= 3:
		_stage.call(&"start_phase", phase)


func _on_player_died_bot() -> void:
	_restart_left = RESTART_DELAY_S
	if verbose:
		print("[boss_bot] t=%.1f died in phase %d at %s last_hit=%s" % [_elapsed_s, _boss.current_phase(),
				str(_player.global_position), _last_damage_source])


func _on_player_damaged_bot(amount: float, _left: float, source: Node) -> void:
	_last_damage_source = "%s(%.0f)" % [source.name if source != null else "?", amount]


func _on_player_respawned_bot() -> void:
	_sync_heart()
	_grappled_phase = 0
	_hook_tries = 0
	grapples_used_in_phase = 0
	# the stage reset itself: walk back into the fight trigger (starting it from outside would
	# close the entry shutter in front of the bot)
	_fight_started = false
	_entry_wait_s = 0.0
	_breath_wait_s = -1.0
	_blast = Blast.IDLE
	_parry_tried.clear()


func _on_phase_print(phase: int) -> void:
	if verbose:
		print("[boss_bot] t=%.1f phase %d" % [_elapsed_s, phase])


func _on_grapple_started(_point: Node3D) -> void:
	grapples_used += 1
	if verbose:
		print("[boss_bot] t=%.1f grapple started from %s" % [_elapsed_s, str(_player.global_position)])


func _on_grapple_ended() -> void:
	if verbose:
		print("[boss_bot] t=%.1f grapple ended at %s" % [_elapsed_s, str(_player.global_position)])


func _physics_process(delta: float) -> void:
	if not _running:
		return
	if _settle_left > 0:
		_settle_left -= 1
		return
	_elapsed_s += delta
	_telemetry.set_elapsed(_elapsed_s)
	if _telemetry.is_boss_defeated() or _elapsed_s >= max_duration_s:
		_finish_run(true)
		return
	if _player == null or not is_instance_valid(_player):
		_finish_run(false)
		return
	_release_transient_actions()
	if _restart_left >= 0.0:
		_restart_left -= delta
		if _restart_left < 0.0:
			if real_death_screen != null and real_death_screen.is_open():
				real_death_screen.request_restart()
			else:
				Events.restart_requested.emit()
	if get_tree().paused:
		_release_movement_actions()
		return
	if _player.get("input_enabled") == false:
		_release_movement_actions()
		Input.action_release(&"fire")
		_fire_held_last_tick = false
		return
	_mode_switch_cd = maxf(0.0, _mode_switch_cd - delta)
	_mode_held_s += delta
	_grapple_cd = maxf(0.0, _grapple_cd - delta)

	# a death in Phase 2 or 3 comes back to that phase with the fight still on: no trigger to walk into
	if not _fight_started and bool(_stage.call(&"is_fight_active")):
		_fight_started = true
	if not _fight_started:
		_walk_into_trigger(delta)
		return

	var eye: Vector3 = _camera.global_position
	var picked: Dictionary = _pick_target(eye)
	var target: Node3D = picked.get("node", null) as Node3D
	_boss_target_node = target
	var has_los: bool = false
	var dist: float = INF
	if target != null:
		_boss_aim_point = picked["point"] as Vector3
		dist = eye.distance_to(_boss_aim_point)
		has_los = _has_line_of_sight(eye, _boss_aim_point, target) if not bool(picked.get("fodder", false)) \
				else true
	if target != _current_target:
		_current_target = target
		_reaction_left = reaction_time_s
		_reroll_shot_aim()
	elif has_los:
		_reaction_left = maxf(0.0, _reaction_left - delta)

	if verbose and int(_elapsed_s) != int(_elapsed_s - delta) and _boss.current_phase() >= 1:
		print("[boss_bot] t=%.1f pos=%s tgt=%s los=%s dist=%.1f mode=%s hp=%.0f satchels=%d" % [_elapsed_s,
				str(_player.global_position), target.name if target != null else "-", str(has_los), dist,
				str(_current_mode), _health(), _satchel_count()])
	Input.action_release(&"parry")
	var parrying: bool = _step_parry()
	if _step_grapple(delta):
		return
	_step_movement_boss(delta, target, has_los)
	_step_blast(delta, target)
	if not parrying: # the camera stays on what is being parried this tick
		_step_combat(delta, target, has_los, dist)


func _health() -> float:
	return float(_player.get_node(^"Health").health)


func _satchel_count() -> int:
	if _satchel == null or not is_instance_valid(_satchel):
		return 0
	return int(_satchel.call(&"get_satchel_count"))


## Climb: once per run (and after a restart into Phase 2) the bot rides a crane hook near the valves
## before it shoots them. In Climb and Cut it also rides one whenever it has fallen to the floor, where it
## has no line to its targets. Returns true while it is busy aiming at or pulling toward the hook.
func _step_grapple(delta: float) -> bool:
	# the window before Climb is the time to get off the floor: slag floods it when Phase 2 starts
	var phase: int = _boss.current_phase() + (1 if _boss.is_in_window() else 0)
	var fallen: bool = phase >= 2 and _player.global_position.y < 1.0
	# fallen to the floor: ride a hook out again
	if fallen and _grappled_phase == 2:
		_grappled_phase = 0
		_hook_tries = 0
		grapples_used_in_phase = 0
	if not fallen and (phase != 2 or _grappled_phase == 2):
		return false
	var grapple: Node = _player.get_node_or_null(^"Abilities/Grapple")
	if grapple == null or _stage == null:
		_grappled_phase = 2
		return false
	if bool(grapple.call(&"is_pulling")):
		Input.action_release(&"fire")
		return true
	if _hook_tries > 0 and grapples_used_in_phase > 0:
		_grappled_phase = 2 # the pull is done
		return false
	_hook_tries += 1
	if _hook_tries > GRAPPLE_MAX_TRIES:
		_grappled_phase = 2
		return false
	var hook: Node3D = _nearest_hook_to(_boss.core.global_position + Vector3(0.0, 9.4, 0.0))
	if fallen:
		hook = _fallen_hook()
	if hook == null:
		_grappled_phase = 2
		return false
	Input.action_release(&"fire")
	_aim_at_point(hook.global_position, delta, true, 0.0)
	# walk toward the hook until it is well inside the grapple's range
	if fallen:
		# under the ledge there is no line to the hook: step in toward the plinth
		var here: Vector3 = _player.global_position
		var leg: int = _hook_tries / FALLEN_LEG_TICKS
		if leg % 2 == 1:
			# no hook in sight from there (under a ramp, behind a block): try along the floor, one way then the other
			var inward := Vector3(-here.x, 0.0, -here.z).normalized()
			_walk_toward(here + inward.rotated(Vector3.UP, PI / 2.0 * (1.0 if leg % 4 == 1 else -1.0)) * 5.0)
		elif Vector2(here.x, here.z).length() > 15.0:
			_walk_toward(_around_blocks(here, delta))
		else:
			_release_movement_actions()
	elif _player.global_position.distance_to(hook.global_position) > Tune.data.grapple_range_m - 6.0:
		Input.action_press(&"move_forward", 1.0)
	else:
		_release_movement_actions()
	grapple.call(&"refresh_target")
	if verbose and _hook_tries % 20 == 1:
		print("[boss_bot] t=%.1f grapple try %d hook=%s dist=%.1f target=%s" % [_elapsed_s, _hook_tries,
				hook.name, _player.global_position.distance_to(hook.global_position), str(grapple.get(&"current_target"))])
	if grapple.get(&"current_target") != null and not bool(grapple.call(&"is_on_global_cooldown")):
		if bool(grapple.call(&"try_grapple")):
			grapples_used_in_phase += 1
			_release_movement_actions()
	return true


## Where to step to reach the plinth from `here`: straight in, or sideways for a second when one of the
## hall's floor blocks stands in the way (the other way round if that did not help either).
func _around_blocks(here: Vector3, delta: float) -> Vector3:
	var inward := Vector3(-here.x, 0.0, -here.z).normalized()
	_detour_left = maxf(0.0, _detour_left - delta)
	var v: Vector3 = (_player as CharacterBody3D).velocity
	_blocked_s = _blocked_s + delta if Vector2(v.x, v.z).length() < 1.0 else 0.0
	if _blocked_s > 0.4:
		_blocked_s = 0.0
		_detour_left = 1.0
		_detour_side = -_detour_side
	if _detour_left > 0.0:
		return here + inward.rotated(Vector3.UP, PI / 2.0 * _detour_side) * 5.0
	return Vector3(0.0, here.y, 0.0)


## The hooks in order of distance, moving on to the next one every half second without a pull.
func _fallen_hook() -> Node3D:
	var hooks: Array[Node3D] = _stage.call(&"get_grapple_hooks")
	if hooks.is_empty():
		return null
	var here: Vector3 = _player.global_position
	hooks.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return hooks[(_hook_tries / 30) % mini(4, hooks.size())]


func _nearest_hook_to(point: Vector3) -> Node3D:
	var hooks: Array[Node3D] = _stage.call(&"get_grapple_hooks")
	var best: Node3D = null
	var best_d: float = INF
	for hook: Node3D in hooks:
		var d: float = hook.global_position.distance_to(_player.global_position)
		if d < best_d and hook.global_position.distance_to(point) < 40.0:
			best_d = d
			best = hook
	return best


func _walk_into_trigger(delta: float) -> void:
	var trigger: Area3D = _stage.get_node_or_null(^"FightTrigger") as Area3D
	if trigger == null:
		return
	# aim a little past the trigger's centre (toward the heart) so the body is surely inside it
	var goal: Vector3 = trigger.global_position + (Vector3(0.0, 0.0, 0.0) - trigger.global_position).normalized() * 1.5
	_aim_at_point(goal, delta, true, 0.0)
	var flat := Vector3(goal.x - _player.global_position.x, 0.0, goal.z - _player.global_position.z)
	# like the arena runner: if the trigger never fires, start the fight by hand after a few seconds
	_entry_wait_s += delta
	if _entry_wait_s >= ENTRY_FALLBACK_S and _stage.has_method(&"begin_fight"):
		_entry_wait_s = 0.0
		entry_fallbacks += 1
		_stage.call(&"begin_fight", _player)
		return
	if flat.length() > 0.3:
		Input.action_press(&"move_forward", 1.0)
	else:
		_release_movement_actions()


# --- targets -------------------------------------------------------------------------------------

## The thing to shoot now: adds close to the player first, else the live weakpoints of the phase
## (or of the next phase during a window, when they are free damage).
func _pick_target(eye: Vector3) -> Dictionary:
	var adds: Array[Node3D] = _find_living_enemies()
	adds.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(_player.global_position) \
				< b.global_position.distance_squared_to(_player.global_position))
	for enemy: Node3D in adds:
		var reach: float = FLYER_PRIORITY_M if String(enemy.scene_file_path).contains("kite") \
				else FODDER_PRIORITY_M
		if enemy.global_position.distance_to(_player.global_position) > reach:
			continue
		var pt: Vector3 = _get_fodder_point(enemy)
		if _has_line_of_sight(eye, pt, enemy):
			return {"node": enemy, "point": pt, "fodder": true}
	var phase: int = _boss.current_phase()
	if _boss.is_in_window():
		phase += 1
	var best: Node3D = null
	var best_pt: Vector3 = Vector3.ZERO
	var best_score: float = INF
	for cand: Dictionary in _weakpoints_for(phase):
		var node: Node3D = cand["node"] as Node3D
		var pt: Vector3 = node.global_position
		var d: float = eye.distance_to(pt)
		var score: float = d
		if not _has_line_of_sight(eye, pt, node):
			score += 1000.0
		if score < best_score:
			best_score = score
			best = node
			best_pt = pt
	if best == null:
		return {}
	return {"node": best, "point": best_pt, "fodder": false}


func _get_fodder_point(enemy: Node3D) -> Vector3:
	return _get_target_aim_point_base(enemy, _shot_aim_wp)


func _weakpoints_for(phase: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match phase:
		1:
			for arm: BossArm in _boss.arms:
				if not arm.is_destroyed() and arm.joint_hurtbox.collision_layer != 0:
					out.append({"node": arm.joint_hurtbox})
		2:
			for i: int in 3:
				var box: Node3D = _boss.core.get_valve_hitbox(i)
				if box != null and is_instance_valid(box) and _boss.core.get_valve_health(i).health > 0.0:
					out.append({"node": box})
		3:
			if _boss.is_iris_stage():
				var iris: Node3D = _boss.core.get_iris_hitbox()
				if iris != null and is_instance_valid(iris):
					out.append({"node": iris})
			else:
				for cable: BossCable in _boss.cables:
					if not cable.is_cut():
						out.append({"node": cable.anchor})
	return out


## Fodder keeps the base runner's body / weakpoint aim; boss parts aim at `_boss_aim_point`.
func _get_target_aim_point_base(target: Node3D, prefer_weakpoint: bool) -> Vector3:
	return super._get_target_aim_point(target, prefer_weakpoint)


func _get_target_aim_point(target: Node3D, prefer_weakpoint: bool) -> Vector3:
	if target == _boss_target_node and target != null and not _is_fodder(target):
		if prefer_weakpoint:
			return _boss_aim_point
		# casing next to the weakpoint: aim a little off its centre
		var side: Vector3 = (_boss_aim_point - _camera.global_position).cross(Vector3.UP).normalized()
		return _boss_aim_point + side * CASING_OFFSET_M * _shot_miss_side
	return _get_target_aim_point_base(target, prefer_weakpoint)


func _is_fodder(node: Node3D) -> bool:
	return _enemies_container != null and _enemies_container.is_ancestor_of(node)


## The boss's weakpoints are far off, so this bot keeps picking by range: the arena runner's
## turn-taking (#1540) would spend Volley's turns out of its reach and never get past Climb.
func _choose_weapon_mode(current: StringName, in_mag: int, res: int, target_dist: float) -> StringName:
	if (in_mag <= 0 and res == 0) or _mode_switch_cd > 0.0:
		return super._choose_weapon_mode(current, in_mag, res, target_dist)

	var preferred: StringName = current
	if target_dist <= VOLLEY_RANGE_M and _mode_has_ammo(&"volley"):
		preferred = &"volley"
	elif target_dist <= RIFLE_MAX_RANGE_M and _mode_has_ammo(&"rifle"):
		preferred = &"rifle"
	elif target_dist < INF:
		preferred = &"pistol"

	if preferred == current and _mode_held_s >= BOSS_ROTATE_INTERVAL_S:
		var order: Array[StringName] = [&"pistol", &"rifle", &"volley"]
		var idx: int = order.find(current)
		for step: int in range(1, order.size()):
			var next_mode: StringName = order[(idx + step) % order.size()]
			if _mode_has_ammo(next_mode):
				preferred = next_mode
				break
	if preferred != current:
		_mode_held_s = 0.0
	return preferred


# --- movement ------------------------------------------------------------------------------------

## Tells first, then supplies, then a clear line to the target; in Climb and Cut it never stands still
## on the gallery, so bolts fired at its spot miss.
func _step_movement_boss(delta: float, target: Node3D, has_los: bool) -> void:
	if _evade(delta):
		return
	if _blast != Blast.IDLE:
		_release_movement_actions()
		return
	if _seek_supply():
		return
	var on_gallery: bool = _player.global_position.y >= GALLERY_Y
	var keep_moving: bool = on_gallery and (_boss.current_phase() >= 2 or _boss.is_in_window())
	if target != null and not _is_fodder(target) and not has_los:
		var best: Vector3 = _best_stance(target)
		if best.distance_to(_player.global_position) > 0.5:
			_walk_ring_to(best)
			return
	if keep_moving:
		_strafe(delta)
	else:
		_release_movement_actions()


## Back and forth along the ring.
func _strafe(delta: float) -> void:
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe_left = STRAFE_LEG_S
		_dodge_dir = -_dodge_dir
	_run_ring(_dodge_dir)


func _run_ring(direction: float) -> void:
	var here: Vector3 = _player.global_position
	var a: float = atan2(here.z, here.x) + 0.2 * direction
	var r: float = _ring_radius(Vector2(here.x, here.z).length())
	_walk_toward(Vector3(cos(a) * r, here.y, sin(a) * r))


func _ring_radius(r: float) -> float:
	return clampf(r, RING_MIN_M, RING_MAX_M) if _player.global_position.y >= GALLERY_Y else r


## Follows the ring: a straight line to the goal would cut across the pit.
func _walk_ring_to(point: Vector3) -> void:
	var here: Vector3 = _player.global_position
	var a: float = atan2(here.z, here.x)
	var da: float = wrapf(atan2(point.z, point.x) - a, -PI, PI)
	var ring_r: float = Vector2(here.x, here.z).length()
	if absf(da) * ring_r < 2.0:
		_walk_toward(point)
		return
	var step_a: float = a + clampf(da, -0.2, 0.2)
	var r: float = _ring_radius(ring_r)
	_walk_toward(Vector3(cos(step_a) * r, here.y, sin(step_a) * r))


func _walk_toward(goal: Vector3) -> void:
	var flat := Vector3(goal.x - _player.global_position.x, 0.0, goal.z - _player.global_position.z)
	if flat.length() < 0.3:
		_release_movement_actions()
		return
	var dir: Vector3 = flat.normalized()
	var here: Vector3 = _player.global_position
	# never walk off the gallery: where the floor ends, head back out to the wall
	if here.y >= GALLERY_Y and (_player as CharacterBody3D).is_on_floor() and not _has_ground(here + dir * 1.5):
		dir = Vector3(here.x, 0.0, here.z).normalized()
	var local_dir: Vector3 = Basis(Vector3.UP, -_player.rotation.y) * dir
	_apply_axis_actions(&"move_right", &"move_left", local_dir.x)
	_apply_axis_actions(&"move_back", &"move_forward", local_dir.z)


func _walk_away_from(point: Vector3) -> void:
	var here: Vector3 = _player.global_position
	var out := Vector3(here.x - point.x, 0.0, here.z - point.z)
	if out.length() < 0.1:
		out = Vector3(-here.z, 0.0, here.x)
	_walk_toward(here + out.normalized() * 4.0)


# --- tells ----------------------------------------------------------------------------------------

## Acts on the tells the player sees and hears. True while it owns the movement.
func _evade(delta: float) -> bool:
	var here: Vector3 = _player.global_position
	# Furnace breath (iris snaps wide, roar): run along the ring, out of the cone
	if _breath_wait_s >= 0.0:
		if not _boss.core.is_attacking():
			_breath_wait_s = -1.0
		elif _breath_wait_s > 0.0:
			_breath_wait_s = maxf(0.0, _breath_wait_s - delta)
		else:
			_run_ring(_dodge_dir)
			return true
	for arm: BossArm in _boss.arms:
		# Slam: leave the white circle
		if arm.current_kind == &"slam" and arm.circle.visible:
			var c: Vector3 = arm.circle.global_position
			if Vector2(here.x - c.x, here.z - c.z).length() < Tune.data.boss_arm_slam_radius_m + 1.5 \
					and here.y - c.y < 3.0:
				_walk_away_from(c)
				return true
		# Sweep (low horn): jump as it swings past
		elif arm.current_kind == &"sweep" and arm.state == BossArm.State.STRIKE:
			var rel: Vector3 = here - arm.global_position
			if rel.y < Tune.data.boss_arm_sweep_height_m \
					and Vector2(rel.x, rel.z).length() <= Tune.data.boss_arm_sweep_reach_max_m + 1.0:
				Input.action_press(&"jump", 1.0)
	# Slag geyser (orange glow in the cracks): step off it
	if here.y < GALLERY_Y and bool(_stage.call(&"is_slag_active")):
		for geyser: Node3D in _stage.call(&"get_geysers"):
			if not bool(geyser.call(&"is_telling")) and not bool(geyser.call(&"is_active")):
				continue
			var g: Vector3 = geyser.global_position
			if Vector2(here.x - g.x, here.z - g.z).length() < float(geyser.get(&"column_radius_m")) + 1.5 \
					and here.y - g.y < float(geyser.get(&"column_height_m")):
				_walk_away_from(g)
				return true
	# Cable lash on the floor: jump it
	if here.y < 1.0:
		for cable: BossCable in _boss.cables:
			if cable.is_lashing():
				Input.action_press(&"jump", 1.0)
	return false


## Parries plasma bolts, cyan jabs and cyan swipes, turned toward them (front 150 degrees). Each is
## tried once, and the press lands with the bot's accuracy. True when it pressed this tick.
func _step_parry() -> bool:
	for bolt: Node in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not (bolt is Node3D) or _parry_tried.has(bolt.get_instance_id()):
			continue
		var at: Vector3 = (bolt as Node3D).global_position
		var body: Vector3 = _player.global_position
		body.y = clampf(at.y, body.y + 0.3, body.y + 1.8)
		var radius: Variant = bolt.get(&"radius_m")
		var reach: float = (float(radius) if radius != null else 0.25) + 0.4
		if at.distance_to(body) - reach <= PARRY_GAP_M:
			_parry_tried[bolt.get_instance_id()] = true
			if _rng.randf() < aim_accuracy:
				return _parry_at(at)
	for arm: BossArm in _boss.arms:
		var striking: bool = arm.current_kind == &"jab" and arm.state == BossArm.State.STRIKE
		var was: bool = bool(_jabbing.get(arm.part_id, false))
		_jabbing[arm.part_id] = striking
		if striking and not was and _player.global_position.y - arm.global_position.y < 3.0 \
				and _rng.randf() < aim_accuracy:
			return _parry_at(arm.parry_tell.global_position)
	for enemy: Node3D in _find_living_enemies():
		if not enemy.has_method(&"is_cyan_tell_active"):
			continue
		# the swing itself: the tell is over and it can still be parried
		var swinging: bool = bool(enemy.call(&"is_parryable")) and not bool(enemy.call(&"is_cyan_tell_active"))
		var was: bool = bool(_swiping.get(enemy.get_instance_id(), false))
		_swiping[enemy.get_instance_id()] = swinging
		if swinging and not was and enemy.global_position.distance_to(_player.global_position) <= SWIPE_PARRY_M \
				and _rng.randf() < aim_accuracy:
			return _parry_at(enemy.global_position + Vector3.UP)
	return false


func _parry_at(point: Vector3) -> bool:
	_aim_at_point(point, 0.0, false, 0.0)
	Input.action_press(&"parry", 1.0)
	return true


# --- supplies and satchels ------------------------------------------------------------------------

## Walks the ring to a station pickup the bot needs: health below 70%, a satchel when it has none
## (the always-on station) or ammo for an emptied mode. True while it is walking.
func _seek_supply() -> bool:
	var wanted: Array[String] = []
	if _health() < Tune.data.player_max_health * HEAL_BELOW:
		wanted.append("health")
	if _satchel != null and _satchel_count() == 0 and (_boss.current_phase() >= 2 or _boss.is_in_window()):
		wanted.append("satchel")
	for mode: StringName in [&"rifle", &"volley"]:
		if not _mode_has_ammo(mode):
			wanted.append(String(mode))
	if wanted.is_empty():
		return false
	var here: Vector3 = _player.global_position
	var best: Node3D = null
	var best_d: float = SUPPLY_MAX_M
	for kind: String in wanted: # health first
		for station: Node in _stage.call(&"get_supply_stations"):
			var pickup: Node3D = station.call(&"get_pickup") as Node3D
			if pickup == null or not String(pickup.scene_file_path).contains(kind):
				continue
			if absf(pickup.global_position.y - here.y) > 2.0:
				continue
			var at: Vector3 = pickup.global_position
			var d: float = absf(wrapf(atan2(at.z, at.x) - atan2(here.z, here.x), -PI, PI)) \
					* Vector2(here.x, here.z).length()
			if d < best_d:
				best_d = d
				best = pickup
		if best != null:
			break
	if best == null:
		return false
	if here.y < GALLERY_Y:
		# the floor has the plinth in the way: only a straight walk with ground all along it
		for i: int in range(1, 6):
			if not _has_ground(here.lerp(best.global_position, float(i) / 5.0)):
				return false
		_walk_toward(best.global_position)
	else:
		_walk_ring_to(best.global_position)
	return true


## Climb and Cut: a satchel at the feet for the blast jump, then one thrown at the live valve, anchor
## or iris from the air.
func _step_blast(delta: float, target: Node3D) -> void:
	_blast_cd = maxf(0.0, _blast_cd - delta)
	if _satchel == null or not is_instance_valid(_satchel):
		return
	_blast_t += delta
	var live: bool = bool(_satchel.call(&"has_live_charge"))
	match _blast:
		Blast.IDLE:
			if _blast_cd > 0.0 or (_boss.current_phase() < 2 and not _boss.is_in_window()) or live:
				return
			if _satchel_count() <= 0 or target == null or _is_fodder(target) or _breath_wait_s >= 0.0 \
					or not (_player as CharacterBody3D).is_on_floor() or _player.global_position.y < GALLERY_Y:
				return
			# at the feet, a touch toward the pit, so the blast pushes up and toward the wall
			var here: Vector3 = _player.global_position
			var inward: Vector3 = -Vector3(here.x, 0.0, here.z).normalized()
			_aim_at_point(here + inward * 0.3, delta, false, 0.0)
			if bool(_satchel.call(&"press")):
				_release_movement_actions()
				_blast = Blast.DETONATE_JUMP
				_blast_t = 0.0
		Blast.DETONATE_JUMP:
			if not live:
				_blast = Blast.AIRBORNE
				_blast_t = 0.0
			elif _blast_t >= 0.2:
				_satchel.call(&"press")
		Blast.AIRBORNE:
			if _blast_t < 0.3:
				return
			if target == null or _is_fodder(target) or _satchel_count() <= 0:
				_end_blast()
				return
			_blast_target = _boss_aim_point
			# loft the throw by the drop over its flight
			var flight: float = _camera.global_position.distance_to(_blast_target) / Tune.data.satchel_throw_speed_mps
			_aim_at_point(_blast_target + Vector3.UP * 0.5 * Tune.data.satchel_gravity_mps2 * flight * flight,
					delta, false, 0.0)
			if bool(_satchel.call(&"press")):
				_blast = Blast.DETONATE_THROW
				_blast_t = 0.0
			elif _blast_t > 1.5:
				_end_blast()
		Blast.DETONATE_THROW:
			if not live:
				_end_blast()
				return
			var charge: Node3D = _satchel.call(&"get_live_charge") as Node3D
			if _blast_t >= 1.2 or (_blast_t >= 0.2 \
					and charge.global_position.distance_to(_blast_target) < Tune.data.satchel_radius_m * 0.6):
				_satchel.call(&"press")


func _end_blast() -> void:
	_blast = Blast.IDLE
	_blast_cd = BLAST_EVERY_S


func _has_ground(p: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.5, 0.0), p + Vector3(0.0, -1.0, 0.0))
	query.exclude = [_player.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The ring stance nearest to the player that sees `target` (or the player's own spot).
func _best_stance(target: Node3D) -> Vector3:
	var here: Vector3 = _player.global_position
	var floor_y: float = here.y
	var ring_r: float = Vector2(here.x, here.z).length()
	var best: Vector3 = here
	var best_d: float = INF
	for i: int in STANCE_COUNT:
		var a: float = TAU * float(i) / float(STANCE_COUNT)
		var pt := Vector3(cos(a) * ring_r, floor_y, sin(a) * ring_r)
		var from: Vector3 = pt + Vector3(0.0, EYE_HEIGHT_M, 0.0)
		if not _has_line_of_sight(from, target.global_position, target):
			continue
		var d: float = Vector2(pt.x - here.x, pt.z - here.z).length()
		if d < best_d:
			best_d = d
			best = pt
	return best
