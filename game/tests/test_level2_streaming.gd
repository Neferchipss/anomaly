extends RefCounted
## #780: Level 2 only draws and runs what is near the player. Walking the player marker through the piece
## boundaries leaves the current and neighbouring pieces on, hides pieces two away, and brings them back intact.

const SCENE_PATH := "res://levels/level2/level_2.tscn"
const PIECES: Array[String] = ["RiggersGap", "A1CrusherPit", "CableCatwalk", "A2HangingDerrick"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_walking_the_route_switches_pieces() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	if level == null:
		fail("failed to load level 2")
		return
	var player: Node3D = level.get_node("Player") as Node3D
	var a1: Node3D = level.get_node("A1CrusherPit") as Node3D
	var a2: Node3D = level.get_node("A2HangingDerrick") as Node3D
	_expect(level, [true, true, false, false], "start")
	var a1_nodes: int = _count(a1)
	var a2_nodes: int = _count(a2)
	var a1_arena: Arena = a1.get_node("Arena") as Arena
	var door: Node = a1.get_node("Arena/Doors/ExitDoor")
	var door_before: String = _state_of(door)
	var cat: Node3D = level.get_node("CableCatwalk") as Node3D
	var run: Node3D = level.get_node("ExitRun") as Node3D
	# Route points, in order, with the pieces that must be on there.
	var walk: Array = [
		["gap", Vector3(0, 1.0, -100.0), [true, true, false, false]],
		["gap end", Vector3(0, 1.0, -230.0), [true, true, false, false]],
		["A1", a1.to_global(Vector3(0, 1.0, 0)), [true, true, true, false]],
		["catwalk", cat.to_global(Vector3(0, 1.0, -40.0)), [false, true, true, true]],
		["catwalk landing", cat.to_global(Vector3(8, 16.0, -196.0)), [false, true, true, true]],
		["A2", a2.to_global(Vector3(0, 1.0, 0)), [false, false, true, true]],
		["exit run", run.to_global(Vector3(0, 1.0, -33.0)), [false, false, true, true]],
	]
	for step: Array in walk:
		await _move(tree, player, step[1])
		_expect(level, step[2], "in %s" % step[0])
	if a1.visible or a1.process_mode != Node.PROCESS_MODE_DISABLED:
		fail("A1 should be hidden and disabled from the exit run")
	if not (level.get_node("ExitRun") as Node3D).visible:
		fail("the exit run must stay on")
	var wreck: Node3D = level.get_node_or_null("WreckLandmark") as Node3D
	if wreck == null or not wreck.is_visible_in_tree():
		fail("wreck landmark must stay visible")
	# Back to A1: it is on again with the same content and door state.
	await _move(tree, player, a1.to_global(Vector3(0, 1.0, 0)))
	_expect(level, [true, true, true, false], "back in A1")
	if _count(a1) != a1_nodes or _count(a2) != a2_nodes:
		fail("piece node counts changed by streaming")
	if a1_arena.get_state() != Arena.State.IDLE:
		fail("A1 arena state changed by streaming")
	if _state_of(door) != door_before:
		fail("A1 exit door changed: %s -> %s" % [door_before, _state_of(door)])
	_cleanup(tree, level)


func test_active_arena_stays_on() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	if level == null:
		fail("failed to load level 2")
		return
	var player: Node3D = level.get_node("Player") as Node3D
	var a1: Node3D = level.get_node("A1CrusherPit") as Node3D
	(a1.get_node("Arena") as Arena).start_arena(player)
	var a2: Node3D = level.get_node("A2HangingDerrick") as Node3D
	await _move(tree, player, a2.to_global(Vector3(0, 1.0, 0)))
	if not a1.visible or a1.process_mode == Node.PROCESS_MODE_DISABLED:
		fail("A1 must stay on while its arena is active")
	_cleanup(tree, level)


func test_dressing_has_visibility_ranges() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	if level == null:
		fail("failed to load level 2")
		return
	var checked: int = 0
	var batches: int = 0
	var roots: Array[Node] = []
	for piece_name: String in PIECES:
		var dressing: Node = level.get_node_or_null("%s/Dressing" % piece_name)
		if dressing != null:
			roots.append(dressing)
	roots.append(level.get_node("JunkDressing"))
	for root: Node in roots:
		for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
			if String(n.name).begins_with("InkHull"):
				continue
			var mesh: Mesh = null
			var size := Vector3.ZERO
			if n is MeshInstance3D:
				mesh = (n as MeshInstance3D).mesh
				if mesh != null:
					size = mesh.get_aabb().size * (n as Node3D).global_transform.basis.get_scale().abs()
			elif n is MultiMeshInstance3D:
				var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
				mesh = mm.mesh
				for i: int in mm.instance_count:
					var s: Vector3 = mm.get_instance_transform(i).basis.get_scale().abs()
					size = size.max(mesh.get_aabb().size * s)
				batches += 1
			if mesh == null:
				continue
			var gi := n as GeometryInstance3D
			var want: float = LevelStreaming.range_for_size(_max_axis(size))
			if not is_equal_approx(gi.visibility_range_end, want):
				fail("%s: range %s, want %s" % [gi.get_path(), gi.visibility_range_end, want])
			if not is_equal_approx(gi.visibility_range_end_margin, 5.0):
				fail("%s: margin %s" % [gi.get_path(), gi.visibility_range_end_margin])
			if gi.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
				fail("%s: fade must be off" % gi.get_path())
			checked += 1
	if checked < 50 or batches < 3:
		fail("expected many dressing meshes, checked %d (%d batches)" % [checked, batches])
	_cleanup(tree, level)


func _max_axis(v: Vector3) -> float:
	var a: Vector3 = v.abs()
	return maxf(a.x, maxf(a.y, a.z))


func _state_of(door: Node) -> String:
	var out: Array[String] = []
	for p: Dictionary in door.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["type"]) != TYPE_OBJECT:
			out.append("%s=%s" % [p["name"], door.get(p["name"])])
	return ",".join(out)


func _move(tree: SceneTree, player: Node3D, to: Vector3) -> void:
	player.global_position = to
	await tree.process_frame
	await tree.process_frame


func _expect(level: Node, want: Array, label: String) -> void:
	for i: int in PIECES.size():
		var piece: Node3D = level.get_node(PIECES[i]) as Node3D
		var on: bool = piece.visible and piece.process_mode != Node.PROCESS_MODE_DISABLED
		if on != want[i]:
			fail("%s: %s should be %s" % [label, PIECES[i], "on" if want[i] else "off"])


func _count(root: Node) -> int:
	return root.find_children("*", "", true, false).size()


func _load(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	tree.root.add_child(inst)
	for i: int in 4:
		await tree.physics_frame
	return inst as Node3D


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
