extends RefCounted
## #665: Level 5's Ledger layer. Counts what the level holds (12 marked Breakables, 5 distinct Remnants,
## 2 Secrets, one an `any` tool Secret), checks nothing is buried in geometry, and plays the Secrets
## (the padlock, then the hook and the blast on the one `any` pocket).

const SCENE_PATH := "res://levels/level5/level_5.tscn"
const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")
## Level-space z range of the one arena (A1 Furnace Foundry floor).
const ARENA_Z: Array = [Vector2(-278.0, -238.0)]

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
	node.queue_free()


func _all(node: Node, out: Array, type_script: Script) -> void:
	if node.get_script() == type_script:
		out.append(node)
	for child: Node in node.get_children():
		_all(child, out, type_script)


func _in_arena(pos: Vector3) -> bool:
	for range_z: Vector2 in ARENA_Z:
		if pos.z >= range_z.x and pos.z <= range_z.y:
			return true
	return false


func test_the_ledger_counts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var props: Array = []
	_all(scene, props, load("res://systems/breakable/breakable.gd"))
	var marked: Array = props.filter(func(p: Node) -> bool: return p.marked)
	var cover: Array = props.filter(func(p: Node) -> bool: return p.kind == "cover_crate")
	if marked.size() != 12:
		fail("expected 12 marked Breakables, got %d" % marked.size())
	var ids: Dictionary = {}
	var in_arena: int = 0
	for prop: Node3D in marked:
		ids[prop.prop_id] = true
		if prop.level_id != &"level_5":
			fail("%s is not level_5" % prop.name)
		if _in_arena(prop.global_position):
			in_arena += 1
	if ids.size() != 12 or ids.has(&""):
		fail("marked props need 12 distinct prop_ids, got %d" % ids.size())
	if in_arena > 3:
		fail("at most 3 marked props inside the Furnace Foundry, got %d" % in_arena)
	if cover.size() < 4:
		fail("expected cover-crate Breakables in the Foundry, got %d" % cover.size())
	for crate: Node in cover:
		if crate.marked:
			fail("cover crate %s must not be marked" % crate.name)
	var remnants: Array = []
	_all(scene, remnants, load("res://pickups/remnant/remnant_pickup.gd"))
	var remnant_ids: Dictionary = {}
	for pickup: Node in remnants:
		var entry: Dictionary = Catalog.CATALOG.get(pickup.remnant_id, {})
		if entry.is_empty() or entry["level_id"] != &"level_5":
			fail("Remnant %s is not a level_5 catalog entry" % pickup.remnant_id)
		remnant_ids[pickup.remnant_id] = true
	if remnants.size() != 5 or remnant_ids.size() != 5:
		fail("expected 5 distinct Remnants, got %d (%d distinct)" % [remnants.size(), remnant_ids.size()])
	var pockets: Array = []
	_all(scene, pockets, load("res://systems/secret/secret_pocket.gd"))
	if pockets.size() != 2:
		fail("expected 2 Secrets, got %d" % pockets.size())
	var tools: Array = pockets.filter(func(p: Node) -> bool: return p.tool != &"")
	if tools.size() != 1 or tools[0].tool != &"any" or tools[0].secret_id != &"l5_tool":
		fail("expected exactly one Secret, l5_tool, with tool = any")
	var open: Array = pockets.filter(func(p: Node) -> bool: return p.tool == &"")
	if open.size() != 1 or open[0].secret_id != &"l5_open":
		fail("expected one padlock Secret, l5_open")
	var locks: Array = []
	_all(scene, locks, load("res://systems/secret/secret_padlock.gd"))
	if locks.size() != 1 or locks[0].get_node_or_null(locks[0].pocket) != open[0]:
		fail("the padlock must open l5_open")
	var contraband: Array = []
	_all(scene, contraband, load("res://levels/level5/l5_contraband.gd"))
	if contraband.size() != 1 or contraband[0].contraband_id != &"l5_contraband":
		fail("expected the l5_contraband in the Tool Secret")
	# the Tool Secret is off the walkway: nothing about the route runs through the pocket
	if tools.size() == 1 and absf(tools[0].global_position.x - (-15.0)) < 6.0:
		fail("the Tool Secret must sit off the catwalk's centre line")
	_free(tree, scene)


func test_nothing_is_buried_in_geometry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var items: Array = []
	_all(scene, items, load("res://systems/breakable/breakable.gd"))
	_all(scene, items, load("res://pickups/remnant/remnant_pickup.gd"))
	_all(scene, items, load("res://levels/level5/l5_contraband.gd"))
	for item: Node3D in items:
		if item.get(&"kind") == "cover_crate":
			continue # sits on its own cover box by design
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
	_free(tree, scene)


func test_the_padlock_the_hook_and_the_blast_open_their_pockets() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var open: SecretPocket = scene.get_node("L5Ledger/Secrets/OpenSecret")
	var tool_pocket: SecretPocket = scene.get_node("L5Ledger/Secrets/ToolSecret")
	# a body hit leaves the padlock shut, the amber weakpoint opens it
	var lock: Node = scene.get_node("L5Ledger/Secrets/OpenSecret/Padlock")
	(lock.get_node("Body") as Hurtbox).hit(20.0, null)
	if open.is_open:
		fail("a body hit opened the padlock")
	(lock.get_node("Weakpoint") as Hurtbox).hit(20.0, null)
	for i: int in 30:
		await tree.physics_frame
	if not open.is_open:
		fail("a weakpoint hit did not open l5_open")
	# the `any` pocket has both a dead hook and a vent plate, inert until the tool is owned
	var unlocks: Node = scene.get_node("Player/ToolUnlocks")
	var none: Array[StringName] = []
	unlocks.call(&"start_with", none) # Level 5 starts with every tool; a first-run kit is empty
	var plate: Node3D = tool_pocket.get_node("Door/VentPlate")
	var hook: Node3D = tool_pocket.get_node("DeadHook")
	Events.explosion.emit(plate.global_position, 4.0, 10.0, null)
	if hook == null:
		fail("the any pocket needs its dead hook")
	if tool_pocket.is_open:
		fail("the tool pocket opened before the satchel was owned")
	unlocks.call(&"unlock", &"satchel")
	Events.explosion.emit(plate.global_position, 4.0, 10.0, null)
	if not tool_pocket.is_open:
		fail("a satchel blast did not open l5_tool")
	_free(tree, scene)

	# the same pocket on a fresh run opens to the hook
	var scene2: Node3D = await _load(tree)
	var pocket2: SecretPocket = scene2.get_node("L5Ledger/Secrets/ToolSecret")
	scene2.get_node("Player/ToolUnlocks").call(&"start_with", none)
	Events.grapple_started.emit(pocket2.get_node("DeadHook"))
	if pocket2.is_open:
		fail("the dead hook opened the pocket before the grapple was owned")
	scene2.get_node("Player/ToolUnlocks").call(&"unlock", &"grapple")
	for i: int in 3:
		await tree.physics_frame
	Events.grapple_started.emit(pocket2.get_node("DeadHook"))
	if not pocket2.is_open:
		fail("a grapple hit on the dead hook did not open l5_tool")
	_free(tree, scene2)


func test_a_cover_crate_takes_over_its_cover_box() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	# the assembled level bakes its CSG boxes to meshes (#967): the cover box is then a MeshInstance3D with no body
	var box := scene.get_node("A1Foundry/Geometry/Cover/Cover_N1") as Node3D
	var crate: Breakable = scene.get_node("L5Ledger/Breakables/CoverCrate_N1")
	# the baked arena (#1808) keeps the box as a mesh, its collider is the shape of the same name in BakedCollision
	var baked := scene.get_node_or_null("A1Foundry/BakedCollision/Cover_N1") as CollisionShape3D
	if box.get_node_or_null(^"Body") != null or (box is CSGShape3D and (box as CSGShape3D).use_collision) \
			or (not (box is CSGShape3D) and (baked == null or not baked.disabled)):
		fail("the cover box still collides on its own")
	if not box.visible:
		fail("the cover box should show until it is broken")
	crate.apply_damage(10.0, null)
	await tree.physics_frame
	crate.apply_damage(10.0, null)
	if not crate.is_broken or box.visible:
		fail("two hits should break the cover crate and hide its cover box")
	# the furnace vents keep their timing
	var vents: Array = scene.get_node("A1Foundry").call("get_vents")
	if vents.size() != 2 or not is_equal_approx(vents[0].start_offset_s, 0.0) or not is_equal_approx(vents[1].start_offset_s, 3.5):
		fail("the furnace vents' timing changed")
	_free(tree, scene)
