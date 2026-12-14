extends RefCounted
## Headless tests for the whole final-boss fight (Task #565, #1984): the heart instanced in the hall,
## the shared attack tokens, the Phase 2/3 checkpoints, and the boss bot playing the assembled boss
## stage (`levels/boss/boss_stage.tscn`) from the door to the title with a death in every phase. The bot
## hurts the boss only with the player's own guns and satchels.

const STAGE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const BOSS_STAGE_PATH := "res://levels/boss/boss_stage.tscn"
const BossBotScript := preload("res://tools/bot/boss_bot.gd")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
## Wall-clock cap on one whole run (about 2 to 4 minutes on a laptop at time scale 8).
const FIGHT_WALL_MS := 600000
const HeartScene := preload("res://enemies/boss/boss_heart.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_stage_instances_the_heart_on_its_sockets_and_begins_on_drop_in() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var heart: BossController = stage.get_heart()
	if heart == null:
		fail("the stage has no heart")
		_cleanup(tree, stage)
		return
	if heart.get_parent() != stage:
		fail("the heart must sit in the stage")
	if stage.get_boss_anchor().get_child_count() != 0:
		fail("BossAnchor must stay an empty marker")
	if heart.global_position.distance_to(stage.get_boss_anchor().global_position) > 0.01:
		fail("the heart is not at BossAnchor")
	var sockets: Array[Marker3D] = stage.get_wall_sockets()
	var anchors: Array[Marker3D] = stage.get_ring_anchors()
	for i: int in 4:
		if heart.arms[i].global_position.distance_to(sockets[i].global_position) > 0.05:
			fail("Arm%d is not in %s" % [i, sockets[i].name])
		var cable_flat := Vector2(heart.cables[i].global_position.x, heart.cables[i].global_position.z)
		var anchor_flat := Vector2(anchors[i].global_position.x, anchors[i].global_position.z)
		if cable_flat.distance_to(anchor_flat) > 0.05:
			fail("Cable%d is not under %s" % [i, anchors[i].name])
		if absf(heart.cables[i].global_position.y - stage.global_position.y) > 0.05:
			fail("Cable%d does not stand on the floor" % i)
	if heart.current_phase() != 0:
		fail("the fight started before the player dropped in")
	var started: Array[int] = [0]
	Events.boss_started.connect(func(_w: Array[int]) -> void: started[0] += 1, CONNECT_ONE_SHOT)
	stage.begin_fight(stage.get_node("Player"))
	if heart.current_phase() != 1 or started[0] != 1:
		fail("begin_fight must start Phase 1 once (phase %d, started %d)" % [heart.current_phase(), started[0]])
	if stage.get_phase() != 1:
		fail("the stage was not told Phase 1")
	_cleanup(tree, stage)


func test_boss_attacks_wait_for_the_shared_attack_tokens() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pool := AttackTokenPool.new()
	pool.name = "AttackTokenPool"
	tree.root.add_child(pool)
	pool.clear_all()
	var fodder: Array[Node3D] = []
	for _i: int in range(Tune.data.enemy_attack_tokens_melee):
		var n := Node3D.new()
		tree.root.add_child(n)
		if not pool.request_token(n, AttackTokenPool.AttackKind.MELEE):
			fail("test setup: no melee token for the fodder")
		fodder.append(n)
	var heart: BossController = _make_heart(tree)
	await _ticks(tree, 2)
	heart.begin()
	for _i: int in range(25):
		heart.advance(0.1)
	if heart.arms_attacking() != 0:
		fail("an arm attacked while the fodder held every melee token")
	pool.release_token(fodder[0])
	for _i: int in range(30):
		heart.advance(0.1)
	if heart.arms_attacking() == 0 and not _arm_attacked_or_recovering(heart):
		fail("a free melee token did not let an arm attack")
	if pool.active_count(AttackTokenPool.AttackKind.MELEE) > Tune.data.enemy_attack_tokens_melee:
		fail("boss and fodder together went over the melee cap")
	# nothing held for ever: once the fight stops, the arms give their tokens back
	for arm: BossArm in heart.arms:
		arm.set_active(false)
	heart.advance(0.1)
	if pool.has_token(heart.arms[0]) or pool.has_token(heart.arms[1]):
		fail("an idle arm still holds a token")
	for n: Node3D in fodder:
		pool.release_token(n)
		n.queue_free()
	_free(heart)
	tree.root.remove_child(pool)
	pool.free()


func test_phase_2_and_3_checkpoints_restore_health_ammo_and_a_satchel() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	var heart: BossController = stage.get_heart()
	heart.auto_advance = false
	var player: Node3D = stage.get_node("Player")
	var health: Node = player.get_node("Health")
	var satchel: Node = player.get_node("Abilities/Satchel")
	var gun: Node = player.get_node("Camera/MultiF")
	# a fresh death screen so a restart respawns at once (contract `restart`)
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	tree.root.add_child(screen)
	stage.begin_fight(player)
	await _ticks(tree, 2)
	health.apply_damage(30.0, null)
	satchel.set_satchel_count(0)
	heart.start_phase(2) # the checkpoint for Phase 2 is saved here
	var saved_health: float = health.health
	if satchel.get_satchel_count() < 1:
		fail("the checkpoint must hold at least 1 satchel, got %d" % satchel.get_satchel_count())
	var saved_ammo: Dictionary = gun.ammo_snapshot()
	# play on, then die
	satchel.set_satchel_count(0)
	var empty: Dictionary = {}
	for id: StringName in saved_ammo:
		empty[id] = Vector2i(0, 0)
	gun.restore_ammo(empty)
	health.apply_damage(1000.0, null)
	if not health.is_dead:
		fail("test setup: the player did not die")
	Events.restart_requested.emit()
	await _ticks(tree, 3)
	if health.is_dead:
		fail("the player did not respawn")
	if absf(health.health - saved_health) > 0.01:
		fail("health after respawn %.1f, phase-start health was %.1f" % [health.health, saved_health])
	if satchel.get_satchel_count() < 1:
		fail("respawned with no satchel")
	if int(gun.ammo_snapshot()[&"rifle"].y) < int(saved_ammo[&"rifle"].y):
		fail("rifle reserve was not restored to the phase-start amount")
	if heart.current_phase() != 2 or stage.get_phase() != 2 or not stage.is_fight_active():
		fail("the fight must resume in Phase 2 (heart %d, stage %d, active %s)"
				% [heart.current_phase(), stage.get_phase(), str(stage.is_fight_active())])
	if not stage.is_slag_active():
		fail("Phase 2 must be flooded again after the checkpoint")
	if not stage.get_entry_shutter().is_locked():
		fail("the entry shutter must stay shut through a checkpoint")
	var rim: Node3D = stage.get_satchel_station()
	if rim != null and Vector2(player.global_position.x, player.global_position.z) \
			.distance_to(Vector2(rim.global_position.x, rim.global_position.z)) > 3.0:
		fail("the respawn should be on the rim by the satchel station")
	# Phase 3 gets its own checkpoint
	heart.start_phase(3)
	if heart.checkpoint_phase() != 3:
		fail("Phase 3 should become the checkpoint")
	screen.queue_free()
	_cleanup(tree, stage)


## The fight as the game runs it: drop in, Strip, Climb, Cut, iris, with a death in each phase, then
## the ending, the credits and the title with no input.
func test_the_boss_is_beaten_from_the_door_with_a_death_in_each_phase_and_ends_at_the_title() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# the question is "can it be finished", not survival (the balance table measures that): only the
	# forced deaths below, never a lucky hit, may restart a phase
	var saved_max_health: float = Tune.data.player_max_health
	Tune.data.player_max_health = 5000.0
	var bot: BossBot = BossBotScript.new()
	bot.hall_scene = BOSS_STAGE_PATH
	bot.configure({
		"aim_accuracy": 1.0, "weakpoint_chance": 1.0, "reaction_time_s": 0.1, "rng_seed": 1984,
		"time_scale": 8.0, "max_duration_s": 600.0, "run_id": "test_boss_playthrough",
		"auto_start": false, "quit_on_finish": false,
	})
	tree.root.add_child(bot)
	var completed: Array[int] = [0]
	var on_completed := func(id: StringName, _t: float) -> void:
		if id == &"boss":
			completed[0] += 1
	Events.level_completed.connect(on_completed)
	bot.start_run()
	var stage: Node = bot.get(&"_world_root")
	# shorter holds than the game's, so the test does not sit through them
	stage.set(&"ending_hold_s", 1.0)
	stage.set(&"credits_scroll_px_s", 3000.0)
	stage.set(&"credits_end_hold_s", 0.5)
	var ending: EndingScreen = stage.get_node(^"EndingScreen")
	ending.allow_scene_change = false
	var to_menu: Array[int] = [0]
	ending.main_menu_requested.connect(func() -> void: to_menu[0] += 1)

	var died_in: Dictionary = {}
	var last_phase: int = 0
	var phase_start_s: Dictionary = {}
	var phase_end_s: Dictionary = {}
	var awaiting_retry: int = 0
	var charge_at_death: int = 0
	var started_ms: int = Time.get_ticks_msec()
	while not bot.is_finished() and Time.get_ticks_msec() - started_ms < FIGHT_WALL_MS:
		await tree.physics_frame
		var boss: BossController = bot.get(&"_boss") as BossController
		var player: Node3D = bot.get_player()
		if boss == null or not is_instance_valid(boss) or player == null:
			continue
		var health: Node = player.get_node(^"Health")
		var phase: int = boss.current_phase()
		var now: float = bot.get_elapsed_s()
		if phase != last_phase:
			last_phase = phase
			if phase >= 1 and not phase_start_s.has(phase):
				phase_start_s[phase] = now
			if phase >= 2 and not phase_end_s.has(phase - 1):
				phase_end_s[phase - 1] = now
		if awaiting_retry > 0:
			if not bool(health.get(&"is_dead")) and phase == awaiting_retry \
					and bool(stage.get_node(^"BossHall").call(&"is_fight_active")):
				_check_clean_retry(stage, boss, player, awaiting_retry, charge_at_death)
				awaiting_retry = 0
			continue
		if phase >= 1 and phase <= 3 and not died_in.has(phase) and not boss.is_in_window() \
				and boss.remaining_in_phase(phase) < BossController.WEAKPOINTS_PER_PHASE[phase - 1]:
			died_in[phase] = now
			awaiting_retry = phase
			charge_at_death = _live_charge_id(player)
			health.call(&"apply_damage", 1.0e7, null)
			if not bool(health.get(&"is_dead")):
				fail("phase %d: the forced death did not kill the player" % phase)

	if not bot.is_finished():
		fail("the run hit the wall clock at sim %.1f s" % bot.get_elapsed_s())
	var report: Dictionary = bot.get_last_telemetry().get("boss", {}) as Dictionary
	if not bool(report.get("defeated", false)):
		fail("the boss was not beaten: %s" % str(report))
	if bot.entry_fallbacks > 0:
		fail("walking in from the door did not start the fight (%d times)" % bot.entry_fallbacks)
	for p: int in [1, 2, 3]:
		if not died_in.has(p):
			fail("the run never died in Phase %d" % p)
	if awaiting_retry > 0:
		fail("Phase %d never came back after the death" % awaiting_retry)
	phase_end_s[3] = bot.get_elapsed_s()
	for p: int in [1, 2, 3]:
		if phase_start_s.has(p) and phase_end_s.has(p):
			print("[playthrough] phase %d: %.1f s of game time (one death and retry included)"
					% [p, phase_end_s[p] - phase_start_s[p]])
	print("[playthrough] fight %.1f s of game time, %s" % [bot.get_elapsed_s(), str(report)])

	# nothing is pressed from here on: ending card, credits, title
	bot.set_physics_process(false)
	var seen_credits: bool = false
	var wait_from: int = Time.get_ticks_msec()
	while to_menu[0] == 0 and Time.get_ticks_msec() - wait_from < 120000:
		await tree.process_frame
		if ending.get_credits_screen().visible:
			seen_credits = true
	if completed[0] != 1:
		fail("level_completed(&\"boss\") fired %d times" % completed[0])
	if not seen_credits:
		fail("the credits never came up by themselves")
	if to_menu[0] != 1:
		fail("the return to the title never came by itself")

	Events.level_completed.disconnect(on_completed)
	Tune.data.player_max_health = saved_max_health
	tree.paused = false
	bot.stop_run(false)
	tree.root.remove_child(bot)
	bot.free()
	for pool: Node in tree.get_nodes_in_group(AttackTokenPoolScript.POOL_GROUP):
		if is_instance_valid(pool) and pool.get_parent() == tree.root:
			tree.root.remove_child(pool)
			pool.free()


func _live_charge_id(player: Node3D) -> int:
	var charge: Object = player.get_node(^"Abilities/Satchel").call(&"get_live_charge")
	return charge.get_instance_id() if charge != null else 0


## The first frame of a retry in `phase`: weakpoints, arms, cables, hazards, ammo and music as new.
func _check_clean_retry(stage: Node, boss: BossController, player: Node3D, phase: int, charge_at_death: int) -> void:
	var hall: BossHeartStage = stage.get_node(^"BossHall")
	var where: String = "retry in phase %d: " % phase
	if boss.remaining_in_phase(phase) != BossController.WEAKPOINTS_PER_PHASE[phase - 1]:
		fail(where + "%d weakpoints left" % boss.remaining_in_phase(phase))
	for arm: BossArm in boss.arms:
		if arm.is_destroyed() != (phase > 1) or arm.is_attacking():
			fail(where + "%s destroyed %s attacking %s" % [arm.part_id, arm.is_destroyed(), arm.is_attacking()])
	for cable: BossCable in boss.cables:
		if cable.is_cut() or cable.is_lashing():
			fail(where + "%s cut %s lashing %s" % [cable.part_id, cable.is_cut(), cable.is_lashing()])
	if phase == 2:
		for i: int in 3:
			if boss.core.get_valve_health(i).health <= 0.0:
				fail(where + "valve %d still broken" % i)
	if phase == 3 and boss.core.is_iris_open():
		fail(where + "the iris is open")
	if boss.core.is_attacking() or boss.core.is_swinging():
		fail(where + "the core is mid-attack")
	for node: Node in boss.get_children():
		if node is BossPlasmaBolt and not node.is_queued_for_deletion():
			fail(where + "a plasma bolt is still in flight")
	if hall.is_slag_active() != (phase == 2):
		fail(where + "slag active %s" % hall.is_slag_active())
	if not hall.get_entry_shutter().is_locked():
		fail(where + "the entry is open during the fight")
	var gun: Node = player.get_node(^"Camera/MultiF")
	var ammo: Dictionary = gun.call(&"ammo_snapshot")
	for mode: StringName in [&"rifle", &"volley"]:
		if ammo[mode].x + ammo[mode].y <= 0:
			fail(where + "no %s ammo" % mode)
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	# The bot may throw a new charge in the very frame the fight is back: that one counts as the satchel it was
	# given, and only the old one must be gone.
	var live_charge: int = _live_charge_id(player)
	var thrown_since: int = 1 if live_charge != 0 and live_charge != charge_at_death else 0
	if phase >= 2 and int(satchel.call(&"get_satchel_count")) + thrown_since < 1:
		fail(where + "no satchel")
	if charge_at_death != 0 and (live_charge == charge_at_death or is_instance_id_valid(charge_at_death)):
		fail(where + "a satchel charge from before the death is still out")
	var music: Node = hall.get_node(^"BossMusic")
	var layers: Array[StringName] = music.call(&"get_active_layers")
	if phase == 1:
		if not layers.has(&"boss_p1_horn"):
			fail(where + "music layers %s" % str(layers))
	else:
		var want: StringName = &"boss_p2" if phase == 2 else &"boss_p3"
		if layers.size() != 1 or layers[0] != want:
			fail(where + "music layers %s, expected %s" % [str(layers), want])


# --- helpers ---------------------------------------------------------------------------------

class Victim:
	extends Node3D
	var taken: float = 0.0

	func apply_damage(amount: float, _source: Node) -> void:
		taken += amount


func _make_victim(tree: SceneTree) -> Victim:
	var v := Victim.new()
	tree.root.add_child(v)
	return v


func _arm_attacked_or_recovering(heart: BossController) -> bool:
	for arm: BossArm in heart.arms:
		if arm.current_kind != &"":
			return true
	return false


func _make_heart(tree: SceneTree) -> BossController:
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	tree.root.add_child(heart)
	return heart


func _free(heart: Node) -> void:
	heart.get_parent().remove_child(heart)
	heart.free()


func _load_stage(tree: SceneTree) -> BossHeartStage:
	var packed: PackedScene = load(STAGE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % STAGE_PATH)
		return null
	var inst: BossHeartStage = packed.instantiate() as BossHeartStage
	if inst == null:
		fail("root is not a BossHeartStage")
		return null
	tree.root.add_child(inst)
	await _ticks(tree, 4)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
