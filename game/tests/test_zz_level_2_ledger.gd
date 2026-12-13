extends RefCounted
## #662, #1510, #1926: Level 2's Ledger layers. The level holds what its three arenas held, its full Ledger: 12 marked Breakables,
## 5 Remnants, 2 Secrets (test_level2_ledger_pickups), cover crates in all three arenas, and nothing buried.

const SCENE_PATH := "res://levels/level2/level_2.tscn"
const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load(tree: SceneTree) -> Node3D:
	var inst: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(inst)
	tree.current_scene = inst # Skills finds the player (and its tool locks) through the current scene
	for i: int in 4:
		await tree.physics_frame
	return inst


func _free(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	tree.current_scene = null
	node.free()
	# let the physics server drop this level's bodies: a Player left overlapping the next test's Player at
	# the same spawn gets depenetrated ~0.95 m sideways
	for i: int in 3:
		await tree.physics_frame


func _all(node: Node, out: Array, type_script: Script) -> void:
	if node.get_script() == type_script:
		out.append(node)
	for child: Node in node.get_children():
		_all(child, out, type_script)


func test_the_ledger_counts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var props: Array = []
	_all(scene, props, load("res://systems/breakable/breakable.gd"))
	var marked: Array = props.filter(func(p: Node) -> bool: return p.is_in_group(&"marked_prop"))
	var cover: Array = props.filter(func(p: Node) -> bool: return p.kind == "cover_crate")
	var ids: Dictionary = {}
	for prop: Node3D in marked:
		ids[prop.prop_id] = true
		if prop.level_id != &"level_2":
			fail("%s is not level_2" % prop.name)
	if marked.size() != 12 or ids.size() != 12:
		fail("expected 12 marked Breakables with distinct ids, got %d (%d ids)" % [marked.size(), ids.size()])
	var per_arena: Dictionary = {}
	for crate: Node in cover:
		if crate.marked:
			fail("cover crate %s must not be marked" % crate.name)
		per_arena[crate.arena_id] = int(per_arena.get(crate.arena_id, 0)) + 1
	for arena_id: StringName in [&"l2_a2_hanging_derrick", &"l3_a1_slanted_bazaar", &"l3_a2_overpass_plaza"]:
		if int(per_arena.get(arena_id, 0)) < 2:
			fail("%s needs cover-crate Breakables, got %d" % [arena_id, int(per_arena.get(arena_id, 0))])
	var remnants: Array = []
	_all(scene, remnants, load("res://pickups/remnant/remnant_pickup.gd"))
	var remnant_ids: Dictionary = {}
	for pickup: Node in remnants:
		if not Catalog.CATALOG.has(pickup.remnant_id) or pickup.level_id != &"level_2":
			fail("Remnant %s is not a catalog entry counting for level_2" % pickup.remnant_id)
		remnant_ids[pickup.remnant_id] = true
	if remnants.size() != 5 or remnant_ids.size() != 5:
		fail("expected 5 distinct Remnants, got %d (%d distinct)" % [remnants.size(), remnant_ids.size()])
	await _free(tree, scene)


func test_nothing_is_buried_in_geometry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var items: Array = []
	_all(scene, items, load("res://systems/breakable/breakable.gd"))
	_all(scene, items, load("res://pickups/remnant/remnant_pickup.gd"))
	_all(scene, items, load("res://levels/level3/l3_contraband.gd"))
	for item: Node3D in items:
		if item.get(&"kind") == "cover_crate":
			continue # they stand where their cover slab stood
		var query := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.3
		query.shape = sphere
		query.collision_mask = 1
		query.transform = Transform3D(Basis.IDENTITY, item.global_position + Vector3.UP * 0.8)
		var self_rid: Array[RID] = []
		if item is CollisionObject3D:
			self_rid.append((item as CollisionObject3D).get_rid())
		query.exclude = self_rid
		query.collide_with_areas = false
		for hit: Dictionary in space.intersect_shape(query, 8):
			var other: Node = hit["collider"]
			if other == item or item.is_ancestor_of(other):
				continue
			fail("%s overlaps %s at %s" % [item.name, other.get_path(), str(item.global_position)])
		# and it stands on something
		var ray := PhysicsRayQueryParameters3D.create(item.global_position + Vector3.UP * 0.5, item.global_position + Vector3.DOWN * 1.2)
		if space.intersect_ray(ray).is_empty():
			fail("%s floats: no floor under %s" % [item.name, str(item.global_position)])
	await _free(tree, scene)


func test_cover_crates_take_over_their_slabs() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var slab := scene.get_node("A2HangingDerrick/Geometry/Cover/LowCover_N") as CSGBox3D
	if slab.use_collision or slab.visible:
		fail("the cover slab should stop colliding and hide once crates stand in its place")
	var crate: Breakable = scene.get_node("Ledger/Breakables/Cover_LowCover_N_0")
	if crate.kind != "cover_crate" or crate.arena_id != &"l2_a2_hanging_derrick":
		fail("the cover crate needs kind cover_crate and its arena id")
	crate.apply_damage(10.0, null)
	await tree.physics_frame
	crate.apply_damage(10.0, null)
	if not crate.is_broken:
		fail("two hits should break a cover crate")
	await _free(tree, scene)
