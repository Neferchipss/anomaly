extends RefCounted
## #779: Level 1 only draws and runs what is near the player. Walking the player marker through the piece
## boundaries leaves the current and neighbouring pieces on, hides pieces two away, and brings them back intact.

const SCENE_PATH := "res://levels/level1/level_1.tscn"
const PIECES: Array[String] = ["Onboarding", "A1DryCistern", "A2WindmillBasin", "RiggersGap", "CrusherPit"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_size_classes() -> void:
	if LevelStreaming.range_for_size(0.5) != 60.0:
		fail("small should be 60 m")
	if LevelStreaming.range_for_size(2.0) != 120.0:
		fail("medium should be 120 m")
	if LevelStreaming.range_for_size(9.0) != 250.0:
		fail("landmark should be 250 m")


func test_walking_the_route_switches_pieces() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Level1 = await _load(tree)
	if level == null:
		fail("failed to load level 1")
		return
	var player: Node3D = level.get_node("Player") as Node3D
	var a1: Node3D = level.get_node("A1DryCistern") as Node3D
	var a2: Node3D = level.get_node("A2WindmillBasin") as Node3D
	# Level start: onboarding + A1 on, the rest off.
	_expect(level, [true, true, false, false, false], "start")
	# State to keep: an A2 pickup / door count, and the enemy count under A2.
	var a2_nodes_before: int = _count(a2)
	var a1_arena: Node = a1.find_child("Arena", true, false)
	for i: int in PIECES.size():
		var piece: Node3D = level.get_node(PIECES[i]) as Node3D
		player.global_position = Vector3(0.0, piece.global_position.y + 1.0, Level1.PIECE_STARTS[i] - 1.0)
		await tree.process_frame
		await tree.process_frame
		var want: Array = []
		for j: int in PIECES.size():
			want.append(absi(i - j) <= 1)
		_expect(level, want, "in %s" % PIECES[i])
	# #1509: the one sun must not switch off with the piece it was authored in.
	for n: Node in level.find_children("*", "DirectionalLight3D", true, false):
		if not (n as DirectionalLight3D).is_visible_in_tree():
			fail("the sun is streamed off in the Crusher Pit")
	# Standing in the Crusher Pit: A1 two+ away must be disabled and hidden, not just invisible.
	if a1.process_mode != Node.PROCESS_MODE_DISABLED or a1.visible:
		fail("A1 should be hidden and disabled from the Crusher Pit")
	# Back to A1: A2 two away is off, A1 is on again with the same content.
	player.global_position = Vector3(0, a1.global_position.y + 1.0, Level1.PIECE_STARTS[1] - 1.0)
	await tree.process_frame
	await tree.process_frame
	_expect(level, [true, true, true, false, false], "back in A1")
	if a1_arena != null and (a1_arena as Arena).get_state() != Arena.State.IDLE:
		fail("A1 arena state changed by streaming")
	if _count(a2) != a2_nodes_before:
		fail("A2 node count changed by streaming")
	# The team's wreck stays visible from everywhere.
	var wreck: Node3D = level.get_node_or_null("WreckBackdrop") as Node3D
	if wreck == null or not wreck.is_visible_in_tree():
		fail("wreck landmark must stay visible while A2 is off")
	_cleanup(tree, level)


func test_active_arena_stays_on() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Level1 = await _load(tree)
	if level == null:
		fail("failed to load level 1")
		return
	var player: Node3D = level.get_node("Player") as Node3D
	var a1: Node3D = level.get_node("A1DryCistern") as Node3D
	var arena: Arena = a1.find_child("Arena", true, false) as Arena
	if arena == null:
		fail("A1 has no Arena")
		_cleanup(tree, level)
		return
	arena.start_arena(player)
	# Walk two pieces away while the fight is on: the fighting arena's piece must stay on.
	var a2: Node3D = level.get_node("A2WindmillBasin") as Node3D
	player.global_position = a2.global_position + Vector3(0, 1.0, -1.0)
	await tree.process_frame
	await tree.process_frame
	if not a1.visible or a1.process_mode == Node.PROCESS_MODE_DISABLED:
		fail("A1 must stay on while its arena is active")
	_cleanup(tree, level)


func test_dressing_has_visibility_ranges() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Level1 = await _load(tree)
	if level == null:
		fail("failed to load level 1")
		return
	var checked: int = 0
	for piece_name: String in ["A1DryCistern", "A2WindmillBasin"]:
		var piece: Node = level.get_node(piece_name)
		for n: Node in piece.find_children("*", "Node3D", true, false):
			var sc: Script = n.get_script() as Script
			if sc == null or not (sc.resource_path.ends_with("dry_cistern_prop.gd") or sc.resource_path.ends_with("windmill_basin_prop.gd")):
				continue
			var inv: Transform3D = (n as Node3D).global_transform.affine_inverse()
			var scl: Vector3 = (n as Node3D).global_transform.basis.get_scale().abs()
			for m: Node in n.find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				if mi.mesh == null:
					continue
				var dims: Vector3 = ((inv * mi.global_transform) * mi.mesh.get_aabb()).size * scl
				var longest: float = maxf(dims.x, maxf(dims.y, dims.z))
				var want: float = LevelStreaming.range_for_size(longest)
				if not is_equal_approx(mi.visibility_range_end, want):
					fail("%s: range %s, want %s (size %.2f)" % [mi.get_path(), mi.visibility_range_end, want, longest])
				checked += 1
	if checked < 20:
		fail("expected many dressing meshes, checked %d" % checked)
	_cleanup(tree, level)


func _expect(level: Node, want: Array, label: String) -> void:
	for i: int in PIECES.size():
		var piece: Node3D = level.get_node(PIECES[i]) as Node3D
		var on: bool = piece.visible and piece.process_mode != Node.PROCESS_MODE_DISABLED
		if on != want[i]:
			fail("%s: %s should be %s" % [label, PIECES[i], "on" if want[i] else "off"])


func _count(root: Node) -> int:
	return root.find_children("*", "", true, false).size()


func _load(tree: SceneTree) -> Level1:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	tree.root.add_child(inst)
	for i: int in 4:
		await tree.physics_frame
	return inst as Level1


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
