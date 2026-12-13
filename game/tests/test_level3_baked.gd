extends RefCounted
## Level 3's two arenas are baked (#791, game/tools/bake_csg.gd): no CSG nodes, at most 10 trimesh shapes, every
## non-CSG node of the blockout still at its path, and the baked colliders answer rays and a walking body like the
## CSG blockout does.

const PIECES: Array[Dictionary] = [
	{"baked": "res://levels/level3/l3_a1_slanted_bazaar.tscn", "blockout": "res://levels/level3/blockout/l3_a1_slanted_bazaar_blockout.tscn"},
	{"baked": "res://levels/level3/l3_a2_overpass_plaza.tscn", "blockout": "res://levels/level3/blockout/l3_a2_overpass_plaza_blockout.tscn"},
]
const SAMPLES := 20
const MAX_TRIMESH := 10
const TOLERANCE_M := 0.01

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_baked_pieces_have_no_csg_and_little_trimesh() -> void:
	for piece: Dictionary in PIECES:
		var root: Node3D = _load(String(piece["baked"]))
		if root == null:
			continue
		var csg: int = root.find_children("*", "CSGShape3D", true, false).size()
		if csg != 0:
			fail("%s still has %d CSG nodes" % [piece["baked"], csg])
		var trimesh: int = 0
		for n: Node in root.find_children("*", "CollisionShape3D", true, false):
			if (n as CollisionShape3D).shape is ConcavePolygonShape3D:
				trimesh += 1
		if trimesh > MAX_TRIMESH:
			fail("%s has %d ConcavePolygonShape3D, at most %d allowed" % [piece["baked"], trimesh, MAX_TRIMESH])
		root.free()


func test_blockout_pieces_keep_their_csg_source() -> void:
	for piece: Dictionary in PIECES:
		var root: Node3D = _load(String(piece["blockout"]))
		if root == null:
			continue
		var csg: int = root.find_children("*", "CSGShape3D", true, false).size()
		if csg < 50:
			fail("%s should keep the CSG source (found %d CSG nodes)" % [piece["blockout"], csg])
		root.free()


## Every node the blockout had (markers, grapple points, doors, lights, art hung on a greybox box) is still at its
## path with the same transform. A CSG node that carried art stays as a plain holder of the same name.
func test_every_node_of_the_blockout_still_resolves() -> void:
	for piece: Dictionary in PIECES:
		var blockout: Node3D = _load(String(piece["blockout"]))
		var baked: Node3D = _load(String(piece["baked"]))
		if blockout == null or baked == null:
			continue
		var checked: int = 0
		var markers: int = 0
		for node: Node in blockout.find_children("*", "Node", true, false):
			if node.owner != blockout or (node is CSGShape3D and node.get_child_count() == 0):
				continue
			var rel: NodePath = blockout.get_path_to(node)
			var twin: Node = baked.get_node_or_null(rel)
			if twin == null:
				fail("%s: %s is missing from the baked piece" % [piece["baked"], rel])
				continue
			checked += 1
			if node is Node3D and not (twin as Node3D).transform.is_equal_approx((node as Node3D).transform):
				fail("%s: %s moved" % [piece["baked"], rel])
			if node is Marker3D or node.is_in_group(&"grapple_point"):
				markers += 1
				if twin.get_class() != node.get_class():
					fail("%s: %s is a %s, was %s" % [piece["baked"], rel, twin.get_class(), node.get_class()])
		if checked < 40 or markers < 3:
			fail("%s: only %d nodes / %d markers compared, expected the whole piece" % [piece["baked"], checked, markers])
		blockout.free()
		baked.free()


func test_rays_hit_the_baked_colliders_where_they_hit_the_blockout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for piece: Dictionary in PIECES:
		var rays: Array = _sample_rays(String(piece["blockout"]))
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


func test_a_walking_body_lands_where_it_lands_on_the_blockout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for piece: Dictionary in PIECES:
		var spots: Array = await _flat_spots(tree, String(piece["blockout"]), _sample_spots(String(piece["blockout"])))
		if spots.size() < 5:
			fail("%s: only %d flat drop spots" % [piece["blockout"], spots.size()])
			continue
		var expected: Array = await _drop_all(tree, String(piece["blockout"]), spots)
		var actual: Array = await _drop_all(tree, String(piece["baked"]), spots)
		for i: int in spots.size():
			if (expected[i] as Vector3).distance_to(actual[i] as Vector3) > TOLERANCE_M:
				fail("%s drop %d rests at %s on the blockout but %s baked" % [piece["baked"], i, str(expected[i]), str(actual[i])])


## Collision boxes of the blockout in piece space: [top centre, sample half-width].
func _blockout_boxes(path: String) -> Array:
	var root: Node3D = _load(path)
	var out: Array = []
	if root == null:
		return out
	for node: Node in root.find_children("*", "CSGBox3D", true, false):
		var b := node as CSGBox3D
		if not b.use_collision or b.size.x <= 0.4 or b.size.z <= 0.4:
			continue
		var xf: Transform3D = b.transform
		var up: Node = b.get_parent()
		while up != root:
			if up is Node3D:
				xf = (up as Node3D).transform * xf
			up = up.get_parent()
		out.append([xf.origin + Vector3(0, b.size.y * 0.5, 0), minf(b.size.x, b.size.z) * 0.4])
	root.free()
	return out


func _sample_rays(blockout_path: String) -> Array:
	var boxes: Array = _blockout_boxes(blockout_path)
	var rng := RandomNumberGenerator.new()
	rng.seed = blockout_path.hash()
	var rays: Array = []
	if boxes.is_empty():
		return rays
	# 14 straight down onto random boxes, 6 sideways through random boxes at chest height.
	for i: int in 14:
		var box: Array = boxes[rng.randi() % boxes.size()]
		var c: Vector3 = box[0]
		var x: float = c.x + rng.randf_range(-float(box[1]), float(box[1]))
		var z: float = c.z + rng.randf_range(-float(box[1]), float(box[1]))
		rays.append([Vector3(x, c.y + 40.0, z), Vector3(x, c.y - 40.0, z)])
	for i: int in 6:
		var box: Array = boxes[rng.randi() % boxes.size()]
		var c: Vector3 = box[0]
		var y: float = c.y - 0.5 + rng.randf_range(-0.3, 0.3)
		# (40.37 m, not 40: a ray that starts exactly on a box face is a coin flip)
		if i % 2 == 0:
			rays.append([Vector3(c.x - 40.37, y, c.z), Vector3(c.x + 40.37, y, c.z)])
		else:
			rays.append([Vector3(c.x, y, c.z - 40.37), Vector3(c.x, y, c.z + 40.37)])
	return rays


## Spots over wide tops only: a capsule dropped on a thin wall top slides off and says nothing about the collider.
func _sample_spots(blockout_path: String) -> Array:
	var boxes: Array = []
	for box: Array in _blockout_boxes(blockout_path):
		if float(box[1]) >= 0.8 and (box[0] as Vector3).y < 12.0:
			boxes.append(box)
	var rng := RandomNumberGenerator.new()
	rng.seed = blockout_path.hash() + 7
	var spots: Array = []
	if boxes.is_empty():
		return spots
	for i: int in 60:
		var box: Array = boxes[rng.randi() % boxes.size()]
		var c: Vector3 = box[0]
		var reach: float = float(box[1]) * 0.5
		spots.append(c + Vector3(rng.randf_range(-reach, reach), 3.0, rng.randf_range(-reach, reach)))
	return spots


## The first 8 spots where the whole capsule footprint lands on the same flat top and nothing is in the way: a capsule
## dropped on an edge, or spawned inside a higher box, slides off either way and says nothing about the collider.
func _flat_spots(tree: SceneTree, path: String, spots: Array) -> Array:
	var rays: Array = []
	var around: Array[Vector3] = [Vector3.ZERO, Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]
	for s: Variant in spots:
		for o: Vector3 in around:
			var from: Vector3 = (s as Vector3) + o + Vector3(0, 1.0, 0)
			rays.append([from, from + Vector3(0, -10, 0)])
	var hits: Array = await _cast_all(tree, path, rays)
	var out: Array = []
	for i: int in spots.size():
		var top_y: float = (spots[i] as Vector3).y - 3.0
		var flat: bool = true
		for k: int in around.size():
			var h: Variant = hits[i * around.size() + k]
			flat = flat and h != null and absf((h as Vector3).y - top_y) < 0.05
		if flat and out.size() < 8:
			out.append(spots[i])
	return out


## Hit position (or null) of each ray against one freshly loaded piece.
func _cast_all(tree: SceneTree, path: String, rays: Array) -> Array:
	var root: Node3D = _load_clean(path)
	var out: Array = []
	if root == null:
		for r: Variant in rays:
			out.append(null)
		return out
	tree.root.add_child(root)
	for i: int in 4:
		await tree.physics_frame
		await tree.process_frame
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	for r: Variant in rays:
		var pair: Array = r
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0] as Vector3, pair[1] as Vector3))
		out.append(null if hit.is_empty() else hit["position"])
	tree.root.remove_child(root)
	root.free()
	return out


## Where a capsule body dropped at each spot and moved with `move_and_slide` ends up, one body at a time.
func _drop_all(tree: SceneTree, path: String, spots: Array) -> Array:
	var root: Node3D = _load_clean(path)
	var out: Array = []
	if root == null:
		for s: Variant in spots:
			out.append(Vector3.ZERO)
		return out
	tree.root.add_child(root)
	for i: int in 4:
		await tree.physics_frame
	var delta: float = 1.0 / float(Engine.physics_ticks_per_second)
	for s: Variant in spots:
		var body := CharacterBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.8
		cs.shape = cap
		body.add_child(cs)
		body.position = s as Vector3
		root.add_child(body)
		for step: int in 90:
			body.velocity.y -= 30.0 * delta
			body.move_and_slide()
			await tree.physics_frame
		out.append(body.global_position)
		root.remove_child(body)
		body.free()
	tree.root.remove_child(root)
	root.free()
	return out


## A piece with the Player and HUD taken out: only its own geometry is compared.
func _load_clean(path: String) -> Node3D:
	var root: Node3D = _load(path)
	if root == null:
		return null
	for extra: String in ["Player", "HUD"]:
		var n: Node = root.get_node_or_null(extra)
		if n != null:
			root.remove_child(n)
			n.free()
	return root


func _load(path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		fail("cannot load %s" % path)
		return null
	return packed.instantiate() as Node3D
