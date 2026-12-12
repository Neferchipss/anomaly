extends RefCounted
## Level 1's Dry Cistern and Windmill Basin are baked (game/tools/bake_csg.gd): no CSG nodes and no trimesh left, every
## non-CSG node of the blockout still at its path, and the baked colliders answer rays like the CSG blockout does.

const PIECES: Array[Dictionary] = [
	{
		"baked": "res://levels/level1/l1_a1_dry_cistern.tscn",
		"blockout": "res://levels/level1/blockout/l1_a1_dry_cistern_blockout.tscn",
		"half": Vector2(14.0, 12.0),
	},
	{
		"baked": "res://levels/level1/l1_a2_windmill_basin.tscn",
		"blockout": "res://levels/level1/blockout/l1_a2_windmill_basin_blockout.tscn",
		"half": Vector2(16.0, 14.0),
	},
]
const SAMPLES := 20
const TOLERANCE_M := 0.01

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_baked_pieces_have_no_csg_and_no_trimesh() -> void:
	for piece: Dictionary in PIECES:
		var root: Node3D = _load(String(piece["baked"]))
		if root == null:
			continue
		var csg: int = _count_csg(root)
		if csg != 0:
			fail("%s still has %d CSG nodes" % [piece["baked"], csg])
		var trimesh: int = _count_trimesh(root)
		if trimesh != 0:
			fail("%s still has %d ConcavePolygonShape3D" % [piece["baked"], trimesh])
		var meshes: int = _count_class(root, "MeshInstance3D")
		if meshes == 0:
			fail("%s has no baked MeshInstance3D" % piece["baked"])
		root.free()


func test_blockout_pieces_keep_their_csg_source() -> void:
	for piece: Dictionary in PIECES:
		var root: Node3D = _load(String(piece["blockout"]))
		if root == null:
			continue
		if _count_csg(root) < 50:
			fail("%s should keep the CSG source (found %d CSG nodes)" % [piece["blockout"], _count_csg(root)])
		root.free()


func test_every_non_csg_node_of_the_blockout_resolves_at_the_same_path() -> void:
	for piece: Dictionary in PIECES:
		var blockout: Node3D = _load(String(piece["blockout"]))
		var baked: Node3D = _load(String(piece["baked"]))
		if blockout == null or baked == null:
			continue
		var checked: int = 0
		var markers: int = 0
		var stack: Array[Node] = [blockout]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			for child: Node in node.get_children():
				stack.append(child)
			if node == blockout or node is CSGShape3D or node.owner != blockout:
				continue
			var rel: NodePath = blockout.get_path_to(node)
			var twin: Node = baked.get_node_or_null(rel)
			if twin == null:
				fail("%s: %s is missing from the baked piece" % [piece["baked"], rel])
				continue
			checked += 1
			if node is Marker3D or node.is_in_group(&"grapple_point") or String(node.name) in ["Start", "End"]:
				markers += 1
				if twin.get_class() != node.get_class():
					fail("%s: %s is a %s, was %s" % [piece["baked"], rel, twin.get_class(), node.get_class()])
				elif node is Node3D and not (twin as Node3D).transform.is_equal_approx((node as Node3D).transform):
					fail("%s: %s moved" % [piece["baked"], rel])
		if checked < 20 or markers < 3:
			fail("%s: only %d nodes / %d markers compared, expected the whole piece" % [piece["baked"], checked, markers])
		blockout.free()
		baked.free()


func test_rays_hit_the_baked_colliders_where_they_hit_the_blockout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for piece: Dictionary in PIECES:
		var rays: Array = _sample_rays(piece["half"] as Vector2, String(piece["baked"]).hash())
		var expected: Array = await _cast_all(tree, String(piece["blockout"]), rays)
		var actual: Array = await _cast_all(tree, String(piece["baked"]), rays)
		var hits: int = 0
		for i: int in rays.size():
			var e: Variant = expected[i]
			var a: Variant = actual[i]
			if e == null and a == null:
				continue
			if e == null or a == null:
				fail("%s ray %d: blockout %s, baked %s" % [piece["baked"], i, str(e), str(a)])
				continue
			hits += 1
			if (e as Vector3).distance_to(a as Vector3) > TOLERANCE_M:
				fail("%s ray %d hits %s on the blockout but %s baked" % [piece["baked"], i, str(e), str(a)])
		if hits < SAMPLES * 3 / 4:
			fail("%s: only %d of %d sample rays hit anything" % [piece["baked"], hits, SAMPLES])


## Section streaming (#779) sets far pieces to PROCESS_MODE_DISABLED; the CSG colliders stay solid then, so the baked
## bodies must too. Props' own bodies leave the physics space in both, so the blockout is the reference.
func test_baked_colliders_stay_solid_when_the_piece_is_streamed_out() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for piece: Dictionary in PIECES:
		var rays: Array = _sample_rays(piece["half"] as Vector2, String(piece["baked"]).hash())
		var expected: Array = await _cast_all(tree, String(piece["blockout"]), rays, Node.PROCESS_MODE_DISABLED)
		var actual: Array = await _cast_all(tree, String(piece["baked"]), rays, Node.PROCESS_MODE_DISABLED)
		var hits: int = 0
		for i: int in rays.size():
			var e: Variant = expected[i]
			var a: Variant = actual[i]
			if e == null and a == null:
				continue
			if e == null or a == null or (e as Vector3).distance_to(a as Vector3) > TOLERANCE_M:
				fail("%s ray %d streamed out: blockout %s, baked %s" % [piece["baked"], i, str(e), str(a)])
				continue
			hits += 1
		if hits < SAMPLES * 3 / 4:
			fail("%s streamed out: only %d of %d sample rays hit anything" % [piece["baked"], hits, SAMPLES])


func _sample_rays(half: Vector2, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rays: Array = []
	# 14 straight down over the arena, 6 sideways across it at chest height from outside the walls.
	for i: int in 14:
		var x: float = rng.randf_range(-half.x, half.x)
		var z: float = rng.randf_range(-half.y, half.y)
		rays.append([Vector3(x, 40.0, z), Vector3(x, -5.0, z)])
	for i: int in 6:
		var y: float = rng.randf_range(0.6, 2.0)
		var along: float = rng.randf_range(-half.y, half.y)
		if i % 2 == 0:
			rays.append([Vector3(-half.x - 6.0, y, along), Vector3(half.x + 6.0, y, along)])
		else:
			rays.append([Vector3(along * half.x / half.y, y, -half.y - 6.0), Vector3(along * half.x / half.y, y, half.y + 6.0)])
	return rays


## Hit position (or null) of each ray against one freshly loaded scene.
func _cast_all(tree: SceneTree, path: String, rays: Array, mode: int = Node.PROCESS_MODE_INHERIT) -> Array:
	var root: Node3D = _load(path)
	var out: Array = []
	if root == null:
		for r: Variant in rays:
			out.append(null)
		return out
	# Player, HUD and enemies would block the rays; the piece's own geometry is what is compared.
	for extra: String in ["Player", "HUD"]:
		var n: Node = root.get_node_or_null(extra)
		if n != null:
			root.remove_child(n)
			n.free()
	tree.root.add_child(root)
	for i: int in 4:
		await tree.physics_frame
	root.process_mode = mode as Node.ProcessMode
	await tree.physics_frame
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	for r: Variant in rays:
		var pair: Array = r
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0] as Vector3, pair[1] as Vector3))
		out.append(null if hit.is_empty() else hit["position"])
	tree.root.remove_child(root)
	root.free()
	return out


func _load(path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		fail("cannot load %s" % path)
		return null
	return packed.instantiate() as Node3D


func _count_csg(node: Node) -> int:
	var n: int = 1 if node is CSGShape3D else 0
	for child: Node in node.get_children():
		n += _count_csg(child)
	return n


func _count_class(node: Node, cls: String) -> int:
	var n: int = 1 if node.get_class() == cls else 0
	for child: Node in node.get_children():
		n += _count_class(child, cls)
	return n


func _count_trimesh(node: Node) -> int:
	var n: int = 0
	if node is CollisionShape3D and (node as CollisionShape3D).shape is ConcavePolygonShape3D:
		n = 1
	for child: Node in node.get_children():
		n += _count_trimesh(child)
	return n
