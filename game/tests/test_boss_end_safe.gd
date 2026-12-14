extends RefCounted
## #2110: a hit that lands just after the Heart dies must not kill the player, or the ending is lost for
## the whole run. A Core bolt is in the air, the player is on low health, `boss_defeated` fires.

const SCENE_PATH := "res://levels/boss/boss_stage.tscn"
const LOW_HEALTH := 1.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_late_hit_cannot_stop_the_ending() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(stage)
	await _ticks(tree, 4)
	await _wait(tree, 1.0) # let the load hitch pass before timing the silence
	# only the signals are under test; the cards would pause the tree
	for card: String in ["DeathScreen", "LevelClearScreen", "EndingScreen"]:
		stage.get_node(card).free()
	var hall := stage.get_node("BossHall") as BossHeartStage
	hall.set_process(false)
	var player := hall.get_node("Player") as Node3D
	var health: Node = player.get_node("Health")
	player.global_position = (hall.get_node("FightTrigger") as Node3D).global_position + Vector3(0.0, -1.4, 0.0)
	await _ticks(tree, 6)
	var heart: BossController = hall.get_heart()
	heart.auto_advance = false
	var core: Node3D = heart.core
	var fired: Array[Node] = []
	var on_fired := func(bolt: Node) -> void: fired.append(bolt)
	core.connect(&"bolt_fired", on_fired)
	core.call(&"_launch_bolt")
	core.disconnect(&"bolt_fired", on_fired)
	if fired.is_empty():
		fail("the Core fired no bolt")
		await _finish(tree, stage)
		return
	# put it a short flight from the player's chest, in the open, so it lands during the silence
	var bolt := fired[0] as BossPlasmaBolt
	var back: Vector3 = player.global_basis.z
	bolt.global_position = player.global_position + Vector3.UP * 1.2 + back * 3.0
	bolt.velocity = -back * Tune.data.boss_core_plasma_speed_mps
	health.set(&"health", LOW_HEALTH)
	var ids: Array[StringName] = []
	var cb := func(id: StringName, _t: float) -> void: ids.append(id)
	Events.level_completed.connect(cb)
	var deaths: Array[int] = []
	var on_died := func() -> void: deaths.append(1)
	Events.player_died.connect(on_died)
	Events.boss_defeated.emit()
	await _wait(tree, Tune.data.boss_end_silence_s + 1.0)
	if not deaths.is_empty():
		fail("the player died after the Heart")
	for node: Node in stage.find_children("*", "Node3D", true, false):
		if node is BossPlasmaBolt:
			fail("a Core bolt is still in the hall")
	if ids != ([&"boss"] as Array[StringName]):
		fail("expected exactly one level_completed(boss), got %s" % [ids])
	# any other hit (slag, a geyser, a leftover add) is ignored too
	player.call(&"apply_damage", 9999.0, null)
	if health.get(&"is_dead"):
		fail("a later hit still kills the player")
	Events.level_completed.disconnect(cb)
	Events.player_died.disconnect(on_died)
	await _finish(tree, stage)


func _finish(tree: SceneTree, stage: Node) -> void:
	tree.paused = false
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
