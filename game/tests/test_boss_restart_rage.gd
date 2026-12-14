extends RefCounted
## Headless test (Task #2369): Pause > RESTART ARENA in boss Phase 2 or 3 gives back the Rage held
## when the phase began, not the Rage built or spent during the attempt, and a death after that
## restart gives the same value. Real boss hall and real pause menu.

const PauseScene := preload("res://ui/pause/pause_menu.tscn")
const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"

var _heart: BossController
var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_phase_2_empty_bar_partly_filled() -> void:
	await _run_case(2, 0.0, false, "phase 2, empty bar partly filled")


func test_phase_3_partial_bar_filled_more() -> void:
	await _run_case(3, 30.0, false, "phase 3, bar at 30 filled more")


func test_phase_2_bar_spent_rage_running() -> void:
	await _run_case(2, 30.0, true, "phase 2, full bar spent")
	await _run_case(2, Tune.data.rage_max, true, "phase 2, started full and spent")


func test_phase_3_bar_spent_rage_running() -> void:
	await _run_case(3, 30.0, true, "phase 3, full bar spent")
	await _run_case(3, Tune.data.rage_max, true, "phase 3, started full and spent")


## Starts `phase` holding `start_meter` Rage, changes it (fills part of the bar, or fills and spends
## it), restarts from the pause menu, checks the meter, then dies and checks it again.
func _run_case(phase: int, start_meter: float, spend: bool, label: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	tree.root.add_child(screen)
	var menu: Node = PauseScene.instantiate()
	tree.root.add_child(menu)
	await _ticks(tree, 4)
	_heart = stage.get_heart()
	_heart.auto_advance = false

	var player: Node3D = stage.get_node("Player")
	var health: Node = player.get_node("Health")
	var rage: Rage = player.get_node("Rage") as Rage
	rage.set_unlocked(true)

	stage.begin_fight(player) # as the entry trigger does: a checkpoint is only saved in a fight
	_heart.start_phase(2)
	rage.restore(start_meter)
	_heart.start_phase(phase) # the checkpoint is saved as the phase starts

	if spend:
		rage.restore(Tune.data.rage_max)
		if not rage.try_activate():
			fail("%s: could not activate Rage" % label)
	else:
		rage.register_parry()
		if rage.meter <= start_meter:
			fail("%s: the attempt did not fill the bar" % label)
	await _ticks(tree, 2)

	menu.call(&"restart_arena")
	await _ticks(tree, 2)
	_check(stage, rage, phase, start_meter, "%s: alive restart" % label)

	rage.restore(0.0 if start_meter > 0.0 else 50.0)
	health.apply_damage(9999.0, null)
	if not health.is_dead:
		fail("%s: the player did not die" % label)
	await _ticks(tree, 2)
	Events.restart_requested.emit()
	await _ticks(tree, 2)
	_check(stage, rage, phase, start_meter, "%s: death after the restart" % label)

	for node: Node in [menu, screen, stage]:
		if is_instance_valid(node):
			if node.get_parent() == tree.root:
				tree.root.remove_child(node)
			node.free()
	await _ticks(tree, 2)


func _check(stage: BossHeartStage, rage: Rage, phase: int, want: float, label: String) -> void:
	if stage.get_phase() != phase:
		fail("%s: in phase %d, want %d" % [label, stage.get_phase(), phase])
	if rage.is_active:
		fail("%s: Rage is still running" % label)
	if absf(rage.meter - want) > 0.01:
		fail("%s: Rage %.1f, want %.1f" % [label, rage.meter, want])


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
