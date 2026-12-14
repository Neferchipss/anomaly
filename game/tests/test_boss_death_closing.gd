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


func test_the_camera_shakes_during_the_death() -> void:
	var moved: float = await _camera_travel_during_death(Tune.data.impact_feel_intensity)
	if moved < 0.001:
		fail("the camera never moved during the death (%.5f)" % moved)


func test_the_shake_option_off_keeps_the_camera_still() -> void:
	var moved: float = await _camera_travel_during_death(0.0)
	if moved > 0.0001:
		fail("shake is off but the camera moved by %.5f" % moved)


func test_the_right_stick_cannot_turn_the_view_during_the_death() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var intensity: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 0.0 # no shake in the reading
	var stage: Node = await _stage_in_death(tree)
	var player := stage.get_node("BossHall/Player") as Node3D
	var camera := player.get_node("Camera") as Camera3D
	var yaw: float = player.rotation.y
	var pitch: float = camera.rotation.x
	Input.action_press(&"look_right", 1.0)
	Input.action_press(&"look_up", 1.0)
	for _i: int in 20:
		await tree.process_frame
	Input.action_release(&"look_right")
	Input.action_release(&"look_up")
	if not is_equal_approx(player.rotation.y, yaw) or not is_equal_approx(camera.rotation.x, pitch):
		fail("the right stick turned the view during the death (yaw %.3f -> %.3f)" % [yaw, player.rotation.y])
	await _drop_stage(tree, stage)
	Tune.data.impact_feel_intensity = intensity


func test_the_demo_finished_plate_fits_the_screen_and_clears_the_thanks() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var viewport := SubViewport.new()
		viewport.size = size
		tree.root.add_child(viewport)
		var closing := ClosingCinematic.new()
		viewport.add_child(closing)
		closing.set_process(false)
		closing.call(&"_build_words", "This run 5:12   ·   Total 41:07")
		for _i: int in 3:
			await tree.process_frame
		var title := closing.find_child("Title", true, false) as Label
		var thanks := closing.find_child("Thanks", true, false) as Label
		var results := closing.find_child("Results", true, false) as Label
		# mid landing shake: still about the middle, not thrown to the left edge
		closing.call(&"_animate_title", ClosingCinematic.TITLE_S + 0.5)
		var shaken_x: float = title.get_global_rect().get_center().x
		if absf(shaken_x - size.x * 0.5) > 12.0:
			fail("%s: the title sits at x %.0f while landing" % [size, shaken_x])
		closing.call(&"_animate_title", ClosingCinematic.TITLE_S + 2.0)
		var centre_x: float = title.get_global_rect().get_center().x
		if absf(centre_x - size.x * 0.5) > 1.0:
			fail("%s: the title is not centred (x %.0f)" % [size, centre_x])
		var plate := closing.get_node(^"Plate") as ClosingTitlePlate
		var rect: Rect2 = plate.plate_rect()
		if absf(rect.get_center().x - size.x * 0.5) > 1.0:
			fail("%s: the plate %s is not centred" % [size, rect])
		if rect.size.x < title.get_minimum_size().x:
			fail("%s: the plate %s is narrower than the words" % [size, rect])
		if not Rect2(Vector2.ZERO, size).encloses(rect):
			fail("%s: the plate %s runs off the screen" % [size, rect])
		if rect.intersects(thanks.get_global_rect()):
			fail("%s: the plate %s covers 'Thanks' %s" % [size, rect, thanks.get_global_rect()])
		if results.get_global_rect().end.y > size.y:
			fail("%s: the results line runs off the bottom" % size)
		viewport.free()


## The stage with the boss just killed, the death running.
func _stage_in_death(tree: SceneTree) -> Node:
	var stage: Node = (load(STAGE) as PackedScene).instantiate()
	tree.root.add_child(stage)
	for _i: int in 30:
		await tree.physics_frame
	for card: String in ["DeathScreen", "LevelClearScreen", "EndingScreen"]:
		stage.get_node(card).free()
	Events.boss_defeated.emit()
	await tree.process_frame
	return stage


func _drop_stage(tree: SceneTree, stage: Node) -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	tree.root.remove_child(stage)
	stage.free()
	for pool: Node in tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		pool.free()
	await tree.physics_frame


## How far the player camera strays from its first pose over the first second of the death.
func _camera_travel_during_death(intensity: float) -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var saved: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = intensity
	var stage: Node = await _stage_in_death(tree)
	var camera := stage.get_node("BossHall/Player/Camera") as Camera3D
	var death := stage.get_node("BossDeathSequence") as BossDeathSequence
	var rest: Transform3D = camera.transform
	var travel: float = 0.0
	var frames: int = 0
	while death.elapsed_s < 1.0 and frames < 5000:
		await tree.process_frame
		frames += 1
		travel = maxf(travel, camera.transform.origin.distance_to(rest.origin))
		travel = maxf(travel, camera.transform.basis.z.distance_to(rest.basis.z))
	await _drop_stage(tree, stage)
	Tune.data.impact_feel_intensity = saved
	return travel
