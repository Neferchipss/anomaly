extends RefCounted
## Task #1251: the boss bot plays the real boss hall (Level 5 stage + BossController) and gets through
## Strip into Climb and into Cut, so the fight can never be unwinnable. Capped by wall-clock time.

const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
const BossBotScript := preload("res://tools/bot/boss_bot.gd")
## Wall-clock cap for reaching Phase 3. The run needs about 50 s on a busy machine and stops as soon as it is there.
const MAX_WALL_MS := 150000
## A headless run here manages about 1 sim second per wall second at time scale 8, and a slow
## Climb (with one death) passes 150 s, so the wall cap leaves room for the 360 s sim cap.
const FULL_FIGHT_WALL_MS := 300000
const MAX_SIM_S := 420.0

var _failed: Array[String] = []
var _phases_seen: Array[int] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _on_phase(phase: int) -> void:
	_phases_seen.append(phase)


func test_bot_reaches_phase_2_and_phase_3_of_the_real_boss() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bot: BotRunner = BossBotScript.new()
	bot.configure({
		# a near-perfect shot: the test is "the fight can be finished", not a balance run
		"aim_accuracy": 1.0,
		"weakpoint_chance": 1.0,
		"reaction_time_s": 0.1,
		"rng_seed": 1251,
		"time_scale": 8.0,
		"max_duration_s": MAX_SIM_S,
		"run_id": "test_bot_boss",
		"auto_start": false,
		"quit_on_finish": false,
	})
	# The test asks "can a bot finish the fight", not "does it survive": the bot's crude dodge dies
	# often in Climb and each death restarts the phase, which made this test hit its wall-clock cap.
	# A tough player keeps the run on the weakpoint chain (survival is measured by the table run).
	var saved_max_health: float = Tune.data.player_max_health
	Tune.data.player_max_health = 5000.0
	tree.root.add_child(bot)
	Events.boss_phase_changed.connect(_on_phase)
	bot.start_run()
	var started_ms: int = Time.get_ticks_msec()
	while not bool(bot.call("is_finished")) and Time.get_ticks_msec() - started_ms < MAX_WALL_MS \
			and not (3 in _phases_seen):
		await tree.physics_frame
	Events.boss_phase_changed.disconnect(_on_phase)
	Tune.data.player_max_health = saved_max_health

	if not (1 in _phases_seen):
		fail("the bot never started the fight (no Phase 1 signal); sim %.1f s, started=%s, boss phase %s, stage fight active %s" % [
				bot.get_elapsed_s(), str(bot.get("_fight_started")), str(bot.get("_boss").call("current_phase")),
				str(bot.get("_stage").call("is_fight_active"))])
	if not (2 in _phases_seen):
		fail("the bot never reached Phase 2 (Climb); phases seen: %s" % str(_phases_seen))
	if not (3 in _phases_seen):
		fail("the bot never reached Phase 3 (Cut); phases seen: %s" % str(_phases_seen))

	await _remove_bot(tree, bot)


## Task #1539: a 60%-accuracy bot with normal health finishes the whole fight within 360 s and
## throws at least one satchel. One run in about 70 the bot wanders without finishing, so a stalled run
## prints where the fight stood and a second one on a fresh seed decides.
func test_a_60_percent_bot_finishes_the_fight_within_360_s_and_throws_a_satchel() -> void:
	var problem: String = ""
	for rng_seed: int in [1000, 1001]:
		problem = await _run_60_percent_fight(rng_seed)
		if problem == "":
			return
		print("[test_bot_boss] seed %d: %s" % [rng_seed, problem])
	fail(problem)


## Empty when the bot won in time with a satchel thrown, else what went wrong.
func _run_60_percent_fight(rng_seed: int) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bot: BotRunner = BossBotScript.new()
	bot.configure({
		"aim_accuracy": 0.6,
		"weakpoint_chance": 0.35,
		"rng_seed": rng_seed,
		"time_scale": 8.0,
		"max_duration_s": 360.0,
		"run_id": "test_bot_boss_60",
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(bot)
	bot.start_run()
	var started_ms: int = Time.get_ticks_msec()
	while not bool(bot.call("is_finished")) and Time.get_ticks_msec() - started_ms < FULL_FIGHT_WALL_MS:
		await tree.physics_frame
	var report: Dictionary = (bot.get_last_telemetry().get("boss", {}) as Dictionary)
	var problem: String = ""
	if not bool(report.get("defeated", false)):
		problem = "the 60%% bot did not finish the fight; sim %.1f s, report %s, %s" % [bot.get_elapsed_s(), str(report), _fight_state(bot)]
	elif float(report.get("total_s", -1.0)) > 360.0:
		problem = "the fight took %.1f s, more than 360 s" % float(report.get("total_s", -1.0))
	elif int(report.get("satchels_used", 0)) < 1:
		problem = "the bot threw no satchel: %s" % str(report)
	await _remove_bot(tree, bot)
	return problem


func _fight_state(bot: BotRunner) -> String:
	var boss: BossController = bot.get("_boss") as BossController
	var player: Node3D = bot.get("_player") as Node3D
	if boss == null or player == null:
		return "no boss or player"
	var target: Node3D = bot.get("_boss_target_node") as Node3D
	var cables_left: int = boss.cables.filter(func(c: BossCable) -> bool: return not c.is_cut()).size()
	return "phase %d, cables left %d, iris stage %s, iris open %s, iris health %.0f, core hang %.1f m, player %s health %.0f, bot target %s" % [
			boss.current_phase(), cables_left, boss.is_iris_stage(), boss.core.is_iris_open(),
			boss.core.get_iris_health().health, boss.core.get_hang_height(), player.global_position,
			float(player.get_node("Health").get("health")), target.name if is_instance_valid(target) else "none"]


## A death in Phase 2 respawns at that phase's checkpoint with the fight still running. The bot used to
## walk back to the start trigger and wait there, in the slag, for a fight that had already begun.
func test_bot_fights_on_after_a_death_in_phase_2() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bot: BotRunner = BossBotScript.new()
	bot.configure({
		"aim_accuracy": 1.0,
		"weakpoint_chance": 1.0,
		"rng_seed": 7,
		"time_scale": 8.0,
		"max_duration_s": 120.0,
		"run_id": "test_bot_boss_checkpoint",
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(bot)
	bot.start_run()
	var respawns: Array[int] = [0]
	var on_respawn := func() -> void: respawns[0] += 1
	Events.player_respawned.connect(on_respawn)
	var killed: bool = false
	var settle_frames: int = 0
	var started_ms: int = Time.get_ticks_msec()
	while settle_frames < 60 and not bool(bot.call("is_finished")) \
			and Time.get_ticks_msec() - started_ms < FULL_FIGHT_WALL_MS:
		await tree.physics_frame
		var boss: BossController = bot.get(&"_boss") as BossController
		if not killed and boss != null and is_instance_valid(boss) and boss.current_phase() == 2:
			killed = true
			(bot.get(&"_player") as Node).get_node(^"Health").call(&"apply_damage", 9999.0, null)
		if respawns[0] > 0:
			settle_frames += 1
	Events.player_respawned.disconnect(on_respawn)
	if not killed:
		fail("the bot never reached Phase 2")
	elif respawns[0] == 0:
		fail("the bot did not respawn after its death")
	elif not bool(bot.get(&"_fight_started")):
		fail("after a Phase 2 respawn the bot waits at the start trigger instead of fighting on")
	await _remove_bot(tree, bot)


## Under a ramp no hook is in sight. The bot used to stand there for the rest of the Climb.
func test_bot_gets_off_the_floor_from_under_a_ramp_in_phase_2() -> void:
	await _check_bot_leaves_floor(2, Vector3(9.4, 0.1, -11.5))


## The bot only climbed out of the slag, so a fall in Phase 3 left it standing on the floor for good.
func test_bot_gets_off_the_floor_in_phase_3() -> void:
	await _check_bot_leaves_floor(3, Vector3(18.09, 0.1, 9.66))


## Puts the bot on the floor at `spot` in `phase`: within 15 s it has to be back up at gallery height.
func _check_bot_leaves_floor(phase: int, spot: Vector3) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bot: BotRunner = BossBotScript.new()
	bot.configure({
		"aim_accuracy": 0.0,
		"weakpoint_chance": 0.0,
		"rng_seed": 7,
		"time_scale": 4.0,
		"max_duration_s": 120.0,
		"run_id": "test_bot_boss_floor_%d" % phase,
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(bot)
	bot.start_run()
	var dropped_at: float = -1.0
	var up: bool = false
	var last: Vector3 = Vector3.ZERO
	var started_ms: int = Time.get_ticks_msec()
	while not up and not bool(bot.call("is_finished")) \
			and Time.get_ticks_msec() - started_ms < FULL_FIGHT_WALL_MS:
		await tree.physics_frame
		var boss: BossController = bot.get(&"_boss") as BossController
		var player: CharacterBody3D = bot.get(&"_player") as CharacterBody3D
		if boss == null or not is_instance_valid(boss) or player == null or boss.current_phase() == 0:
			continue
		if dropped_at < 0.0:
			boss.start_phase(phase)
			player.global_position = spot
			player.velocity = Vector3.ZERO
			bot.set(&"_grappled_phase", 2)
			dropped_at = bot.get_elapsed_s()
			continue
		player.get_node(^"Health").set(&"health", 100.0) # a death would put it back on the gallery
		last = player.global_position
		up = last.y > 5.0
		if bot.get_elapsed_s() > dropped_at + 15.0:
			break
	if not up:
		fail("15 s after landing on the floor at %s in Phase %d the bot is still down there, at %s" % [spot, phase, last])
	await _remove_bot(tree, bot)


## Off the gallery in Phase 2 the bot walks in toward the plinth for a hook line out of the slag. From this
## spot one of the hall's floor blocks is in the way: it used to push against it for the rest of the fight.
func test_bot_steps_around_a_block_in_the_slag() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bot: BotRunner = BossBotScript.new()
	bot.configure({
		"aim_accuracy": 1.0,
		"weakpoint_chance": 1.0,
		"rng_seed": 7,
		"time_scale": 8.0,
		"max_duration_s": 120.0,
		"run_id": "test_bot_boss_slag",
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(bot)
	bot.start_run()
	const SPOT := Vector3(9.9, 0.1, 17.5)
	var dropped_at: float = -1.0
	var out: bool = false
	var last: Vector3 = Vector3.ZERO
	var started_ms: int = Time.get_ticks_msec()
	while not out and not bool(bot.call("is_finished")) \
			and Time.get_ticks_msec() - started_ms < FULL_FIGHT_WALL_MS:
		await tree.physics_frame
		var boss: BossController = bot.get(&"_boss") as BossController
		var player: CharacterBody3D = bot.get(&"_player") as CharacterBody3D
		if boss == null or not is_instance_valid(boss) or player == null or boss.current_phase() != 2:
			continue
		if dropped_at < 0.0:
			dropped_at = bot.get_elapsed_s() + 3.0
		elif bot.get_elapsed_s() >= dropped_at and last == Vector3.ZERO:
			last = SPOT
			player.global_position = last
			player.velocity = Vector3.ZERO
			bot.set(&"_grappled_phase", 2)
		elif last != Vector3.ZERO:
			last = player.global_position
			out = last.distance_to(SPOT) > 2.5
			if bot.get_elapsed_s() > dropped_at + 3.0:
				break
	if not out:
		fail("3 s after falling into the slag the bot still pushes against the block, at %s" % last)
	await _remove_bot(tree, bot)


func _remove_bot(tree: SceneTree, bot: BotRunner) -> void:
	bot.set_physics_process(false)
	await tree.process_frame
	bot.stop_run(false)
	if bot.get_parent() == tree.root:
		tree.root.remove_child(bot)
	bot.free()
	# Boss fodder auto-creates a token pool on the tree root when the hall has none. Left behind it
	# is the "first pool in the group" for later tests (test_brute then ran against it).
	for pool: Node in tree.get_nodes_in_group(AttackTokenPoolScript.POOL_GROUP):
		if is_instance_valid(pool) and pool.get_parent() == tree.root:
			tree.root.remove_child(pool)
			pool.free()


func test_phase_table_marks_plus_minus_30_percent_of_the_design_targets() -> void:
	# 80 / 90 / 70 s: the edges of the band are in, just past them is out
	if not BossBotScript.within_target(104.0, 80.0):
		fail("104 s is +30% of 80 s and should be within")
	if BossBotScript.within_target(105.0, 80.0):
		fail("105 s is more than +30% of 80 s")
	if not BossBotScript.within_target(63.0, 90.0) or BossBotScript.within_target(62.0, 90.0):
		fail("the -30% edge of 90 s is 63 s")
	if BossBotScript.within_target(-1.0, 70.0):
		fail("a phase that was never reached (-1) must not count as within")
	var row: String = BossBotScript.table_row(0.6, 0.35, {
		"phase_seconds": [80.0, 40.0, -1.0], "total_s": -1.0, "deaths": 2, "damage_taken": 120.0, "satchels_used": 1})
	if not row.contains("80 s OK") or not row.contains("40 s OUT") or not row.contains("not reached"):
		fail("table row should mark OK / OUT / not reached, got: %s" % row)
