extends RefCounted
## Headless test for the Bazaar's four iced teas (#2211): four glasses, a glass breaks alone, the board
## turns only after the fourth, the Ledger gets nothing, the props stand on the street and block nothing.

const BAZAAR := "res://levels/level3/l3_a1_slanted_bazaar.tscn"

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


func test_four_glasses_board_turns_after_the_fourth() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar := (load(BAZAAR) as PackedScene).instantiate() as Node3D
	tree.root.add_child(bazaar)
	await tree.physics_frame
	await tree.physics_frame
	var tea := bazaar.get_node_or_null(^"IcedTea") as L3IcedTea
	if tea == null:
		fail("the Bazaar has no IcedTea node")
		bazaar.free()
		return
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
		var broken_now: int = tea.broken_count
		if broken_now != i + 1:
			fail("after hit %d the count is %d" % [i + 1, broken_now])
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
	# hitting a broken glass again does nothing
	(glasses[0] as L3IcedTea.IcedTeaGlass).apply_damage(10.0, null)
	if tea.broken_count != 4:
		fail("a broken glass counted twice")
	bazaar.free()


func test_props_block_nothing_and_stand_on_the_street() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var bazaar := (load(BAZAAR) as PackedScene).instantiate() as Node3D
	tree.root.add_child(bazaar)
	await tree.physics_frame
	await tree.physics_frame
	var tea := bazaar.get_node_or_null(^"IcedTea") as L3IcedTea
	if tea == null:
		fail("the Bazaar has no IcedTea node")
		bazaar.free()
		return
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
