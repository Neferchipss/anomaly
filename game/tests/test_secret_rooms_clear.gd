extends RefCounted
## #2325: nothing from the level sticks into a secret room. Every `SecretPocket` in Levels 1 and 3 is checked for
## mesh triangles and collision shapes inside the room, shrunk `SHRINK` from the shell.

## The room is the pocket's inside, this far in from the shell (and above the level's floor, which runs under it).
const SHRINK := 0.05

## A scrap container cuts into the Rigger's Gap room; #2310 (PR #2318) moves it, in level files this task does
## not touch. `test_l1_gap_secret_clear.gd` there covers it.
const KNOWN_BLOCKED := "RiggersGap/Dressing/ScrapStacks/container_teal_046/"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level1_secret_rooms_are_clear() -> void:
	await _check_level(1, 3)


func test_level3_secret_rooms_are_clear() -> void:
	await _check_level(3, 2)


func _check_level(number: int, expected: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = (load("res://levels/level%d/level_%d.tscn" % [number, number]) as PackedScene).instantiate()
	tree.root.add_child(level)
	await _ticks(tree, 8)
	var pockets: Array[SecretPocket] = []
	for node: Node in level.find_children("*", "Node3D", true, false):
		if node is SecretPocket:
			pockets.append(node as SecretPocket)
	if pockets.size() != expected:
		fail("L%d: expected %d pockets, found %d" % [number, expected, pockets.size()])
	for pocket: SecretPocket in pockets:
		var label: String = "L%d %s" % [number, level.get_path_to(pocket)]
		_check_meshes(level, pocket, label)
		_check_solids(level, pocket, label)
	tree.root.remove_child(level)
	level.free()
	await _ticks(tree, 2)


## The pockets, their locks and the loot the levels put inside all live in a `*Ledger` layer: not dressing.
func _is_dressing(level: Node, node: Node) -> bool:
	var path: String = String(level.get_path_to(node))
	return not path.get_slice("/", 0).ends_with("Ledger")


## The room in pocket space.
func _room() -> AABB:
	var s: Vector3 = Tune.data.secret_kit_pocket_size
	return AABB(Vector3(-s.x / 2.0, 0.0, -s.z), s).grow(-SHRINK)


func _check_meshes(level: Node, pocket: SecretPocket, label: String) -> void:
	var room: AABB = _room()
	var into: Transform3D = pocket.global_transform.affine_inverse()
	for node: Node in level.find_children("*", "Node3D", true, false):
		if not (node as Node3D).is_visible_in_tree() or not _is_dressing(level, node):
			continue
		# a decal paints whatever is in its box, the room's lining included
		var decal := node as Decal
		if decal != null and (into * decal.global_transform * AABB(-decal.size * 0.5, decal.size)).intersects(room):
			fail("%s: decal %s reaches into the room" % [label, level.get_path_to(node)])
		var found: int = 0
		var where := AABB()
		for placed: Array in _meshes_of(node):
			var mesh: Mesh = placed[0]
			var to_pocket: Transform3D = into * (placed[1] as Transform3D)
			if not (to_pocket * mesh.get_aabb()).intersects(room):
				continue
			var faces: PackedVector3Array = mesh.get_faces()
			for i: int in range(0, faces.size(), 3):
				var inside: PackedVector3Array = _clip(PackedVector3Array(
						[to_pocket * faces[i], to_pocket * faces[i + 1], to_pocket * faces[i + 2]]), room)
				for point: Vector3 in inside:
					where = AABB(point, Vector3.ZERO) if found == 0 else where.expand(point)
					found += 1
		if found > 0:
			fail("%s: mesh of %s is inside the room, at %s" % [label, level.get_path_to(node), where])


## [mesh, its global transform] for every mesh `node` draws.
func _meshes_of(node: Node) -> Array[Array]:
	var out: Array[Array] = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append([(node as MeshInstance3D).mesh, (node as Node3D).global_transform])
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		var multi: MultiMesh = (node as MultiMeshInstance3D).multimesh
		for i: int in multi.instance_count:
			out.append([multi.mesh, (node as Node3D).global_transform * multi.get_instance_transform(i)])
	elif node is CSGShape3D and (node as CSGShape3D).is_root_shape():
		var baked: Array = (node as CSGShape3D).get_meshes()
		if baked.size() == 2:
			out.append([baked[1], (node as Node3D).global_transform * (baked[0] as Transform3D)])
	return out


## What is left of a triangle inside `box`; empty when it does not reach into it.
func _clip(polygon: PackedVector3Array, box: AABB) -> PackedVector3Array:
	for axis: int in 3:
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var edge: float = box.position[axis] if side < 0.0 else box.end[axis]
			polygon = Geometry3D.clip_polygon(polygon, Plane(normal, side * edge))
			if polygon.is_empty():
				return polygon
	return polygon


func _check_solids(level: Node, pocket: SecretPocket, label: String) -> void:
	var room: AABB = _room()
	var box := BoxShape3D.new()
	box.size = room.size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = pocket.global_transform * Transform3D(Basis.IDENTITY, room.get_center())
	query.collision_mask = 0xFFFFFFFF
	for hit: Dictionary in pocket.get_world_3d().direct_space_state.intersect_shape(query, 32):
		var body := hit["collider"] as Node
		if body == null or body is CharacterBody3D or pocket.is_ancestor_of(body) or not _is_dressing(level, body):
			continue
		if String(level.get_path_to(body)).begins_with(KNOWN_BLOCKED):
			continue
		var owner_id: int = (body as CollisionObject3D).shape_find_owner(hit["shape"]) \
				if body is CollisionObject3D else -1
		var part: Node = (body as CollisionObject3D).shape_owner_get_owner(owner_id) as Node if owner_id >= 0 else body
		fail("%s: a solid of %s is inside the room" % [label, level.get_path_to(part)])


func _ticks(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.physics_frame
