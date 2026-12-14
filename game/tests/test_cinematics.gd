extends RefCounted
## #2027: the New Game flyover (8 s, only after NEW GAME, skipping lands where watching does, controls work
## after, never through geometry) and the closing cinematic (about 20 s, skippable, always credits then title).

const LEVEL_1 := "res://levels/level1/level_1.tscn"
const BOSS_STAGE := "res://levels/boss/boss_stage.tscn"
const FLYOVER := "res://levels/cinematics/flyover.gd"
const CLOSING := "res://levels/cinematics/closing_cinematic.gd"
const SLOTS := "res://autoload/save_slots.gd"
const DIR := "user://saves_test_2027"
const PROGRESS_PATH := "user://progress_test_2027.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_flyover_runs_only_on_new_game() -> void:
	if not ResourceLoader.exists(FLYOVER):
		fail("missing %s" % FLYOVER)
		return
	var flyover: GDScript = load(FLYOVER)
	var tree := _tree()
	var saves: Node = (load(SLOTS) as GDScript).new()
	saves.set(&"dir", DIR)
	var files: Dictionary = {}
	for key: String in ["skills", "progress", "ledger", "feats", "bad_ideas"]:
		files[key] = DIR.path_join("file_" + key)
	saves.set(&"file_paths", files)
	saves.set(&"reload_systems", func() -> void: pass)
	saves.set(&"change_scene", func(_path: String) -> Error: return OK)
	tree.root.add_child(saves)
	for slot: int in 6:
		saves.call(&"delete_slot", slot)
	DirAccess.remove_absolute(PROGRESS_PATH)
	var progress := Progress.new(PROGRESS_PATH)
	Events.level_completed.disconnect(progress._on_level_completed)

	if not flyover.call(&"is_new_game_start", LEVEL_1, saves, progress):
		fail("PLAY with no save at all is a new game")
	saves.call(&"start_new_game")
	if not flyover.call(&"is_new_game_start", LEVEL_1, saves, progress):
		fail("NEW GAME must play the flyover")
	if flyover.call(&"is_new_game_start", "res://levels/level2/level_2.tscn", saves, progress):
		fail("only the level NEW GAME starts plays it")
	saves.set(&"play_time_s", 3.0)
	if flyover.call(&"is_new_game_start", LEVEL_1, saves, progress):
		fail("a retry or level select after playing must not replay it")
	# CONTINUE: the loaded slot waits to be applied.
	saves.call(&"load_slot", 0)
	if flyover.call(&"is_new_game_start", LEVEL_1, saves, progress):
		fail("CONTINUE must not play it")
	saves.set(&"_pending", {})
	saves.set(&"play_time_s", 0.0)
	var data: Dictionary = saves.call(&"read_slot", 0)
	data["arena"] = "l1_a1_dry_cistern"
	saves.call(&"write_slot", 0, data)
	if flyover.call(&"is_new_game_start", LEVEL_1, saves, progress):
		fail("level select over a played campaign must not play it")
	saves.call(&"delete_slot", 0)
	progress._best[&"level_1"] = 100.0
	if progress.is_completed(&"level_1") and flyover.call(&"is_new_game_start", LEVEL_1, saves, progress):
		fail("a finished level without saves is not a new game")
	saves.call(&"delete_slot", 0)
	tree.root.remove_child(saves)
	saves.free()


func test_an_instanced_level_does_not_start_it() -> void:
	var level: Node3D = await _load(LEVEL_1)
	if level.get_node_or_null(^"Flyover") != null:
		fail("a level that is not the current scene must not play the flyover")
	await _unload(level)


func test_skipping_lands_where_watching_does_and_controls_work() -> void:
	var tree := _tree()
	var level: Node3D = await _load(LEVEL_1)
	var player := level.get_node(^"Player") as CharacterBody3D
	var before: Dictionary = _state(level)

	var saved_scale: float = Engine.time_scale
	var flyover: Node = level.call(&"play_flyover")
	var start: Transform3D = (player.get_node(^"Camera") as Camera3D).global_transform
	var static_start: Transform3D = (load(FLYOVER) as GDScript).call(&"start_transform")
	if not start.is_equal_approx(static_start):
		fail("the flyover must open at start_transform()")
	Input.action_press(&"move_forward")
	var from: Vector3 = player.global_position
	await _ticks(10)
	if player.global_position.distance_to(from) > 0.01:
		fail("the player moved during the flyover")
	Input.action_release(&"move_forward")
	var landing: Transform3D = flyover.call(&"pose_at", 8.0)
	var lasted: Array[int] = [0]
	flyover.connect(&"finished", func() -> void: lasted[0] = 1)
	var began: int = Time.get_ticks_msec()
	while lasted[0] == 0 and Time.get_ticks_msec() - began < 20000:
		await tree.process_frame
	var took: float = float(Time.get_ticks_msec() - began) * 0.001
	if lasted[0] == 0 or took < 6.5 or took > 11.0:
		fail("the flyover must last about 8 s, took %.1f" % took)
	await _ticks(2)
	var watched: Dictionary = _state(level)
	var eye: Transform3D = (player.get_node(^"Camera") as Camera3D).global_transform
	if landing.origin.distance_to(eye.origin) > 0.02 or landing.basis.z.angle_to(eye.basis.z) > 0.01:
		fail("the last frame %s is not the first gameplay frame %s" % [landing.origin, eye.origin])

	flyover = level.call(&"play_flyover")
	await _ticks(5)
	_key(KEY_SPACE)
	for _i: int in 6:
		await tree.process_frame
	if is_instance_valid(flyover) and not flyover.call(&"is_done"):
		fail("a key did not skip the flyover")
	await _ticks(2)
	var skipped: Dictionary = _state(level)
	for key: String in before:
		if not _same(watched[key], before[key]):
			fail("after watching, %s is %s, was %s" % [key, watched[key], before[key]])
		if not _same(skipped[key], watched[key]):
			fail("skipping leaves %s %s, watching %s" % [key, skipped[key], watched[key]])

	Input.action_press(&"move_forward")
	from = player.global_position
	await _ticks(20)
	Input.action_release(&"move_forward")
	if player.global_position.z > from.z - 0.5:
		fail("the controls did not wake up after the flyover")
	Engine.time_scale = saved_scale
	await _unload(level)


func test_the_flyover_never_passes_through_geometry() -> void:
	var level: Node3D = await _load(LEVEL_1)
	var flyover: Node = level.call(&"play_flyover")
	flyover.set_process(false)
	# Streaming takes the far pieces' colliders out; the camera meets them all.
	for piece_name: String in Level1.PIECE_ORDER:
		(level.get_node(NodePath(piece_name)) as Node3D).process_mode = Node.PROCESS_MODE_INHERIT
	await _ticks(4)
	_check_path(level, Callable(flyover, &"pose_at"), 0.0, 8.0, "flyover")
	flyover.call(&"skip")
	await _unload(level)


func test_the_closing_camera_stays_clear_inside_the_heart() -> void:
	var stage: Node3D = await _load(BOSS_STAGE)
	var closing: GDScript = load(CLOSING)
	_check_path(stage, Callable(closing, &"pose_at"), 0.0, 5.99, "closing")
	var cables: int = 0
	var run: Node = stage.call(&"play_closing")
	cables = (run.get(&"_cables") as Array).size()
	if cables != 4:
		fail("the closing found %d of the 4 cables" % cables)
	run.call(&"skip")
	await _unload(stage)


func test_the_closing_plays_after_the_boss_and_reaches_the_title() -> void:
	await _closing(false)


func test_the_skipped_closing_still_reaches_credits_and_title() -> void:
	await _closing(true)


func _closing(skip: bool) -> void:
	if not ResourceLoader.exists(CLOSING):
		fail("missing %s" % CLOSING)
		return
	var tree := _tree()
	Progress.shared().reset()
	var stage: Node3D = await _load(BOSS_STAGE)
	stage.set(&"credits_scroll_px_s", 5000.0)
	stage.set(&"credits_end_hold_s", 0.2)
	var ending := stage.get_node(^"EndingScreen") as EndingScreen
	ending.allow_scene_change = false
	var to_menu: Array[int] = [0]
	ending.main_menu_requested.connect(func() -> void: to_menu[0] += 1)
	var saved_scale: float = Engine.time_scale
	Events.boss_defeated.emit()
	var began: int = Time.get_ticks_msec()
	while stage.get_node_or_null(^"ClosingCinematic") == null and Time.get_ticks_msec() - began < 15000:
		await tree.process_frame
	var closing: Node = stage.get_node_or_null(^"ClosingCinematic")
	if closing == null:
		fail("the boss's death did not start the closing cinematic")
		await _unload(stage)
		return
	if (ending.get_node("%Root") as Control).visible:
		fail("the ending card shows over the cinematic")
	if not Progress.shared().is_completed(&"boss"):
		fail("the boss completion was not saved")
	if skip:
		for _i: int in 5:
			await tree.process_frame
		closing.call(&"skip") # a key or click no longer skips (#2297): a held button does
	else:
		Engine.time_scale = 4.0
	began = Time.get_ticks_msec()
	var seen_credits: bool = false
	var words: String = ""
	var shown: float = 0.0
	while to_menu[0] == 0 and Time.get_ticks_msec() - began < 60000:
		if is_instance_valid(closing):
			var title := closing.find_child("Title", true, false) as Label
			if title != null:
				words = title.text + " / " + (closing.find_child("Thanks", true, false) as Label).text
				shown = maxf(shown, title.modulate.a)
		if ending.get_credits_screen().visible:
			seen_credits = true
		await tree.process_frame
	Engine.time_scale = saved_scale
	if words != "Demo finished / Thanks for playing" or shown < 0.99:
		fail("the closing words: '%s' at %.2f" % [words, shown])
	if not seen_credits:
		fail("the credits never came up (%s)" % ("skipped" if skip else "watched"))
	if to_menu[0] != 1:
		fail("the title never came (%s)" % ("skipped" if skip else "watched"))
	Progress.shared().reset()
	await _unload(stage)


func _check_path(root: Node3D, pose: Callable, from_s: float, to_s: float, label: String) -> void:
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var unseen: Array[RID] = []
	# Invisible fences and lids: nothing a camera can be seen to cross.
	for node: Node in root.find_children("*", "CollisionObject3D", true, false):
		if String(node.name) in ["SkyFence", "Bounds", "SkyBlockers", "OOBBlockers", "OculusLids", "Player"] or node is Area3D:
			unseen.append((node as CollisionObject3D).get_rid())
	var last: Vector3 = (pose.call(from_s) as Transform3D).origin
	var t: float = from_s
	while t < to_s:
		t = minf(t + 0.05, to_s)
		var at: Vector3 = (pose.call(t) as Transform3D).origin
		var query := PhysicsRayQueryParameters3D.create(last, at)
		query.exclude = unseen
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			fail("%s at %.2f s goes through %s at %s" % [label, t, (hit["collider"] as Node).get_path(), hit["position"]])
			return
		last = at


## The gun never hangs still: its idle breathing moves it a few millimetres (#2045).
func _same(a: Variant, b: Variant) -> bool:
	if a is Vector3 and b is Vector3:
		return (a as Vector3).distance_to(b as Vector3) < 0.01
	return str(a) == str(b)


func _state(level: Node3D) -> Dictionary:
	var player := level.get_node(^"Player") as CharacterBody3D
	var camera := player.get_node(^"Camera") as Camera3D
	var gun := camera.get_node(^"MultiF") as Node3D
	var shown: Array[bool] = []
	for piece_name: String in Level1.PIECE_ORDER:
		shown.append((level.get_node(NodePath(piece_name)) as Node3D).visible)
	var jackals: int = 0
	for child: Node in level.get_children():
		if child is JackalClawVisual:
			jackals += 1
	return {
		"camera": camera.transform, "top_level": camera.top_level, "current": camera.current,
		"gun": gun.position, "gun_visible": gun.visible, "hud": (level.get_node(^"HUD") as CanvasLayer).visible,
		"player_mode": player.process_mode, "pieces": shown, "jackals": jackals,
		"lessons": level.get_node(^"Onboarding/Lessons").process_mode,
	}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _load(path: String) -> Node3D:
	_tree().paused = false
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	_tree().root.add_child(scene)
	await _ticks(20)
	return scene


func _unload(scene: Node) -> void:
	_tree().paused = false
	_tree().root.remove_child(scene)
	scene.free()
	for pool: Node in _tree().get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		pool.free()
	await _ticks(2)


func _ticks(count: int) -> void:
	for _i: int in count:
		await _tree().physics_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		_tree().root.push_input(event)
