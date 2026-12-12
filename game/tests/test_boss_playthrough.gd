extends RefCounted
## Headless tests for the whole final-boss fight in Level 5's boss stage (Task #565): the heart
## instanced in the stage, the Phase 2 floor saws, the shared attack tokens, the Phase 2/3 checkpoints,
## and a scripted bot that plays Strip, Climb and Cut to the iris finish while logging each phase's
## length against the 80 / 90 / 70 s targets (design/BALANCE.md pass reads the `[boss-timing]` lines).

const STAGE_PATH := "res://levels/level5/l5_boss_heart.tscn"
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


func test_petals_become_floor_saws_that_cut_and_break() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var victim := _make_victim(tree)
	var heart: BossController = _make_heart(tree)
	heart.begin(victim)
	heart.start_phase(2)
	if heart.saws.size() != 4 or heart.live_saws() != 4:
		fail("Phase 2 should turn the 4 petals into 4 saws, got %d" % heart.saws.size())
		_free(heart)
		return
	var saw: BossFloorSaw = heart.saws[0]
	if saw.is_active():
		fail("a saw cuts the moment it lands (no wind-up)")
	victim.global_position = saw.global_position
	heart.advance(0.1)
	if victim.taken > 0.0:
		fail("the winding-up saw hurt the player")
	for _i: int in range(30):
		heart.advance(0.1)
	if not saw.is_active():
		fail("the saw never spun up")
	# the saw circles, so stand where it is now
	victim.global_position = saw.global_position
	victim.taken = 0.0
	heart.advance(0.25)
	if victim.taken <= 0.0:
		fail("a player on the saw was not cut")
	victim.global_position = saw.global_position + Vector3(0.0, 1.4, 0.0)
	victim.taken = 0.0
	heart.advance(0.25)
	if victim.taken > 0.0:
		fail("a jump did not clear the saw")
	victim.global_position = saw.global_position + Vector3(saw.blade_radius_m + 1.5, 0.0, 0.0)
	victim.taken = 0.0
	heart.advance(0.25)
	if victim.taken > 0.0:
		fail("standing clear of the blade still cut")
	var before: float = saw.get_angle()
	heart.advance(1.0)
	if is_equal_approx(before, saw.get_angle()):
		fail("the saw does not circle the floor ring")
	# a satchel blast (peak 80 at the centre) breaks it
	saw.apply_damage(Tune.data.satchel_damage, null)
	if not saw.is_broken() or heart.live_saws() != 3:
		fail("a satchel blast should break a saw")
	heart.start_phase(3)
	if heart.live_saws() != 0 or not heart.saws.is_empty():
		fail("the saws must be gone in Phase 3")
	victim.queue_free()
	_free(heart)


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
	if heart.live_saws() != 4:
		fail("the saws must be back after the checkpoint (%d)" % heart.live_saws())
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


func test_bot_plays_the_whole_fight_and_logs_phase_lengths() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	var heart: BossController = stage.get_heart()
	heart.auto_advance = false
	var player: Node3D = stage.get_node("Player")
	var seen: Array[int] = []
	var defeated: Array[int] = [0]
	Events.boss_phase_changed.connect(func(p: int) -> void: seen.append(p))
	Events.boss_defeated.connect(func() -> void: defeated[0] += 1, CONNECT_ONE_SHOT)
	stage.begin_fight(player)
	# The bot: ~96 raw weakpoint damage per second (a rifle at 80% accuracy), x2.5 on a weakpoint, plus
	# the time to get to each target (a climb in Phase 2, hooks in Phase 3).
	var travel: Array[float] = [6.0, 15.0, 10.0]
	var raw_dps: float = 96.0
	var weak_dps: float = raw_dps * Tune.data.weakpoint_multiplier
	var hp: Array[float] = [Tune.data.boss_joint_hp, Tune.data.boss_valve_hp, Tune.data.boss_anchor_hp]
	var work_left: float = -1.0
	var dt: float = 0.1
	var t: float = 0.0
	var last_phase: int = 0
	while heart.current_phase() != 4 and t < 600.0:
		t += dt
		stage.step(dt)
		heart.advance(dt)
		var phase: int = heart.current_phase()
		if phase != last_phase:
			last_phase = phase
			work_left = -1.0
		if phase < 1 or phase > 3:
			continue
		if heart.is_in_window():
			continue # the next phase's targets glow, the bot catches its breath
		if phase == 3 and heart.is_iris_stage():
			if heart.core.is_iris_open():
				if work_left < 0.0:
					work_left = Tune.data.boss_iris_hp / weak_dps
				work_left -= dt
				if work_left <= 0.0:
					heart.core.kill_iris()
			else:
				work_left = -1.0
			continue
		if heart.remaining_in_phase(phase) <= 0:
			continue
		if work_left < 0.0:
			work_left = travel[phase - 1] + hp[phase - 1] / weak_dps
		work_left -= dt
		if work_left > 0.0:
			continue
		work_left = -1.0
		match phase:
			1:
				for arm: BossArm in heart.arms:
					if not arm.is_destroyed():
						arm.kill_weakpoint()
						break
			2:
				for i: int in 3:
					if heart.core.get_valve_health(i).health > 0.0:
						heart.core.kill_valve(i)
						break
			3:
				for cable: BossCable in heart.cables:
					if not cable.is_cut():
						cable.kill_weakpoint()
						break
	if heart.current_phase() != 4 or defeated[0] != 1:
		fail("the bot did not finish the fight (phase %d, %.0f s)" % [heart.current_phase(), t])
	for want: int in [1, 2, 3, 4]:
		if not seen.has(want):
			fail("Phase %d never started" % want)
	if heart.phase_log.size() != 3:
		fail("expected 3 timed phases, got %d" % heart.phase_log.size())
	var total: float = 0.0
	for entry: Dictionary in heart.phase_log:
		if float(entry["seconds"]) <= 0.0:
			fail("phase %d took no time" % int(entry["phase"]))
		total += float(entry["seconds"])
	print("[boss-timing] bot total %.1f s over phases (targets 80 / 90 / 70 s = 240 s)" % total)
	if stage.get_entry_shutter().is_locked() or stage.is_fight_active():
		fail("the fight must end and open the exit when the boss dies")
	_cleanup(tree, stage)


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
