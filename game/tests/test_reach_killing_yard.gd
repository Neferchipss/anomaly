extends RefCounted
## #1981: the Killing Yard as the game plays it, assembled in Level 3. Nothing solid-looking can be walked through, the player cannot leave it even
## with a chain of satchel jumps, and nothing hangs at head height over the gantry.
## Positions are piece-local.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_player_cannot_walk_through_what_is_drawn() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var yard: Node3D = level.get_node(^"A2KillingYard")
	var player: Player = level.get_node(^"Player")
	# [fault, start (feet), walk direction, the walker must stop before this much travel]
	var walks: Array = [
		["west wall panel", Vector3(-27.0, 0.05, -18.0), Vector3(-1, 0, 0), 1.35],
		["north wall panel", Vector3(-20.0, 0.05, -22.0), Vector3(0, 0, -1), 1.35],
		["floodlight mast", Vector3(-26.5, 0.05, -23.3), Vector3(-1, 0, 0), 1.35],
		["west bunker roof kerb", Vector3(-20.0, 6.55, -11.5), Vector3(0, 0, 1), 1.7],
		["roof sandbag emplacement", Vector3(-24.0, 6.55, -16.0), Vector3(0, 0, -1), 2.4],
	]
	for walk: Array in walks:
		var from: Vector3 = yard.to_global(walk[1])
		var dir: Vector3 = yard.global_basis * (walk[2] as Vector3)
		await _put(tree, player, from, dir)
		Input.action_press(&"move_forward")
		await _frames(tree, 45)
		Input.action_release(&"move_forward")
		var went: float = (player.global_position - from).dot(dir)
		if went > float(walk[3]):
			fail("%s: walked %.2f m, should stop within %.2f m" % [walk[0], went, walk[3]])
	await _unload(tree, level)


func test_no_way_out_over_the_walls() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var yard: Node3D = level.get_node(^"A2KillingYard")
	var player: Player = level.get_node(^"Player")
	# From the lip tops, roofs, gantry and terraces, as high as three satchels carry, outwards at each wall.
	var tries: Array = [
		["north lip", Vector3(0.0, 17.6, -22.0), Vector3(0, 0, -1)],
		["south lip", Vector3(0.0, 17.6, 22.0), Vector3(0, 0, 1)],
		["west lip", Vector3(-27.0, 17.6, 0.0), Vector3(-1, 0, 0)],
		["east lip", Vector3(27.0, 17.6, 15.0), Vector3(1, 0, 0)],
		["over the gantry, north", Vector3(10.0, 24.0, -18.0), Vector3(0, 0, -1)],
		["over the gantry, south", Vector3(10.0, 24.0, 18.0), Vector3(0, 0, 1)],
		["west bunker roof", Vector3(-24.0, 22.0, -18.0), Vector3(-1, 0, 0)],
		["south-west terrace", Vector3(-24.0, 22.0, 19.0), Vector3(-1, 0, 1)],
		["south-east terrace", Vector3(24.0, 22.0, 19.0), Vector3(1, 0, 1)],
		["north bunker roof, very high", Vector3(-18.0, 34.0, -18.0), Vector3(0, 0, -1)],
		["annex, far end", Vector3(40.0, 24.0, 0.0), Vector3(1, 0, 0)],
	]
	for attempt: Array in tries:
		var dir: Vector3 = (yard.global_basis * (attempt[2] as Vector3)).normalized()
		await _put(tree, player, yard.to_global(attempt[1]), dir)
		player.launch(dir * 14.0 + Vector3.UP * 14.0)
		Input.action_press(&"move_forward")
		var worst: Vector3 = Vector3.ZERO
		for i: int in 150:
			await tree.physics_frame
			var at: Vector3 = yard.to_local(player.global_position)
			if at.x < -30.0 or at.x > 45.0 or absf(at.z) > 25.0:
				worst = at
				break
		Input.action_release(&"move_forward")
		if worst != Vector3.ZERO:
			fail("%s: got out of the yard to %s" % [attempt[0], worst])
	await _unload(tree, level)


## The invisible walls stand over the yard only: nothing of the next stretch, the gates or the exit is inside one.
func test_the_high_walls_cross_nothing_else_in_the_level() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var yard: Node3D = level.get_node(^"A2KillingYard")
	var body: StaticBody3D = yard.get_node(^"ReachSolids")
	var walls: Array[Node] = body.find_children("SkyWall*", "CollisionShape3D", false, false)
	if walls.is_empty():
		fail("the yard has no high walls in the assembled level")
	for wall: Node in walls:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = (wall as CollisionShape3D).shape
		query.transform = (wall as CollisionShape3D).global_transform
		query.collide_with_areas = true
		query.exclude = [body.get_rid()]
		for hit: Dictionary in space.intersect_shape(query, 64):
			var other: Node = hit["collider"]
			if not yard.is_ancestor_of(other):
				fail("%s crosses %s" % [wall.name, level.get_path_to(other)])
	await _unload(tree, level)


## The gantry rails had no collider, and solid ones would cut the deck off: none may be drawn without one.
func test_no_ghost_rail_on_the_gantry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for piece: Node in level.get_node(^"A2KillingYard/Dressing/Gantry").get_children():
		if not String(piece.name).begins_with("Rail") or not (piece as Node3D).visible:
			continue
		var query := PhysicsPointQueryParameters3D.new()
		query.position = (piece as Node3D).global_position + Vector3.UP * 0.25
		if space.intersect_point(query, 1).is_empty():
			fail("%s is drawn but can be walked through" % piece.name)
			break
	await _unload(tree, level)


## The blockout box of each trap is drawn where it is solid, and no beam floats at head height over the gantry.
func test_blockout_meshes_match_their_colliders() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var yard: Node3D = level.get_node(^"A2KillingYard")
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for mesh_name: String in ["BakedMesh_14_m_trap", "BakedMesh_11_m_steel"]:
		var mesh: MeshInstance3D = yard.get_node("BakedMeshes/" + mesh_name)
		for vertex: Vector3 in mesh.mesh.get_faces():
			var at: Vector3 = yard.to_local(mesh.global_transform * vertex)
			if mesh_name.ends_with("steel"):
				if absf(at.x) < 3.1 and at.y > 7.2 and at.y < 9.0 and absf(at.z) < 1.8:
					fail("a beam still hangs over the gantry at %s" % at)
					break
				continue
			var near := SphereShape3D.new()
			near.radius = 0.1
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = near
			query.transform = Transform3D(Basis.IDENTITY, mesh.global_transform * vertex)
			if space.intersect_shape(query, 1).is_empty():
				fail("tank trap box drawn without a collider at %s" % at)
				break
	await _unload(tree, level)


## The crate stacks had no collider and are not a legal cover height: whatever crate is drawn must be solid.
func test_no_crate_is_a_ghost() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for group: String in ["A2KillingYard/Dressing/Floor", "A2KillingYard/Dressing/Annex"]:
		for piece: Node in level.get_node(group).get_children():
			if not String(piece.name).contains("Crate") or not (piece as Node3D).visible:
				continue
			var query := PhysicsPointQueryParameters3D.new()
			query.position = (piece as Node3D).global_position
			if space.intersect_point(query, 1).is_empty():
				fail("%s is drawn but can be walked through" % piece.name)
	await _unload(tree, level)


func _load(tree: SceneTree) -> Node3D:
	var level: Node3D = (load("res://levels/level3/level_3.tscn") as PackedScene).instantiate()
	# The arena would lock doors and spawn enemies on the walker.
	var arena: Node = level.get_node(^"A2KillingYard/Arena")
	arena.get_parent().remove_child(arena)
	arena.free()
	tree.root.add_child(level)
	await _frames(tree, 8)
	level.set_process(false)
	return level


func _unload(tree: SceneTree, level: Node3D) -> void:
	level.queue_free()
	await _frames(tree, 2)


func _put(tree: SceneTree, player: Player, at: Vector3, facing: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.global_rotation = Vector3(0.0, atan2(-facing.x, -facing.z), 0.0)
	await _frames(tree, 3)


func _frames(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame
