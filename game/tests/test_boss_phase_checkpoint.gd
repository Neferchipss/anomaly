extends RefCounted
## Task #832: dying in the boss fight puts you back in the boss hall at the phase you reached, with
## the shutter shut; a death in Phase 1 resets the stage. Real hall, its own heart and player, the
## real death-screen restart, and the fight started by walking into the trigger.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const ARENA_ID := &"l5_boss_heart"
## The hall is 56 m across (#448).
const HALL_R := 28.0

var _failed: Array[String] = []
var _started: Array[StringName] = []
var _cleared: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_phase_2_and_3_deaths_resume_in_the_hall() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# connected before the stage loads, so the log shows the real order of the signals
	var on_restart := func() -> void: print("[832] restart_requested")
	var on_respawn := func() -> void: print("[832] player_respawned")
	Events.restart_requested.connect(on_restart)
	Events.player_respawned.connect(on_respawn)
	_listen()
	var screen: Node = _death_screen(tree)
	var stage: BossHeartStage = await _load_stage(tree)
	if stage != null:
		await _walk_in(tree, stage)
		var heart: BossController = stage.get_heart()
		var satchel: Node = stage.get_node("Player/Abilities/Satchel")
		for phase: int in [2, 3]:
			heart.start_phase(phase)
			await _ticks(tree, 2)
			satchel.set_satchel_count(0)
			await _die_and_restart(tree, stage)
			_check_resumed(stage, phase)
		if _started != ([ARENA_ID] as Array[StringName]):
			fail("arena_started should fire once per fight with %s, got %s" % [ARENA_ID, _started])
		var counter := stage.get_node("HUD").find_child("EnemyCounter", true, false) as Control
		heart.start_phase(4) # the Heart dies
		await _ticks(tree, 2)
		if _cleared != ([ARENA_ID] as Array[StringName]):
			fail("the end of the fight should clear the arena once, got %s" % [_cleared])
		if counter == null:
			fail("the HUD has no enemy counter to check")
		elif counter.visible:
			fail("the enemy counter must not show up after the Heart dies")
	Events.restart_requested.disconnect(on_restart)
	Events.player_respawned.disconnect(on_respawn)
	await _finish(tree, stage, screen)


func test_phase_1_death_resets_the_stage() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_listen()
	var screen: Node = _death_screen(tree)
	var stage: BossHeartStage = await _load_stage(tree)
	if stage != null:
		await _walk_in(tree, stage)
		var player: Node3D = stage.get_node("Player")
		player.global_position = Vector3(10.0, 6.5, 24.0) # away from the entry
		await _ticks(tree, 4)
		var health: Node = player.get_node("Health")
		health.apply_damage(9999.0, null)
		await _ticks(tree, 2)
		var at_reset: Array = []
		var on_respawn := func() -> void:
			at_reset.append_array([stage.get_phase(), stage.is_fight_active(), stage.get_entry_shutter().is_locked()])
		Events.player_respawned.connect(on_respawn)
		Events.restart_requested.emit()
		Events.player_respawned.disconnect(on_respawn)
		if at_reset != [0, false, false]:
			fail("a Phase 1 death must reset the stage and unseal it, got [phase, active, locked] %s" % [at_reset])
		# the respawn is just inside the entry, so the fight starts over from Phase 1
		await _ticks(tree, 10)
		_check_inside(stage)
		if stage.get_phase() != 1 or not stage.is_fight_active() or not stage.get_entry_shutter().is_locked():
			fail("the fight should start over in Phase 1 (phase %d, active %s)"
					% [stage.get_phase(), stage.is_fight_active()])
		if _started != ([ARENA_ID, ARENA_ID] as Array[StringName]):
			fail("one arena_started per fight attempt expected, got %s" % [_started])
	await _finish(tree, stage, screen)


## The respawn point is on the fight trigger, so a death there never "enters" it again.
func test_phase_1_death_on_the_trigger_starts_over() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_listen()
	var screen: Node = _death_screen(tree)
	var stage: BossHeartStage = await _load_stage(tree)
	if stage != null:
		await _walk_in(tree, stage)
		await _die_and_restart(tree, stage)
		await _ticks(tree, 6)
		if stage.get_phase() != 1 or not stage.is_fight_active() or not stage.get_entry_shutter().is_locked():
			fail("a death on the trigger must start the fight over (phase %d, active %s)"
					% [stage.get_phase(), stage.is_fight_active()])
	await _finish(tree, stage, screen)


func _check_resumed(stage: BossHeartStage, phase: int) -> void:
	var label := "Phase %d death" % phase
	var health: Node = stage.get_node("Player/Health")
	if health.is_dead:
		fail("%s: still dead" % label)
	if stage.get_heart().current_phase() != phase or stage.get_phase() != phase or not stage.is_fight_active():
		fail("%s: heart %d, stage %d, active %s" % [label, stage.get_heart().current_phase(),
				stage.get_phase(), stage.is_fight_active()])
	if not stage.get_entry_shutter().is_locked():
		fail("%s: the shutter opened" % label)
	if stage.is_slag_active() != (phase == 2):
		fail("%s: slag %s" % [label, stage.is_slag_active()])
	if int(stage.get_node("Player/Abilities/Satchel").get_satchel_count()) < 1:
		fail("%s: respawned with no satchel" % label)
	_check_inside(stage)


func _check_inside(stage: BossHeartStage) -> void:
	var p: Vector3 = (stage.get_node("Player") as Node3D).global_position
	if Vector2(p.x, p.z).length() > HALL_R or p.y < 0.0:
		fail("the player is not inside the boss hall: %s" % p)


func _die_and_restart(tree: SceneTree, stage: BossHeartStage) -> void:
	var health: Node = stage.get_node("Player/Health")
	health.apply_damage(9999.0, null)
	if not health.is_dead:
		fail("the player did not die")
	await _ticks(tree, 2)
	Events.restart_requested.emit()
	await _ticks(tree, 4)


## Puts the player on the fight trigger, so the stage starts the fight itself.
func _walk_in(tree: SceneTree, stage: BossHeartStage) -> void:
	var player: Node3D = stage.get_node("Player")
	var trigger: Node3D = stage.get_node("FightTrigger")
	player.global_position = trigger.global_position + Vector3(0.0, -1.4, 0.0)
	await _ticks(tree, 6)
	if not stage.is_fight_active():
		fail("walking into the trigger did not start the fight")
	stage.get_heart().auto_advance = false


func _listen() -> void:
	_started.clear()
	_cleared.clear()
	Events.arena_started.connect(_on_started)
	Events.arena_cleared.connect(_on_cleared)


func _on_started(id: StringName) -> void:
	_started.append(id)


func _on_cleared(id: StringName) -> void:
	_cleared.append(id)


## A death screen in the tree makes `Events.restart_requested` the restart, as in the real level.
func _death_screen(tree: SceneTree) -> Node:
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	tree.root.add_child(screen)
	return screen


func _load_stage(tree: SceneTree) -> BossHeartStage:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return null
	var stage := packed.instantiate() as BossHeartStage
	tree.root.add_child(stage)
	stage.set_process(false) # no slag bites or geysers: the test kills the player itself
	await _ticks(tree, 4)
	return stage


func _finish(tree: SceneTree, stage: BossHeartStage, screen: Node) -> void:
	Events.arena_started.disconnect(_on_started)
	Events.arena_cleared.disconnect(_on_cleared)
	screen.free()
	if stage != null:
		tree.root.remove_child(stage)
		stage.free()
	for pool: Node in tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		pool.free()
	await _ticks(tree, 2)


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
