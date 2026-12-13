extends RefCounted
## Level 4 and 5 pieces are baked (game/tools/bake_csg.gd): no CSG nodes, at most 10 trimesh shapes, every non-CSG
## node of the blockout still at its path, and the baked colliders answer rays and a walking body like the CSG
## blockout does.

const PIECES: Array[Dictionary] = [
	{"baked": "res://levels/level4/l4_a1_checkpoint_rampart.tscn", "blockout": "res://levels/level4/blockout/l4_a1_checkpoint_rampart_blockout.tscn"},
	{"baked": "res://levels/level4/l4_c4a_perimeter_trench.tscn", "blockout": "res://levels/level4/blockout/l4_c4a_perimeter_trench_blockout.tscn"},
	{"baked": "res://levels/level4/l4_a2_killing_yard.tscn", "blockout": "res://levels/level4/blockout/l4_a2_killing_yard_blockout.tscn"},
	{"baked": "res://levels/level4/l4_c4b_armory_gallery.tscn", "blockout": "res://levels/level4/blockout/l4_c4b_armory_gallery_blockout.tscn"},
	{"baked": "res://levels/level5/l5_boss_heart.tscn", "blockout": "res://levels/level5/blockout/l5_boss_heart_blockout.tscn"},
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
		var csg: int = _count_csg(root)
		if csg != 0:
			fail("%s still has %d CSG nodes" % [piece["baked"], csg])
		var trimesh: int = _count_trimesh(root)
		if trimesh > MAX_TRIMESH:
			fail("%s has %d ConcavePolygonShape3D, at most %d allowed" % [piece["baked"], trimesh, MAX_TRIMESH])
		if _count_class(root, "MeshInstance3D") == 0:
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


## The hazard chevron shader draws from each box's own object-space coordinates, so merging those boxes into one
## mesh turns the floor chevrons into long stripes: every chevron box must stay its own BoxMesh at its own transform.
func test_chevron_boxes_keep_their_own_object_space() -> void:
	var seen: int = 0
	for piece: Dictionary in PIECES:
		var blockout: Node3D = _load(String(piece["blockout"]))
		var baked: Node3D = _load(String(piece["baked"]))
		if blockout == null or baked == null:
			continue
		var meshes: Array[Node] = baked.find_children("*", "MeshInstance3D", true, false)
		for node: Node in blockout.find_children("*", "CSGBox3D", true, false):
			var box := node as CSGBox3D
			if not _is_chevron(box.material):
				continue
			seen += 1
			var want: Transform3D = _to_root(box, blockout)
			var found: bool = false
			for candidate: Node in meshes:
				var mi := candidate as MeshInstance3D
				var mesh := mi.mesh as BoxMesh
				if mesh != null and mesh.size.is_equal_approx(box.size) and _to_root(mi, baked).is_equal_approx(want) \
						and _is_chevron(mesh.material):
					found = true
					break
			if not found:
				fail("%s: chevron box %s has no mesh of its own" % [piece["baked"], blockout.get_path_to(box)])
		blockout.free()
		baked.free()
	if seen < 20:
		fail("only %d chevron boxes found in the blockouts" % seen)


func _is_chevron(material: Material) -> bool:
	var shader_material := material as ShaderMaterial
	return shader_material != null and shader_material.shader.resource_path.ends_with("hazard_chevron.gdshader")


func _to_root(node: Node3D, root: Node) -> Transform3D:
	var xf: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != root:
		if parent is Node3D:
			xf = (parent as Node3D).transform * xf
		parent = parent.get_parent()
	return xf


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
			# Saved properties are the same too (a scene that sets a script's `_init` default back to the
			# `@export` default, like `start_locked = false` on a BlastShutter, loses it when packed).
			for prop: Dictionary in node.get_property_list():
				if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) == 0 or String(prop["name"]) in ["owner", "unique_name_in_owner"]:
					continue
				var pname: StringName = StringName(prop["name"])
				var want: Variant = node.get(pname)
				var got: Variant = twin.get(pname)
				if typeof(want) != typeof(got) or (typeof(want) != TYPE_OBJECT and want != got):
					fail("%s: %s.%s is %s, was %s" % [piece["baked"], rel, pname, str(got), str(want)])
			if node is Marker3D or node.is_in_group(&"grapple_point") or String(node.name) in ["Start", "End"]:
				markers += 1
				if twin.get_class() != node.get_class():
					fail("%s: %s is a %s, was %s" % [piece["baked"], rel, twin.get_class(), node.get_class()])
				elif node is Node3D and not (twin as Node3D).transform.is_equal_approx((node as Node3D).transform):
					fail("%s: %s moved" % [piece["baked"], rel])
		if checked < 5:
			fail("%s: only %d nodes compared, expected the whole piece" % [piece["baked"], checked])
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
		var spots: Array = _sample_spots(String(piece["blockout"]))
		var expected: Array = await _drop_all(tree, String(piece["blockout"]), spots)
		var actual: Array = await _drop_all(tree, String(piece["baked"]), spots)
		for i: int in spots.size():
			if absf(float(expected[i]) - float(actual[i])) > TOLERANCE_M:
				fail("%s drop %d rests at y %.3f on the blockout but %.3f baked" % [piece["baked"], i, float(expected[i]), float(actual[i])])


## Collision boxes of the blockout in world space: [centre, half-size-ish x, half-size-ish z].
func _blockout_boxes(path: String) -> Array:
	var root: Node3D = _load(path)
	var out: Array = []
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child: Node in node.get_children():
			stack.append(child)
		if node is CSGBox3D and (node as CSGBox3D).use_collision and (node as CSGBox3D).visible:
			var b := node as CSGBox3D
			var xf: Transform3D = _relative(b, root)
			if b.size.x > 0.4 and b.size.z > 0.4:
				out.append([xf.origin + Vector3(0, b.size.y * 0.5, 0), minf(b.size.x, b.size.z) * 0.4, minf(b.size.x, b.size.z) * 0.4])
	root.free()
	return out


func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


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
		var z: float = c.z + rng.randf_range(-float(box[2]), float(box[2]))
		rays.append([Vector3(x, c.y + 40.0, z), Vector3(x, c.y - 40.0, z)])
	for i: int in 6:
		var box: Array = boxes[rng.randi() % boxes.size()]
		var c: Vector3 = box[0]
		var y: float = c.y + rng.randf_range(-0.5, 0.5)
		if i % 2 == 0:
			# (40.37 m, not 40: a ray that starts exactly on a box face is a coin flip)
			rays.append([Vector3(c.x - 40.37, y, c.z), Vector3(c.x + 40.37, y, c.z)])
		else:
			rays.append([Vector3(c.x, y, c.z - 40.37), Vector3(c.x, y, c.z + 40.37)])
	return rays


func _sample_spots(blockout_path: String) -> Array:
	# Only wide tops (at least 2 m each way, the box's own extent is 0.4 of its smaller side): a capsule dropped on a
	# thin wall top slides off either way and says nothing about the collider.
	var boxes: Array = []
	for box: Array in _blockout_boxes(blockout_path):
		if float(box[1]) >= 0.8 and (box[0] as Vector3).y < 12.0:
			boxes.append(box)
	var rng := RandomNumberGenerator.new()
	rng.seed = blockout_path.hash() + 7
	var spots: Array = []
	if boxes.is_empty():
		return spots
	for i: int in 6:
		var box: Array = boxes[rng.randi() % boxes.size()]
		var c: Vector3 = box[0]
		spots.append(Vector3(c.x + rng.randf_range(-float(box[1]), float(box[1])) * 0.5, c.y + 6.0, c.z + rng.randf_range(-float(box[2]), float(box[2])) * 0.5))
	return spots


## Hit position (or null) of each ray against one freshly loaded scene.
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


## Final height of a capsule body dropped at each spot and moved with `move_and_slide`.
func _drop_all(tree: SceneTree, path: String, spots: Array) -> Array:
	var root: Node3D = _load_clean(path)
	var out: Array = []
	if root == null:
		for s: Variant in spots:
			out.append(0.0)
		return out
	tree.root.add_child(root)
	for i: int in 4:
		await tree.physics_frame
	var bodies: Array[CharacterBody3D] = []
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
		bodies.append(body)
	for step: int in 90:
		for b: CharacterBody3D in bodies:
			b.velocity.y -= 30.0 * get_physics_delta(tree)
			b.move_and_slide()
		await tree.physics_frame
	for b: CharacterBody3D in bodies:
		out.append(b.global_position.y)
	tree.root.remove_child(root)
	root.free()
	return out


func get_physics_delta(_tree: SceneTree) -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


## A scene with the Player, HUD and enemies taken out: only the piece's own geometry is compared.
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
