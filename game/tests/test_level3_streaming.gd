extends RefCounted
## #781: Level 3 only draws and runs what is near the player. Walking the player marker through the piece
## boundaries leaves the current and neighbouring pieces on, hides pieces two away, and brings them back intact.

const SCENE_PATH := "res://levels/level3/level_3.tscn"
const PIECES: Array[String] = ["ShantyOverpass", "A1SlantedBazaar", "BlastBreach", "A2OverpassPlaza"]
## A z inside each piece (world).
const PIECE_Z: Array[float] = [-100.0, -260.0, -400.0, -540.0]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_walking_the_route_switches_pieces() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Level3 = await _load(tree)
	if level == null:
		fail("failed to load level 3")
		return
	var player: Node3D = level.get_node("Player") as Node3D
	var a1: Node3D = level.get_node("A1SlantedBazaar") as Node3D
	var a2: Node3D = level.get_node("A2OverpassPlaza") as Node3D
	_expect(level, [true, true, false, false], "start")
	var a2_nodes_before: int = _count(a2)
	var a2_arena: Arena = a2.find_child("Arena", true, false) as Arena
	var a2_state: int = a2_arena.get_state() if a2_arena != null else -1
	for i: int in PIECES.size():
		player.global_position = Vector3(0, player.global_position.y, PIECE_Z[i])
		await tree.process_frame
		await tree.process_frame
		var want: Array = []
		for j: int in PIECES.size():
			want.append(absi(i - j) <= 1)
		_expect(level, want, "in %s" % PIECES[i])
	if a1.process_mode != Node.PROCESS_MODE_DISABLED or a1.visible:
		fail("A1 should be hidden and disabled from the plaza")
	player.global_position = Vector3(0, player.global_position.y, PIECE_Z[1])
	await tree.process_frame
	await tree.process_frame
	_expect(level, [true, true, true, false], "back in A1")
	if a2_arena != null and a2_arena.get_state() != a2_state:
		fail("A2 arena state changed by streaming")
	if _count(a2) != a2_nodes_before:
		fail("A2 node count changed by streaming")
	var wreck: Node3D = level.get_node_or_null("WreckLandmark") as Node3D
	if wreck == null or not wreck.is_visible_in_tree():
		fail("wreck must stay visible while the Shanty Overpass is off")
	_cleanup(tree, level)


func test_active_arena_stays_on() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Level3 = await _load(tree)
	if level == null:
		fail("failed to load level 3")
		return
	var player: Node3D = level.get_node("Player") as Node3D
	var a1: Node3D = level.get_node("A1SlantedBazaar") as Node3D
	var arena: Arena = a1.find_child("Arena", true, false) as Arena
	if arena == null:
		fail("A1 has no Arena")
		_cleanup(tree, level)
		return
	arena.start_arena(player)
	player.global_position = Vector3(0, player.global_position.y, PIECE_Z[3])
	await tree.process_frame
	await tree.process_frame
	if not a1.visible or a1.process_mode == Node.PROCESS_MODE_DISABLED:
		fail("A1 must stay on while its arena is active")
	_cleanup(tree, level)


func test_dressing_has_visibility_ranges() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Level3 = await _load(tree)
	if level == null:
		fail("failed to load level 3")
		return
	var checked: int = 0
	var stacks: int = 0
	for piece_name: String in PIECES:
		var piece: Node = level.get_node(piece_name)
		for n: Node in piece.find_children("*", "Node3D", true, false):
			var sc: Script = n.get_script() as Script
			if n is MultiMeshInstance3D and String(n.name).begins_with("Batch_"):
				stacks += 1
				if (n as MultiMeshInstance3D).visibility_range_end < 120.0:
					fail("%s: stack cluster range %s, want >= 120" % [n.get_path(), (n as MultiMeshInstance3D).visibility_range_end])
			if sc == null or not sc.resource_path.ends_with("bazaar_prop.gd"):
				continue
			var inv: Transform3D = (n as Node3D).global_transform.affine_inverse()
			var scl: Vector3 = (n as Node3D).global_transform.basis.get_scale().abs()
			for m: Node in n.find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				if mi.mesh == null or mi.get_parent() is MeshInstance3D and String(mi.name) == "InkHull":
					continue
				var dims: Vector3 = ((inv * mi.global_transform) * mi.mesh.get_aabb()).size * scl
				var want: float = LevelStreaming.range_for_size(maxf(dims.x, maxf(dims.y, dims.z)))
				if not is_equal_approx(mi.visibility_range_end, want) and mi.visibility_range_end != InkHull.RANGE_END_M:
					fail("%s: range %s, want %s" % [mi.get_path(), mi.visibility_range_end, want])
				checked += 1
	if checked < 20:
		fail("expected many dressing meshes, checked %d" % checked)
	if stacks == 0:
		fail("expected stack clusters")
	_cleanup(tree, level)


func _expect(level: Node, want: Array, label: String) -> void:
	for i: int in PIECES.size():
		var piece: Node3D = level.get_node(PIECES[i]) as Node3D
		var on: bool = piece.visible and piece.process_mode != Node.PROCESS_MODE_DISABLED
		if on != want[i]:
			fail("%s: %s should be %s" % [label, PIECES[i], "on" if want[i] else "off"])


func _count(root: Node) -> int:
	return root.find_children("*", "", true, false).size()


func _load(tree: SceneTree) -> Level3:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	tree.root.add_child(inst)
	for i: int in 4:
		await tree.physics_frame
	return inst as Level3


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
