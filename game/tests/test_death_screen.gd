extends RefCounted

const DEATH_SCREEN_SCENE := preload("res://ui/death/death_screen.tscn")
const DEATH_PROOF_SCENE := preload("res://ui/death/proof/death_proof.tscn")
const PAUSE_MENU_SCENE := preload("res://ui/pause/pause_menu.tscn")
const PLAYER_SCENE := preload("res://player/player.tscn")
const DeathScreenScript := preload("res://ui/death/death_screen.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_starts_hidden_in_death_screen_group_and_process_mode_always() -> void:
	var screen: DeathScreenScript = await _spawn_screen()
	if not screen.is_in_group(&"death_screen"):
		fail("DeathScreen root must be in group &'death_screen' (contract restart)")
	if screen.process_mode != Node.PROCESS_MODE_ALWAYS:
		fail("DeathScreen must use PROCESS_MODE_ALWAYS, got %d" % screen.process_mode)

	var root: Control = screen.get_node_or_null("%Root") as Control
	if root == null or root.visible or screen.is_open():
		fail("DeathScreen %Root must exist and start hidden")

	for required: String in ["%TitleLabel", "%SubtitleLabel", "%RestartButton", "%MainMenuButton", "%HintLabel"]:
		if screen.get_node_or_null(required) == null:
			fail("DeathScreen missing required node %s" % required)

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree.paused:
		fail("SceneTree must not start paused")

	_despawn(screen)


func test_player_died_opens_screen_pauses_tree_releases_mouse_and_focuses_restart() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var screen: DeathScreenScript = await _spawn_screen()
	var root: Control = screen.get_node("%Root") as Control
	var restart_btn: Button = screen.get_node("%RestartButton") as Button

	var prev_mode: Input.MouseMode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var opened_count: Array[int] = [0]
	screen.opened.connect(func() -> void: opened_count[0] += 1)

	Events.player_died.emit()
	await tree.process_frame

	if not screen.is_open() or not root.visible:
		fail("DeathScreen must open and show %Root on Events.player_died")
	if not tree.paused:
		fail("DeathScreen must pause SceneTree when open")
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		fail("DeathScreen must set MOUSE_MODE_VISIBLE when open, got %d" % Input.mouse_mode)
	if not restart_btn.has_focus():
		fail("RestartButton must be focused by default when DeathScreen opens")

	# Repeated player_died while already open must be idempotent.
	Events.player_died.emit()
	await tree.process_frame
	if opened_count[0] != 1:
		fail("Expected opened signal once, got %d" % opened_count[0])

	# Freeing while open must unpause the SceneTree cleanly.
	_despawn(screen)
	if tree.paused:
		fail("Freeing DeathScreen while open left SceneTree paused")
	Input.mouse_mode = prev_mode


func test_restart_emits_restart_requested_and_closes_on_player_respawned() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var screen: DeathScreenScript = await _spawn_screen()
	var root: Control = screen.get_node("%Root") as Control
	var restart_btn: Button = screen.get_node("%RestartButton") as Button

	var prev_mode: Input.MouseMode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mode_before: Input.MouseMode = Input.mouse_mode

	var restart_signals: Array[int] = [0]
	var closed_signals: Array[int] = [0]
	var on_restart := func() -> void: restart_signals[0] += 1
	Events.restart_requested.connect(on_restart)
	screen.closed.connect(func() -> void: closed_signals[0] += 1)

	Events.player_died.emit()
	await tree.process_frame

	restart_btn.pressed.emit()
	await tree.process_frame

	if restart_signals[0] != 1:
		fail("Expected Events.restart_requested once, got %d" % restart_signals[0])
	if not screen.is_open():
		fail("DeathScreen should stay open until Events.player_respawned fires")

	Events.player_respawned.emit()
	await tree.process_frame

	if screen.is_open() or root.visible or tree.paused:
		fail("DeathScreen must close and unpause cleanly on Events.player_respawned")
	if closed_signals[0] != 1:
		fail("Expected closed signal once, got %d" % closed_signals[0])
	if Input.mouse_mode != mode_before:
		fail("Expected mouse_mode restored to %d on respawn, got %d" % [mode_before, Input.mouse_mode])

	Events.restart_requested.disconnect(on_restart)
	Input.mouse_mode = prev_mode
	_despawn(screen)


func test_restart_end_to_end_with_player_health_respawns_at_checkpoint() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var prev_mode: Input.MouseMode = Input.mouse_mode

	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)

	var player: CharacterBody3D = PLAYER_SCENE.instantiate() as CharacterBody3D
	world.add_child(player)
	var screen: DeathScreenScript = DEATH_SCREEN_SCENE.instantiate() as DeathScreenScript
	world.add_child(screen)
	tree.root.add_child(world)

	var health_node: Node = player.get_node("Health")
	var gun: Node = player.get_node("Camera/MultiF")
	await _physics_ticks(10)

	# Save checkpoint at 80 HP and 11 pistol rounds.
	player.call("apply_damage", 20.0, null)
	await _tap_action(&"fire")
	Events.arena_started.emit(&"death_screen_e2e")
	var checkpoint_pos: Vector3 = player.position

	# Move away, spend another round, then die.
	await _physics_ticks(20)
	await _tap_action(&"fire")
	player.position += Vector3(6.0, 0.0, 4.0)

	var respawned_count: Array[int] = [0]
	var on_respawned := func() -> void: respawned_count[0] += 1
	Events.player_respawned.connect(on_respawned)

	player.call("apply_damage", 500.0, null)
	await tree.process_frame

	if not screen.is_open() or not tree.paused:
		fail("Killing player must open DeathScreen and pause tree")
	if not bool(health_node.get("is_dead")):
		fail("Player/Health must stay dead waiting for restart_requested")
	if respawned_count[0] != 0:
		fail("Player/Health must not auto-respawn while DeathScreen is in group death_screen")

	# Click Restart arena -> emits Events.restart_requested -> Player/Health respawns -> DeathScreen closes.
	var restart_btn: Button = screen.get_node("%RestartButton") as Button
	restart_btn.pressed.emit()
	await tree.process_frame

	if respawned_count[0] != 1:
		fail("Expected Events.player_respawned once after Restart arena, got %d" % respawned_count[0])
	if screen.is_open() or tree.paused:
		fail("DeathScreen must close and unpause after Player/Health respawns")
	if bool(health_node.get("is_dead")):
		fail("Player/Health still dead after Restart arena")
	if not is_equal_approx(float(health_node.get("health")), 80.0):
		fail("Expected checkpoint health 80.0 after restart, got %s" % str(health_node.get("health")))
	if player.position.distance_to(checkpoint_pos) > 0.05:
		fail("Expected player back at checkpoint %s, got %s" % [checkpoint_pos, player.position])
	if int(gun.call("in_mag", &"pistol")) != 11:
		fail("Expected checkpoint pistol ammo 11 after restart, got %d" % int(gun.call("in_mag", &"pistol")))
	if not bool(player.get("input_enabled")):
		fail("Player input_enabled must be restored after restart")

	Events.player_respawned.disconnect(on_respawned)
	Input.action_release(&"fire")
	tree.root.remove_child(world)
	world.free()
	tree.paused = false
	Input.mouse_mode = prev_mode


func test_main_menu_unpauses_keeps_mouse_visible_and_targets_main_menu_scene() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var screen: DeathScreenScript = await _spawn_screen()
	screen.allow_scene_change = false
	var root: Control = screen.get_node("%Root") as Control
	var menu_btn: Button = screen.get_node("%MainMenuButton") as Button

	var prev_mode: Input.MouseMode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var menu_signals: Array[int] = [0]
	screen.main_menu_requested.connect(func() -> void: menu_signals[0] += 1)

	Events.player_died.emit()
	await tree.process_frame

	menu_btn.pressed.emit()
	await tree.process_frame

	if menu_signals[0] != 1:
		fail("Expected main_menu_requested once, got %d" % menu_signals[0])
	if screen.is_open() or root.visible or tree.paused:
		fail("Main menu action must close DeathScreen and unpause SceneTree")
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		fail("Main menu action must keep MOUSE_MODE_VISIBLE, got %d" % Input.mouse_mode)
	if not ResourceLoader.exists(DeathScreenScript.MAIN_MENU_SCENE_PATH):
		fail("Contracted main menu scene does not exist: %s" % DeathScreenScript.MAIN_MENU_SCENE_PATH)

	# Despawning after choosing Main menu must NOT restore MOUSE_MODE_CAPTURED.
	_despawn(screen)
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		fail("Despawning DeathScreen after Main menu must keep MOUSE_MODE_VISIBLE")

	Input.mouse_mode = prev_mode


func test_keyboard_gamepad_mouse_navigation_and_pause_guard() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var prev_mode: Input.MouseMode = Input.mouse_mode

	var pause_menu: Node = PAUSE_MENU_SCENE.instantiate()
	tree.root.add_child(pause_menu)
	var screen: DeathScreenScript = await _spawn_screen()
	screen.allow_scene_change = false

	var restart_btn: Button = screen.get_node("%RestartButton") as Button
	var menu_btn: Button = screen.get_node("%MainMenuButton") as Button

	Events.player_died.emit()
	await tree.process_frame

	# Pause action must be blocked while DeathScreen is open.
	var pause_ev := InputEventAction.new()
	pause_ev.action = &"pause"
	pause_ev.pressed = true
	Input.parse_input_event(pause_ev)
	await tree.process_frame
	if bool(pause_menu.call("is_menu_open")):
		fail("PauseMenu must not open while DeathScreen is active")

	# Focus neighbors wrap between RestartButton and MainMenuButton.
	if restart_btn.find_valid_focus_neighbor(SIDE_BOTTOM) != menu_btn:
		fail("RestartButton bottom focus neighbor should be MainMenuButton")
	if restart_btn.find_valid_focus_neighbor(SIDE_TOP) != menu_btn:
		fail("RestartButton top focus neighbor should wrap to MainMenuButton")
	if menu_btn.find_valid_focus_neighbor(SIDE_BOTTOM) != restart_btn:
		fail("MainMenuButton bottom focus neighbor should wrap to RestartButton")
	if menu_btn.find_valid_focus_neighbor(SIDE_TOP) != restart_btn:
		fail("MainMenuButton top focus neighbor should be RestartButton")

	# Keyboard navigation (S / move_back -> MainMenuButton, W / move_forward -> RestartButton).
	_send_key(KEY_S, true)
	await tree.process_frame
	if not menu_btn.has_focus():
		fail("Pressing S (move_back) on DeathScreen should focus MainMenuButton")

	_send_key(KEY_W, true)
	await tree.process_frame
	if not restart_btn.has_focus():
		fail("Pressing W (move_forward) on DeathScreen should focus RestartButton")

	# Mouse hover moves focus cleanly.
	menu_btn.mouse_entered.emit()
	await tree.process_frame
	if not menu_btn.has_focus():
		fail("Hovering MainMenuButton with mouse should focus it")

	# Gamepad D-pad / ui_up returns to RestartButton and ui_accept / A triggers restart_requested.
	var up_ev := InputEventAction.new()
	up_ev.action = &"ui_up"
	up_ev.pressed = true
	Input.parse_input_event(up_ev)
	await tree.process_frame
	if not restart_btn.has_focus():
		fail("ui_up should move focus from MainMenuButton to RestartButton")

	var restart_hits: Array[int] = [0]
	var on_restart := func() -> void: restart_hits[0] += 1
	Events.restart_requested.connect(on_restart)

	_send_pad_a(true)
	await _physics_ticks(3)  # held like a real press
	await tree.process_frame
	if restart_hits[0] != 0:
		fail("Gamepad A press alone must not emit Events.restart_requested, got %d" % restart_hits[0])
	_send_pad_a(false)
	await tree.process_frame
	if restart_hits[0] != 1:
		fail("Gamepad A release on focused RestartButton should emit Events.restart_requested once, got %d" % restart_hits[0])

	Events.restart_requested.disconnect(on_restart)
	# release everything this test pressed, or later tests run with move_forward/move_back held
	for action: StringName in [&"move_forward", &"move_back", &"pause", &"ui_up", &"ui_down", &"ui_accept"]:
		Input.action_release(action)
	_send_key(KEY_S, false)
	_send_key(KEY_W, false)
	_despawn(screen)
	tree.root.remove_child(pause_menu)
	pause_menu.free()
	tree.paused = false
	Input.mouse_mode = prev_mode


func test_pad_a_release_without_a_press_on_this_screen_does_nothing() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var prev_mode: Input.MouseMode = Input.mouse_mode
	var screen: DeathScreenScript = await _spawn_screen()
	var menu_btn: Button = screen.get_node("%MainMenuButton") as Button
	var restart_btn: Button = screen.get_node("%RestartButton") as Button
	var restart_hits: Array[int] = [0]
	var on_restart := func() -> void: restart_hits[0] += 1
	Events.restart_requested.connect(on_restart)

	# A is already held (mashing jump) when Nine dies.
	_send_pad_a(true)
	await tree.process_frame
	Events.player_died.emit()
	await tree.process_frame
	_send_pad_a(false)
	await tree.process_frame
	if restart_hits[0] != 0:
		fail("A held since before the screen opened must do nothing on release, got %d" % restart_hits[0])

	# A press is forgotten when the screen closes.
	_send_pad_a(true)
	await tree.process_frame
	screen.close()
	screen.open()
	_send_pad_a(false)
	await tree.process_frame
	if restart_hits[0] != 0:
		fail("A press from before close() must not count after reopening, got %d" % restart_hits[0])

	# Focus moves between press and release: neither button fires.
	screen.allow_scene_change = false
	var menu_hits: Array[int] = [0]
	screen.main_menu_requested.connect(func() -> void: menu_hits[0] += 1)
	restart_btn.grab_focus()
	_send_pad_a(true)
	await tree.process_frame
	menu_btn.grab_focus()
	_send_pad_a(false)
	await tree.process_frame
	if restart_hits[0] != 0 or menu_hits[0] != 0:
		fail("A released on another button must do nothing, got restart %d menu %d" % [restart_hits[0], menu_hits[0]])

	Events.restart_requested.disconnect(on_restart)
	Input.mouse_mode = prev_mode
	_despawn(screen)


func test_pad_a_restart_does_not_make_the_player_jump() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var prev_mode: Input.MouseMode = Input.mouse_mode

	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var player: CharacterBody3D = PLAYER_SCENE.instantiate() as CharacterBody3D
	world.add_child(player)
	var screen: DeathScreenScript = DEATH_SCREEN_SCENE.instantiate() as DeathScreenScript
	world.add_child(screen)
	tree.root.add_child(world)
	await _physics_ticks(10)

	player.call("apply_damage", 500.0, null)
	await tree.process_frame
	if not screen.is_open():
		fail("Killing player must open DeathScreen")

	# A tap shorter than a physics tick (or a frame hitch): both arrive before the next one.
	await tree.physics_frame
	await tree.process_frame
	_send_pad_a(true)
	_send_pad_a(false)
	await _physics_ticks(2)
	await tree.process_frame

	if screen.is_open() or tree.paused:
		fail("A press and release must restart and unpause")
	if Input.is_action_just_pressed(&"jump"):
		fail("jump is just pressed after restarting with A")
	await _physics_ticks(3)
	if player.call("airborne_cause") == &"jump" or player.velocity.y > 0.1:
		fail("Nine jumped on respawn: cause %s, velocity.y %f" % [player.call("airborne_cause"), player.velocity.y])

	_send_pad_a(false)
	tree.root.remove_child(world)
	world.free()
	tree.paused = false
	Input.mouse_mode = prev_mode


func test_layout_scales_for_1280x720_and_2560x1440_without_overlap() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var screen: DeathScreenScript = await _spawn_screen()
	var root: Control = screen.get_node("%Root") as Control
	var card: Control = screen.get_node("%Card") as Control
	var restart_btn: Button = screen.get_node("%RestartButton") as Button
	var menu_btn: Button = screen.get_node("%MainMenuButton") as Button

	Events.player_died.emit()
	await tree.process_frame

	screen.apply_viewport_size(Vector2(1280.0, 720.0))
	await tree.process_frame
	if not root.scale.is_equal_approx(Vector2.ONE) or not root.size.is_equal_approx(Vector2(1280.0, 720.0)):
		fail("1280x720 scaling mismatch: scale=%s size=%s" % [root.scale, root.size])
	if card.size.x > 1280.0 or card.size.y > 720.0:
		fail("DeathScreen card exceeds 1280x720 design space: %s" % card.size)
	if restart_btn.get_global_rect().intersects(menu_btn.get_global_rect()):
		fail("RestartButton and MainMenuButton overlap at 1280x720")

	screen.apply_viewport_size(Vector2(2560.0, 1440.0))
	await tree.process_frame
	if not root.scale.is_equal_approx(Vector2(2.0, 2.0)) or not root.size.is_equal_approx(Vector2(1280.0, 720.0)):
		fail("2560x1440 scaling mismatch: scale=%s size=%s" % [root.scale, root.size])

	_despawn(screen)


func test_proof_scene_opens_death_screen_on_player_died() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var prev_mode: Input.MouseMode = Input.mouse_mode
	var proof: Node = DEATH_PROOF_SCENE.instantiate()
	tree.root.add_child(proof)
	await tree.process_frame
	await tree.process_frame

	var screen: DeathScreenScript = proof.get_node_or_null("DeathScreen") as DeathScreenScript
	if screen == null or not screen.is_open():
		fail("death_proof.tscn did not open DeathScreen via Events.player_died")

	tree.root.remove_child(proof)
	proof.free()
	tree.paused = false
	Input.mouse_mode = prev_mode


func _spawn_screen() -> DeathScreenScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.paused = false
	var screen: DeathScreenScript = DEATH_SCREEN_SCENE.instantiate() as DeathScreenScript
	tree.root.add_child(screen)
	await tree.process_frame
	return screen


func _despawn(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _physics_ticks(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap_action(action: StringName) -> void:
	Input.action_press(action)
	await _physics_ticks(1)
	Input.action_release(action)
	await _physics_ticks(1)


func _send_pad_a(pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _send_key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)
