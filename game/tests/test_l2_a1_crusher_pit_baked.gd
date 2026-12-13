extends RefCounted
## #1780: the Crusher Pit is baked (game/tools/bake_csg.gd). Same checks as test_level45_baked.gd: no CSG and no
## trimesh, every non-CSG node of the blockout still at its path with the same saved properties, and the baked
## colliders answer rays and a dropped body like the CSG blockout does. Plus the parts only this piece has: the
## scopes Level 1 strips, and the four low cover slabs the Ledger layer swaps for cover crates.

const BAKED := "res://levels/level2/l2_a1_crusher_pit.tscn"
const BLOCKOUT := "res://levels/level2/blockout/l2_a1_crusher_pit_blockout.tscn"
const LEDGER := "res://levels/level2/l2_ledger.tscn"
## Loading, ray and capsule-drop helpers.
const Level45 := preload("res://tests/test_level45_baked.gd")
const TOLERANCE_M := 0.01
## Slab name -> [centre, size], as in the blockout.
const SLABS := {
	"LowCover_N": [Vector3(0, 0.55, -6.5), Vector3(4, 1.1, 1)],
	"LowCover_S": [Vector3(0, 0.55, 6.5), Vector3(4, 1.1, 1)],
	"LowCover_W": [Vector3(-12, 0.55, 0), Vector3(1, 1.1, 4.5)],
	"LowCover_E": [Vector3(12, 0.55, 0), Vector3(1, 1.1, 4.5)],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_csg_no_trimesh_and_the_source_keeps_its_csg() -> void:
	var h: RefCounted = Level45.new()
	var baked: Node3D = h._load(BAKED)
	var blockout: Node3D = h._load(BLOCKOUT)
	if baked == null or blockout == null:
		fail("cannot load the piece or its blockout")
		return
	if h._count_csg(baked) != 0:
		fail("the baked piece still has %d CSG nodes" % h._count_csg(baked))
	if h._count_trimesh(baked) != 0:
		fail("the baked piece has %d ConcavePolygonShape3D" % h._count_trimesh(baked))
	if h._count_csg(blockout) != 49:
		fail("the blockout should keep the 49 CSG shapes, found %d" % h._count_csg(blockout))
	baked.free()
	blockout.free()


func test_every_non_csg_node_of_the_blockout_resolves_at_the_same_path() -> void:
	var h: RefCounted = Level45.new()
	var baked: Node3D = h._load(BAKED)
	var blockout: Node3D = h._load(BLOCKOUT)
	if baked == null or blockout == null:
		fail("cannot load the piece or its blockout")
		return
	var checked: int = 0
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
			fail("%s is missing from the baked piece" % rel)
			continue
		checked += 1
		if twin.get_class() != node.get_class() or twin.get_groups() != node.get_groups():
			fail("%s changed class or groups" % rel)
		for prop: Dictionary in node.get_property_list():
			if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) == 0 or String(prop["name"]) in ["owner", "unique_name_in_owner"]:
				continue
			var pname: StringName = StringName(prop["name"])
			var want: Variant = node.get(pname)
			var got: Variant = twin.get(pname)
			if typeof(want) != typeof(got) or (typeof(want) != TYPE_OBJECT and want != got):
				fail("%s.%s is %s, was %s" % [rel, pname, str(got), str(want)])
	if checked < 100:
		fail("only %d nodes compared, expected the whole piece" % checked)
	blockout.free()
	baked.free()


## Level 1 removes these two from the assembled level, so their meshes and colliders must go with them.
func test_parts_level_1_strips_stay_their_own_nodes() -> void:
	var h: RefCounted = Level45.new()
	var baked: Node3D = h._load(BAKED)
	if baked == null:
		fail("cannot load %s" % BAKED)
		return
	var back: Node = baked.get_node_or_null(^"Geometry/Walls/AlcoveWallBack")
	if not (back is StaticBody3D) or back.find_children("*", "MeshInstance3D", true, false).is_empty():
		fail("AlcoveWallBack should be its own body with its own mesh")
	if baked.get_node_or_null(^"BakedCollision/AlcoveWallBack") != null:
		fail("AlcoveWallBack's collider must not be in the main body")
	var wreck: Node = baked.get_node_or_null(^"Geometry/WreckLandmark")
	if wreck == null or wreck.find_children("*", "MeshInstance3D", true, false).is_empty():
		fail("the wreck meshes should stay under Geometry/WreckLandmark")
	baked.free()


func test_rays_and_dropped_bodies_match_the_blockout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var h: RefCounted = Level45.new()
	var rays: Array = h._sample_rays(BLOCKOUT)
	var expected: Array = await h._cast_all(tree, BLOCKOUT, rays)
	var actual: Array = await h._cast_all(tree, BAKED, rays)
	var hits: int = 0
	for i: int in rays.size():
		var e: Variant = expected[i]
		var a: Variant = actual[i]
		if e == null and a == null:
			continue
		if e == null or a == null or (e as Vector3).distance_to(a as Vector3) > TOLERANCE_M:
			fail("ray %d: blockout %s, baked %s" % [i, str(e), str(a)])
			continue
		hits += 1
	if hits < 15:
		fail("only %d sample rays hit anything" % hits)
	var spots: Array = h._sample_spots(BLOCKOUT)
	if spots.is_empty():
		fail("no drop spots")
	var rest_want: Array = await h._drop_all(tree, BLOCKOUT, spots)
	var rest_got: Array = await h._drop_all(tree, BAKED, spots)
	for i: int in spots.size():
		if absf(float(rest_want[i]) - float(rest_got[i])) > TOLERANCE_M:
			fail("drop %d rests at y %.3f on the blockout but %.3f baked" % [i, float(rest_want[i]), float(rest_got[i])])


func test_the_low_cover_slabs_are_meshes_with_the_same_box() -> void:
	var h: RefCounted = Level45.new()
	var baked: Node3D = h._load(BAKED)
	if baked == null:
		fail("cannot load %s" % BAKED)
		return
	for slab_name: String in SLABS:
		var at: Vector3 = SLABS[slab_name][0]
		var size: Vector3 = SLABS[slab_name][1]
		var mesh := baked.get_node_or_null("Geometry/Cover/%s" % slab_name) as MeshInstance3D
		var shape := baked.get_node_or_null("BakedCollision/%s" % slab_name) as CollisionShape3D
		if mesh == null or shape == null or not (shape.shape is BoxShape3D):
			fail("%s needs its own mesh and a box collider of the same name" % slab_name)
			continue
		if not mesh.position.is_equal_approx(at) or not shape.position.is_equal_approx(at):
			fail("%s moved: mesh %s, collider %s" % [slab_name, str(mesh.position), str(shape.position)])
		if not (shape.shape as BoxShape3D).size.is_equal_approx(size):
			fail("%s collider size %s, expected %s" % [slab_name, str((shape.shape as BoxShape3D).size), str(size)])
	baked.free()


func test_cover_crates_replace_the_baked_slabs_and_break() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var h: RefCounted = Level45.new()
	var host := Node3D.new()
	var pit: Node3D = h._load_clean(BAKED)
	var layer: Node3D = h._load(LEDGER)
	if pit == null or layer == null:
		fail("cannot load the pit or the Ledger layer")
		return
	pit.name = "A1CrusherPit"
	host.add_child(pit)
	host.add_child(layer)
	tree.root.add_child(host)
	for i: int in 4:
		await tree.physics_frame
	for slab_name: String in SLABS:
		var mesh := pit.get_node("Geometry/Cover/%s" % slab_name) as Node3D
		var shape := pit.get_node_or_null("BakedCollision/%s" % slab_name) as CollisionShape3D
		if mesh.visible or shape == null or not shape.disabled:
			fail("%s should hide and stop colliding once crates stand in its place" % slab_name)
		var centre: Vector3 = SLABS[slab_name][0]
		var size: Vector3 = SLABS[slab_name][1]
		for i: int in 4:
			var crate := layer.get_node_or_null("Breakables/Cover_%s_%d" % [slab_name, i]) as Breakable
			if crate == null:
				fail("%s: cover crate %d is missing" % [slab_name, i])
				continue
			var step: float = maxf(size.x, size.z) / 4.0
			var offset: float = (float(i) + 0.5) * step - maxf(size.x, size.z) / 2.0
			var want := Vector3(centre.x, 0.0, centre.z)
			if size.x >= size.z:
				want.x += offset
			else:
				want.z += offset
			if not crate.global_position.is_equal_approx(want):
				fail("%s crate %d stands at %s, expected %s" % [slab_name, i, str(crate.global_position), str(want)])
	var first := layer.get_node_or_null(^"Breakables/Cover_LowCover_N_0") as Breakable
	if first != null:
		var hit: Dictionary = host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			first.global_position + Vector3(0, 3, 0), first.global_position + Vector3(0, 0.2, 0)))
		if hit.is_empty() or hit["collider"] != first:
			fail("a cover crate should collide where its slab stood")
		first.apply_damage(10.0, null)
		await tree.physics_frame
		first.apply_damage(10.0, null)
		if not first.is_broken:
			fail("two hits should break a cover crate")
	tree.root.remove_child(host)
	host.free()
	for i: int in 3:
		await tree.physics_frame
