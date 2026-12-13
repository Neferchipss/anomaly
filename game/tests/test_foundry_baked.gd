extends RefCounted
## #1808: the Furnace Foundry is baked (game/tools/bake_csg.gd): no CSG node, at most 10 trimesh shapes, every
## box of the CSG blockout answered by a same-sized collider of the same name, and rays hit the same points.
## The four low cover boxes are kept as their own meshes (the Ledger puts cover crates on them).

const BAKED := "res://levels/level5/l5_a1_furnace_foundry.tscn"
const BLOCKOUT := "res://levels/level5/blockout/l5_a1_furnace_foundry_blockout.tscn"
const KEPT: Array[String] = [
	"Geometry/Cover/Cover_N1", "Geometry/Cover/Cover_N2", "Geometry/Cover/Cover_S1", "Geometry/Cover/Cover_S2",
]
const RAYS := 20
const TOLERANCE_M := 0.01
const MAX_TRIMESH := 10
const ASSEMBLED: Array[String] = ["res://levels/level3/level_3.tscn", "res://levels/level5/level_5.tscn"]
## Materials of the floor, pit floor and ceiling pieces: Level 3 keeps them out of the sun's shadow map (#782).
const FLAT_MATERIALS: Array[String] = ["m_floor", "m_slag", "m_ceiling"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_csg_little_trimesh_and_kept_cover_boxes() -> void:
	var root: Node3D = _load(BAKED)
	var blockout: Node3D = _load(BLOCKOUT)
	if root == null or blockout == null:
		return
	var csg: int = root.find_children("*", "CSGShape3D", true, false).size()
	if csg != 0:
		fail("the baked arena still has %d CSG nodes" % csg)
	if blockout.find_children("*", "CSGShape3D", true, false).size() < 50:
		fail("the blockout should keep the CSG source")
	var trimesh: int = 0
	for n: Node in root.find_children("*", "CollisionShape3D", true, false):
		if (n as CollisionShape3D).shape is ConcavePolygonShape3D:
			trimesh += 1
	if trimesh > MAX_TRIMESH:
		fail("%d trimesh shapes, at most %d" % [trimesh, MAX_TRIMESH])
	for path: String in KEPT:
		var mesh := root.get_node_or_null(NodePath(path)) as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			fail("kept cover box %s should be a mesh under its old path" % path)
	root.free()
	blockout.free()


func test_every_blockout_box_has_a_same_sized_collider_of_its_name() -> void:
	var root: Node3D = _load(BAKED)
	var blockout: Node3D = _load(BLOCKOUT)
	if root == null or blockout == null:
		return
	var shapes: Dictionary = {}  # name -> CollisionShape3D
	for n: Node in root.find_children("*", "CollisionShape3D", true, false):
		var holder: String = String(n.get_parent().name)
		# a scope that was itself a CSG box becomes a body of the same name with one "Shape"
		shapes[holder if String(n.name) == "Shape" else String(n.name)] = n
	var checked: int = 0
	for n: Node in blockout.find_children("*", "CSGBox3D", true, false):
		var box := n as CSGBox3D
		if not box.use_collision:
			continue
		checked += 1
		var cs := shapes.get(String(box.name)) as CollisionShape3D
		if cs == null:
			fail("no collider for %s" % box.name)
			continue
		var size: Vector3 = Vector3.ZERO
		# The Kites spawn touching their brackets, so those stay hollow trimesh like the CSG was: a solid box
		# pushes a Kite up and leaves it stuck in its chute.
		if String(box.name).begins_with("KiteBracket_"):
			if cs.shape is ConcavePolygonShape3D:
				size = cs.shape.get_debug_mesh().get_aabb().size
		elif cs.shape is BoxShape3D:
			size = (cs.shape as BoxShape3D).size
		if not size.is_equal_approx(box.size):
			fail("%s collider is %s, was %s" % [box.name, str(size), str(box.size)])
		var got: Transform3D = _to_root(cs, root)
		var want: Transform3D = _to_root(box, blockout)
		if not got.is_equal_approx(want):
			fail("%s collider is at %s, was %s" % [box.name, str(got), str(want)])
	if checked < 60:
		fail("only %d collision boxes compared" % checked)
	root.free()
	blockout.free()


func test_twenty_rays_hit_the_same_points() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var rays: Array = _rays()
	if rays.size() != RAYS:
		fail("expected %d rays, built %d" % [RAYS, rays.size()])
	var expected: Array = await _cast(tree, BLOCKOUT, rays)
	var actual: Array = await _cast(tree, BAKED, rays)
	var hits: int = 0
	for i: int in rays.size():
		var e: Variant = expected[i]
		var a: Variant = actual[i]
		if e == null and a == null:
			continue
		if e == null or a == null:
			fail("ray %d: blockout %s, baked %s" % [i, str(e), str(a)])
			continue
		hits += 1
		if (e as Vector3).distance_to(a as Vector3) > TOLERANCE_M:
			fail("ray %d hits %s on the blockout but %s baked" % [i, str(e), str(a)])
	if hits < RAYS:
		fail("only %d of %d rays hit anything" % [hits, RAYS])


## Levels 3 and 5 load the baked arena clean: the Ledger's cover crate takes over the kept box's collider.
func test_assembled_levels_hand_the_cover_boxes_to_the_crates() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ASSEMBLED:
		var level: Node3D = _load(path)
		if level == null:
			continue
		tree.root.add_child(level)
		for i: int in 4:
			await tree.physics_frame
		if not level.get_node("A1Foundry").find_children("*", "CSGShape3D", true, false).is_empty():
			fail("%s: the Foundry has CSG nodes" % path)
		for rel: String in KEPT:
			var shape := level.get_node_or_null(NodePath("A1Foundry/BakedCollision/" + rel.get_file())) as CollisionShape3D
			if shape == null or not shape.disabled:
				fail("%s: %s should be disabled, the cover crate collides in its place" % [path, rel.get_file()])
		tree.root.remove_child(level)
		level.free()


## Level 3's sun shines into the hall through the ceiling: the same pieces as before the bake cast shadows.
func test_level_3_floors_and_ceiling_cast_no_shadow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = _load("res://levels/level3/level_3.tscn")
	if level == null:
		return
	tree.root.add_child(level)
	await tree.physics_frame
	var flat: int = 0
	var solid: int = 0
	for n: Node in level.get_node("A1Foundry").find_children("BakedMesh_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var is_flat: bool = false
		for label: String in FLAT_MATERIALS:
			if String(mi.name).ends_with(label):
				is_flat = true
		var off: bool = mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_flat:
			flat += 1
			if not off:
				fail("%s casts a shadow in Level 3" % mi.name)
		else:
			solid += 1
			if off:
				fail("%s stopped casting a shadow in Level 3" % mi.name)
	if flat < 3 or solid < 5:
		fail("expected floor/ceiling and wall meshes, saw %d flat and %d solid" % [flat, solid])
	tree.root.remove_child(level)
	level.free()


## 4 down onto the kept cover boxes, 10 down onto other floors / decks / ledges, 6 level through the hall.
func _rays() -> Array:
	var rays: Array = []
	for p: Vector3 in [Vector3(-4.3, 0, -12.1), Vector3(4.2, 0, -12.2), Vector3(-3.8, 0, 12.6), Vector3(4.4, 0, 12.4)]:
		rays.append([Vector3(p.x, 4.0, p.z), Vector3(p.x, -4.0, p.z)])
	for p: Vector3 in [
		Vector3(-15.3, 4.0, 3.1), Vector3(15.3, 4.0, -3.1), Vector3(0.7, 2.0, 0.2), Vector3(-6.1, 2.0, 0.3),
		Vector3(0.4, 9.0, -16.3), Vector3(-19.3, 9.0, 2.2), Vector3(5.1, 9.0, 0.6), Vector3(-12.6, 9.0, 13.3),
		Vector3(14.6, 4.0, 8.2), Vector3(-16.8, 9.0, 7.9),
	]:
		rays.append([p, p + Vector3(0.0, -15.0, 0.0)])
	rays.append([Vector3(0.3, 8.4, 0.1), Vector3(-40.0, 8.4, 0.1)])  # west wall
	rays.append([Vector3(0.3, 8.4, 0.1), Vector3(40.0, 8.4, 0.1)])  # east wall
	rays.append([Vector3(3.1, 9.9, 0.1), Vector3(3.1, 30.0, 0.1)])  # ceiling
	rays.append([Vector3(-4.0, 0.5, -6.0), Vector3(-4.0, 0.5, -30.0)])  # into Cover_N1's side
	rays.append([Vector3(0.0, -2.4, 4.0), Vector3(0.0, -2.4, -20.0)])  # Cover_Pit
	rays.append([Vector3(10.0, 13.6, -8.0), Vector3(10.0, 13.6, -30.0)])  # Truss_1
	return rays


func _cast(tree: SceneTree, path: String, rays: Array) -> Array:
	var root: Node3D = _load(path)
	var out: Array = []
	if root == null:
		out.resize(rays.size())
		return out
	for extra: String in ["Player", "HUD"]:
		var n: Node = root.get_node_or_null(extra)
		root.remove_child(n)
		n.free()
	tree.root.add_child(root)
	for i: int in 4:
		await tree.physics_frame
		await tree.process_frame
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	for pair: Array in rays:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0] as Vector3, pair[1] as Vector3))
		out.append(null if hit.is_empty() else hit["position"])
	tree.root.remove_child(root)
	root.free()
	return out


func _to_root(node: Node3D, root: Node) -> Transform3D:
	var xf: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != root:
		if parent is Node3D:
			xf = (parent as Node3D).transform * xf
		parent = parent.get_parent()
	return xf


func _load(path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		fail("cannot load %s" % path)
		return null
	return packed.instantiate() as Node3D
