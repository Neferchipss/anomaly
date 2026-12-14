extends RefCounted
## #2297: the Heart dies on screen (6 to 9 s, the player only watches), and the closing that follows cannot be
## skipped by a click or a shot: only a held button, about a second.

const STAGE := "res://levels/boss/boss_stage.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_click_or_a_key_press_does_not_skip_the_closing() -> void:
	var closing := ClosingCinematic.new()
	Engine.get_main_loop().root.add_child(closing)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	closing._input(click)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	closing._input(key)
	if closing.is_done():
		fail("a click or a key press skipped the closing")
	closing.free()


func test_a_button_held_for_a_second_skips_and_a_short_press_does_not() -> void:
	var closing := ClosingCinematic.new()
	Engine.get_main_loop().root.add_child(closing)
	closing.hold_step(0.1, false)
	closing.hold_step(0.9, true)
	if closing.is_done():
		fail("0.9 s of holding skipped")
	closing.hold_step(0.1, false)
	if closing.hold_s != 0.0:
		fail("letting go must start the hold again")
	closing.hold_step(0.6, true)
	closing.hold_step(0.6, true)
	if not closing.is_done():
		fail("1.2 s of holding did not skip")
	closing.free()


func test_a_button_already_down_at_the_start_does_not_skip() -> void:
	var closing := ClosingCinematic.new()
	Engine.get_main_loop().root.add_child(closing)
	closing.hold_step(3.0, true)
	if closing.is_done():
		fail("a button held since the kill skipped the closing")
	closing.free()


func test_the_death_lasts_six_to_nine_seconds_and_takes_the_controls() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node = (load(STAGE) as PackedScene).instantiate()
	tree.root.add_child(stage)
	for _i: int in 6:
		await tree.physics_frame
	for card: String in ["DeathScreen", "LevelClearScreen", "EndingScreen"]:
		stage.get_node(card).free()
	var player := stage.get_node("BossHall/Player")
	Events.boss_defeated.emit()
	await tree.process_frame
	var death := stage.get_node_or_null(^"BossDeathSequence") as BossDeathSequence
	if death == null:
		fail("no death sequence after the kill")
	else:
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			fail("the player can still act during the death")
		if BossDeathSequence.DURATION_S < 6.0 or BossDeathSequence.DURATION_S > 9.0:
			fail("the death lasts %.1f s, needs 6 to 9" % BossDeathSequence.DURATION_S)
		var done: Array[bool] = [false]
		death.finished.connect(func() -> void: done[0] = true)
		while not done[0] and death.elapsed_s < BossDeathSequence.DURATION_S + 1.0:
			death.step(0.05)
		if not done[0]:
			fail("the death never finished")
		for cue: StringName in [&"crack", &"snap_a", &"snap_b", &"crash"]:
			if not death.played.has(cue):
				fail("the death never played %s" % cue)
		if death.played.count(&"snap_a") + death.played.count(&"snap_b") != 4:
			fail("the four cables did not snap one after another: %s" % [death.played])
	tree.paused = false
	tree.root.remove_child(stage)
	stage.free()
	for pool: Node in tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		pool.free()
	await tree.physics_frame
