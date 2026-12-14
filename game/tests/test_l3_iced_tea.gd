extends RefCounted
## Headless test for the Bazaar's four iced teas (#2211, #2234): an empty table until Order, a 4 to 6 s
## comic with the world stopped, once per run, then four glasses that break one by one and turn the
## board; the own `iced_tea.ogg` slot; low-sided meshes; nothing blocks the street.

const BAZAAR := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const Page := preload("res://ui/comic/iced_tea/iced_tea_page.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _ledger_snapshot(tree: SceneTree) -> String:
	var book: Node = tree.root.get_node_or_null(^"Ledger")
	if book == null:
		return "none"
	var parts: Array[String] = []
	for id: String in ["level_1", "level_2", "level_3", "level_4", "level_5"]:
		parts.append(str(book.call(&"get_level", StringName(id))))
	return "|".join(parts)


func _bazaar(tree: SceneTree) -> Node3D:
	L3IcedTea.reset_run()
	var bazaar := (load(BAZAAR) as PackedScene).instantiate() as Node3D
	tree.root.add_child(bazaar)
	await tree.physics_frame
	await tree.physics_frame
	return bazaar


func test_the_page_is_four_to_six_seconds_and_four_glasses() -> void:
	var script: ComicScript = Page.build()
	var total: float = script.total_duration()
	if total < 4.0 or total > 6.0:
		fail("the comic lasts %f s, not 4 to 6" % total)
	if script.panels().size() != Page.FIRST_GLASS + 4:
		fail("expected a hand, fingers, lettering and four glass panels")
	for panel: ComicPanel in script.panels():
		if not ResourceLoader.exists(panel.scene_path):
			fail("missing panel scene %s" % panel.scene_path)


func test_order_serves_four_glasses_once_per_run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar: Node3D = await _bazaar(tree)
	var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
	for g: L3IcedTea.IcedTeaGlass in tea.glasses():
		if g.visible or g.collision_layer != 0 or g.apply_damage(10.0, null) != 0.0:
			fail("the table must start empty")
	tea.order()
	if not tea.is_ordering() or not tea.comic.playing:
		fail("Order did not start the comic")
	if not tree.paused:
		fail("the world must be stopped during the comic")
	tea.skip()
	if tree.paused:
		fail("the world stayed stopped after the comic")
	for g: L3IcedTea.IcedTeaGlass in tea.glasses():
		if not g.visible or g.collision_layer == 0:
			fail("the glasses are not on the table after the comic")
	bazaar.free()
	# the same run: the level loaded again keeps the glasses and offers no second order
	var again := (load(BAZAAR) as PackedScene).instantiate() as Node3D
	tree.root.add_child(again)
	await tree.physics_frame
	var second := again.get_node(^"IcedTea") as L3IcedTea
	second.order()
	if second.is_ordering() or second.can_order():
		fail("ordered twice in one run")
	if not second.glasses()[0].visible:
		fail("the glasses are gone on the second visit")
	again.free()
	L3IcedTea.reset_run()


func test_played_through_ends_with_a_second_of_silence() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar: Node3D = await _bazaar(tree)
	var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
	tea.order()
	tea.comic.auto_advance = false
	var guard: int = 0
	while tea.comic.playing and guard < 2000:
		tea.comic.advance(0.05)
		if tea.comic.index < 0:
			await tree.process_frame
		guard += 1
	tea._process(L3IcedTea.SILENCE_S - 0.1)
	if not tea.is_ordering():
		fail("the game came back before the second of silence was over")
	tea._process(0.2)
	if tea.is_ordering() or tree.paused or not tea.glasses()[3].visible:
		fail("the glasses were not served after the silence")
	bazaar.free()
	L3IcedTea.reset_run()


func test_own_clip_beside_the_exe_replaces_the_sound() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar: Node3D = await _bazaar(tree)
	var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
	var dir: String = ProjectSettings.globalize_path("user://iced_tea_test")
	DirAccess.make_dir_recursive_absolute(dir)
	tea.clip_dir = dir
	DirAccess.remove_absolute(dir.path_join("iced_tea.ogg"))
	if tea._own_clip() != null:
		fail("a missing clip must give the built-in sound")
	DirAccess.copy_absolute(
			ProjectSettings.globalize_path("res://audio/sfx/boss/sfx_boss_slam_impact_01.ogg"),
			dir.path_join("iced_tea.ogg"))
	var player: AudioStreamPlayer = tea._own_clip()
	if player == null:
		fail("the clip beside the exe was not loaded")
	else:
		player.free()
	DirAccess.remove_absolute(dir.path_join("iced_tea.ogg"))
	bazaar.free()


func test_four_glasses_board_turns_after_the_fourth() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar: Node3D = await _bazaar(tree)
	var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
	tea.order()
	tea.skip()
	var before: String = _ledger_snapshot(tree)
	var glasses: Array = tea.glasses()
	if glasses.size() != 4:
		fail("expected 4 glasses, got %d" % glasses.size())
	var board := tea.get_node(^"Board") as Node3D
	for i: int in glasses.size():
		var g: L3IcedTea.IcedTeaGlass = glasses[i]
		if g.is_in_group(&"marked_prop") or g.has_signal(&"broken"):
			fail("a glass must not be a Ledger prop")
		g.apply_damage(10.0, null)
		if tea.broken_count != i + 1:
			fail("after hit %d the count is %d" % [i + 1, tea.broken_count])
		for j: int in glasses.size():
			if (glasses[j] as L3IcedTea.IcedTeaGlass).is_broken != (j <= i):
				fail("after hit %d glass %d is in the wrong state" % [i + 1, j + 1])
		if i < 3 and (tea.board_turned or absf(board.rotation.y) > 0.01):
			fail("the board turned after only %d glasses" % (i + 1))
	if not tea.board_turned:
		fail("the board did not turn after the fourth glass")
	elif absf(absf(board.rotation.y) - PI) > 0.01:
		fail("the board is not turned round (y = %f)" % board.rotation.y)
	if _ledger_snapshot(tree) != before:
		fail("the Ledger changed")
	(glasses[0] as L3IcedTea.IcedTeaGlass).apply_damage(10.0, null)
	if tea.broken_count != 4:
		fail("a broken glass counted twice")
	bazaar.free()
	L3IcedTea.reset_run()


func test_props_are_low_sided_block_nothing_and_stand_on_the_street() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar: Node3D = await _bazaar(tree)
	var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
	for node: Node in tea.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh as CylinderMesh
		if mesh != null and mesh.radial_segments > 12:
			fail("%s has %d sides" % [node.get_path(), mesh.radial_segments])
	for body: Node in tea.find_children("*", "CollisionObject3D", true, false):
		if not body is L3IcedTea.IcedTeaGlass:
			fail("%s has collision: only the glasses may" % body.name)
	var from: Vector3 = tea.global_position + Vector3.UP * 2.0
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0)
	var hit: Dictionary = bazaar.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		fail("nothing under the table")
	elif absf((hit["position"] as Vector3).y - tea.global_position.y) > 0.12:
		fail("table floats or sinks: floor %f, table %f" % [(hit["position"] as Vector3).y, tea.global_position.y])
	bazaar.free()


func _send(tree: SceneTree, event: InputEvent, down: bool) -> void:
	event.set(&"pressed", down)
	Input.parse_input_event(event.duplicate())
	Input.flush_buffered_events()
	for i: int in 3:
		await tree.physics_frame


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	return event


func _skip_inputs() -> Array[InputEvent]:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	return [click, _key(KEY_SPACE), _key(KEY_E), pad]


func test_skip_acts_on_release_and_reaches_nothing_in_the_game() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for event: InputEvent in _skip_inputs():
		var label: String = event.as_text()
		var bazaar: Node3D = await _bazaar(tree)
		var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
		var player := bazaar.get_node(^"Player") as CharacterBody3D
		for i: int in 30:
			await tree.physics_frame
		var shots: Array[int] = [0]
		var count := func(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
			shots[0] += 1
		var events: Node = tree.root.get_node(^"Events")
		events.connect(&"weapon_fired", count)
		tea.order()
		tea._process(L3IcedTea.SKIP_GRACE_S + 0.1)
		await _send(tree, event, true)
		if not tea.is_ordering():
			fail("%s: the comic closed on the press" % label)
		await _send(tree, event, false)
		if tea.is_ordering() or not tea.glasses()[0].visible:
			fail("%s: the release did not serve the glasses" % label)
		for i: int in 5:
			await tree.physics_frame
		if shots[0] != 0:
			fail("%s: the skip fired the gun" % label)
		if player.velocity.y > 1.0:
			fail("%s: the skip made the player jump" % label)
		events.disconnect(&"weapon_fired", count)
		bazaar.free()
		L3IcedTea.reset_run()


func test_a_stray_release_or_an_early_press_does_not_skip() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar: Node3D = await _bazaar(tree)
	var tea := bazaar.get_node(^"IcedTea") as L3IcedTea
	tea.order()
	tea.comic.auto_advance = false
	tea._process(L3IcedTea.SKIP_GRACE_S + 0.1)
	await _send(tree, _key(KEY_E), false)
	if not tea.is_ordering():
		fail("letting go of the ordering E skipped the comic")
	tea._age = 0.0
	await _send(tree, _key(KEY_SPACE), true)
	tea._age = L3IcedTea.SKIP_GRACE_S + 0.1
	await _send(tree, _key(KEY_SPACE), false)
	if not tea.is_ordering():
		fail("a press inside the grace time skipped the comic")
	tea.skip()
	bazaar.free()
	L3IcedTea.reset_run()
