class_name BossBot
extends BotRunner
## Bot that fights the real final boss (task #1251): the Level 5 boss hall with its `BossController`.
## It walks into the fight trigger, then shoots the live weakpoints in order: arm joints (Strip),
## valves (Climb, grappling to a crane hook for a clear line when the gallery has none), cable
## anchors and finally the iris (Cut). It uses the runner's accuracy / weakpoint-share / reaction
## settings: a shot rolled "hit" aims at the weakpoint centre, a "weakpoint share" miss lands on the
## part's casing next to it (hits, but is no progress); a shot rolled "miss" misses wide.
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
const ENTRY_FALLBACK_S := 6.0
## Distance at which the bot presses parry on an arriving projectile (window 0.15 s at ~9 m/s).
const PARRY_RANGE_M := 2.4
## Seconds between the player dying and the bot pressing "restart" on its stand-in death screen.
const RESTART_DELAY_S := 1.0
## Seconds on one gun mode before this bot tries the next one.
const BOSS_ROTATE_INTERVAL_S := 5.0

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
## Grapples the bot started in this run.
var grapples_used: int = 0
var grapples_used_in_phase: int = 0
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
	scene_path = HALL_SCENE
	_fight_started = false
	_boss = null
	_boss_target_node = null
	_grapple_cd = 0.0
	super.start_run()
	if _world_root == null or _player == null:
		return
	_stage = _world_root as Node3D
	_enemies_container = _world_root.get_node_or_null("Enemies")
	_telemetry.arena_id = "boss_heart"
	# the HUD only fills the log with input-glyph errors in a headless run
	var hud: Node = _world_root.get_node_or_null("HUD")
	if hud != null:
		_world_root.remove_child(hud)
		hud.free()
	_boss = RIG_SCENE.instantiate() as BossController
	_world_root.add_child(_boss)
	_rig_wired = false
	if _stage.has_signal(&"fight_started"):
		_stage.connect(&"fight_started", _on_fight_started)
	# the bot plays the death screen: the player stays dead until it asks for a restart
	if _death_screen == null:
		_death_screen = Node.new()
		_death_screen.add_to_group(&"death_screen")
		add_child(_death_screen)
	_restart_left = -1.0
	_hook_tries = 0
	_grappled_phase = 0
	grapples_used = 0
	grapples_used_in_phase = 0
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


func _on_fight_started(_body: Node3D) -> void:
	_fight_started = true
	_wire_rig()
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
	_grappled_phase = 0
	_hook_tries = 0
	grapples_used_in_phase = 0
	# the stage reset itself: walk back into the fight trigger
	_fight_started = false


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
			Events.restart_requested.emit()
	if _player.get("input_enabled") == false:
		_release_movement_actions()
		Input.action_release(&"fire")
		_fire_held_last_tick = false
		return
	_mode_switch_cd = maxf(0.0, _mode_switch_cd - delta)
	_mode_held_s += delta
	_grapple_cd = maxf(0.0, _grapple_cd - delta)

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
		print("[boss_bot] t=%.1f pos=%s tgt=%s los=%s dist=%.1f threat=%s mode=%s ammo=%s hp=%.0f" % [_elapsed_s,
				str(_player.global_position), target.name if target != null else "-", str(has_los), dist,
				str(_boss_threatens()), str(_current_mode), str(_ammo_state), float(_player.get_node(^"Health").health)])
	Input.action_release(&"parry")
	_step_parry()
	if _step_grapple(delta):
		return
	_step_stance(delta, target, has_los)
	_step_combat(delta, target, has_los, dist)


## Climb: once per run (and after a restart into Phase 2) the bot rides a crane hook near the valves
## before it shoots them. Returns true while it is busy aiming at or pulling toward the hook.
func _step_grapple(delta: float) -> bool:
	# the window before Climb is the time to get off the floor: slag floods it when Phase 2 starts
	var phase: int = _boss.current_phase() + (1 if _boss.is_in_window() else 0)
	if phase != 2 or _grappled_phase == 2:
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
	if hook == null:
		_grappled_phase = 2
		return false
	Input.action_release(&"fire")
	_aim_at_point(hook.global_position, delta, true, 0.0)
	# walk toward the hook until it is well inside the grapple's range
	if _player.global_position.distance_to(hook.global_position) > Tune.data.grapple_range_m - 6.0:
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
		if enemy.global_position.distance_to(_player.global_position) > FODDER_PRIORITY_M:
			break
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

## Walks along the gallery ring to a stance with a clear line to the target; in Climb, jumps to a
## crane hook when no gallery stance sees the valves.
func _step_stance(delta: float, target: Node3D, has_los: bool) -> void:
	if _seek_health_pickup():
		return
	# adds are shot where the bot stands: chasing them would walk it off the gallery
	if target == null or _is_fodder(target):
		_release_movement_actions()
		return
	# on the gallery nothing of the boss reaches the outer 2 m; only the floor needs dodging
	var on_gallery: bool = _player.global_position.y >= 3.0
	if on_gallery and _boss.current_phase() >= 2 and not _boss.is_in_window():
		_dodge(delta, false) # plasma bolts and furnace breath come at the player's spot: keep moving
		return
	if _boss_threatens() and not on_gallery:
		_dodge(delta, true)
		return
	if has_los:
		_release_movement_actions()
		return
	var best: Vector3 = _best_stance(target)
	_stance_goal = best
	# follow the ring: a straight line to the stance would cut across the pit
	var here: Vector3 = _player.global_position
	var da: float = wrapf(atan2(best.z, best.x) - atan2(here.z, here.x), -PI, PI)
	var ring_r: float = Vector2(here.x, here.z).length()
	var step_a: float = atan2(here.z, here.x) + clampf(da, -0.2, 0.2)
	var goal := Vector3(cos(step_a) * ring_r, here.y, sin(step_a) * ring_r)
	var flat := Vector3(goal.x - here.x, 0.0, goal.z - here.z)
	if absf(da) < 0.05:
		_release_movement_actions()
		return
	var world_dir: Vector3 = flat.normalized()
	var local_dir: Vector3 = Basis(Vector3.UP, -_player.rotation.y) * world_dir
	_apply_axis_actions(&"move_right", &"move_left", local_dir.x)
	_apply_axis_actions(&"move_back", &"move_forward", local_dir.z)


## Below half health the bot walks to a supply-station health pickup that is out and near
## (same floor level only, so the walk never leaves the gallery). True while it is walking.
func _seek_health_pickup() -> bool:
	var health: Node = _player.get_node_or_null(^"Health")
	if health == null or float(health.get("health")) >= Tune.data.player_max_health * 0.5:
		return false
	var best: Node3D = null
	var best_d: float = 18.0
	for station: Node in _stage.call(&"get_supply_stations"):
		var pickup: Node3D = station.call(&"get_pickup") as Node3D
		if pickup == null or not is_instance_valid(pickup) or not String(pickup.scene_file_path).contains("health"):
			continue
		if absf(pickup.global_position.y - _player.global_position.y) > 2.0:
			continue
		var d: float = pickup.global_position.distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = pickup
	if best == null:
		return false
	# every metre of the way must have floor under it (the gallery has a pit beside it)
	var here: Vector3 = _player.global_position
	for i: int in range(1, 6):
		if not _has_ground(here.lerp(best.global_position, float(i) / 5.0)):
			return false
	var flat := Vector3(best.global_position.x - _player.global_position.x, 0.0, best.global_position.z - _player.global_position.z)
	var local_dir: Vector3 = Basis(Vector3.UP, -_player.rotation.y) * flat.normalized()
	_apply_axis_actions(&"move_right", &"move_left", local_dir.x)
	_apply_axis_actions(&"move_back", &"move_forward", local_dir.z)
	return true


## Presses parry as a plasma bolt arrives (it reflects into a valve). Each bolt is tried once, and
## the press lands with the bot's accuracy: a 40% bot mistimes more bolts than an 80% one.
func _step_parry() -> void:
	for bolt: Node in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not (bolt is Node3D) or _parry_tried.has(bolt.get_instance_id()):
			continue
		if (bolt as Node3D).global_position.distance_to(_player.global_position + Vector3(0.0, 1.2, 0.0)) <= PARRY_RANGE_M:
			_parry_tried[bolt.get_instance_id()] = true
			if _rng.randf() < aim_accuracy:
				Input.action_press(&"parry", 1.0)


func _has_ground(p: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.5, 0.0), p + Vector3(0.0, -1.0, 0.0))
	query.exclude = [_player.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## An arm is winding up or striking, or the core is firing: the bot moves instead of standing.
func _boss_threatens() -> bool:
	if _boss.arms_attacking() > 0 or _boss.core.is_attacking():
		return true
	for cable: BossCable in _boss.cables:
		if cable.is_lashing():
			return true
	return false


## Side-steps along the ring (the circle of the slam, the arc of the sweep and the bolts are all
## radial), and hops so a low sweep passes under the feet.
func _dodge(delta: float, hop: bool) -> void:
	_dodge_left -= delta
	if _dodge_left <= 0.0:
		_dodge_dir = -_dodge_dir
		_dodge_left = 0.7 if hop else 2.0
		if hop:
			Input.action_press(&"jump", 1.0)
	_apply_axis_actions(&"move_right", &"move_left", _dodge_dir)
	Input.action_release(&"move_forward")
	Input.action_release(&"move_back")


func _fodder_close() -> bool:
	for enemy: Node3D in _find_living_enemies():
		if enemy.global_position.distance_to(_player.global_position) <= FODDER_PRIORITY_M:
			return true
	return false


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
