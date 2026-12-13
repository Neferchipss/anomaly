extends RefCounted
## #1512: the boss fight as its own stage. `levels/boss/boss_stage.tscn` is the Heart hall with one Player
## and HUD, the death, clear and ending screens, the boss music and the full kit; boss checkpoints work
## there, and killing the Heart emits `level_completed(&"boss", t)` once.

const SCENE_PATH := "res://levels/boss/boss_stage.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_stage_has_one_of_each_piece_and_the_full_kit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node = await _load_stage(tree)
	if stage == null:
		return
	for type: String in ["Player", "HUD", "DeathScreen", "LevelClearScreen", "EndingScreen", "BossMusic"]:
		var found: int = _count(stage, type)
		if found != 1:
			fail("expected exactly one %s, found %d" % [type, found])
	var unlocks: ToolUnlocks = stage.get_node("BossHall/Player/ToolUnlocks") as ToolUnlocks
	for tool: StringName in ToolUnlocks.ALL:
		if not unlocks.is_unlocked(tool):
			fail("the boss stage must start with %s" % tool)
	await _finish(tree, stage, null)


func test_phase_2_death_resumes_in_the_hall() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	var stage: Node = await _load_stage(tree)
	if stage == null:
		screen.free()
		return
	# the stage's own death screen would pause the tree; the stand-in takes its place for the restart
	stage.get_node("DeathScreen").free()
	tree.root.add_child(screen)
	var hall := stage.get_node("BossHall") as BossHeartStage
	hall.set_process(false)
	var player: Node3D = hall.get_node("Player")
	player.global_position = (hall.get_node("FightTrigger") as Node3D).global_position + Vector3(0.0, -1.4, 0.0)
	await _ticks(tree, 6)
	if not hall.is_fight_active():
		fail("walking into the trigger did not start the fight")
	else:
		var heart: BossController = hall.get_heart()
		heart.auto_advance = false
		heart.start_phase(2)
		await _ticks(tree, 2)
		var health: Node = player.get_node("Health")
		health.apply_damage(9999.0, null)
		await _ticks(tree, 2)
		Events.restart_requested.emit()
		await _ticks(tree, 4)
		if health.is_dead or hall.get_phase() != 2 or not hall.is_fight_active() \
				or not hall.get_entry_shutter().is_locked():
			fail("a Phase 2 death must resume Phase 2 behind the shutter (dead %s, phase %d, active %s)"
					% [health.is_dead, hall.get_phase(), hall.is_fight_active()])
	await _finish(tree, stage, screen)


func test_killing_the_heart_completes_the_stage_once_after_the_silence() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node = await _load_stage(tree)
	if stage == null:
		return
	# only the signal is under test; the cards would pause the tree
	for card: String in ["LevelClearScreen", "EndingScreen"]:
		stage.get_node(card).free()
	var ids: Array[StringName] = []
	var cb := func(id: StringName, _t: float) -> void: ids.append(id)
	Events.level_completed.connect(cb)
	Events.boss_defeated.emit()
	Events.boss_defeated.emit()
	await _wait(tree, Tune.data.boss_end_silence_s * 0.5)
	if not ids.is_empty():
		fail("completed before the silence ended: %s" % [ids])
	await _wait(tree, Tune.data.boss_end_silence_s * 0.5 + 1.0)
	if ids != ([&"boss"] as Array[StringName]):
		fail("expected exactly one level_completed(boss), got %s" % [ids])
	Events.level_completed.disconnect(cb)
	await _finish(tree, stage, null)


func test_a_death_in_the_silence_stops_the_ending() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node = await _load_stage(tree)
	if stage == null:
		return
	for card: String in ["DeathScreen", "LevelClearScreen", "EndingScreen"]:
		stage.get_node(card).free()
	var ids: Array[StringName] = []
	var cb := func(id: StringName, _t: float) -> void: ids.append(id)
	Events.level_completed.connect(cb)
	Events.boss_defeated.emit()
	await _wait(tree, 0.5)
	Events.player_died.emit()
	await _wait(tree, Tune.data.boss_end_silence_s + 0.5)
	if not ids.is_empty():
		fail("a death inside the wait must stop the ending, got %s" % [ids])
	Events.level_completed.disconnect(cb)
	await _finish(tree, stage, null)


func _count(root: Node, type: String) -> int:
	var n: int = 0
	for node: Node in root.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script != null and String(script.get_global_name()) == type:
			n += 1
		elif script != null and script.get_global_name() == &"" and String(node.name) == type:
			n += 1
	return n


func _load_stage(tree: SceneTree) -> Node:
	if not ResourceLoader.exists(SCENE_PATH):
		fail("missing %s" % SCENE_PATH)
		return null
	var stage: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(stage)
	await _ticks(tree, 4)
	await _wait(tree, 1.0) # let the load hitch pass before any test times the silence
	return stage


func _finish(tree: SceneTree, stage: Node, screen: Node) -> void:
	tree.paused = false
	if screen != null:
		screen.free()
	tree.root.remove_child(stage)
	stage.free()
	for pool: Node in tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		pool.free()
	await _ticks(tree, 2)


func _wait(tree: SceneTree, secs: float) -> void:
	await tree.create_timer(secs, true, false, true).timeout


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
