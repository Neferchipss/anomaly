extends RefCounted
## #664: Level 4's Ledger layer. Counts what the level holds (12 marked Breakables, 5 distinct Remnants,
## 2 Secrets, one an `any` tool Secret), checks nothing is buried in geometry, plays the Secrets
## (the padlock, then the hook and the blast on the one `any` pocket) and the cover-crate swap.

const SCENE_PATH := "res://levels/level4/level_4.tscn"
const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")
## Level-space (x, z) rectangles of the two arenas (Checkpoint Rampart, Killing Yard incl. its annex).
const ARENAS: Array = [Rect2(-17.0, -266.0, 34.0, 28.0), Rect2(-88.0, -500.0, 50.0, 76.0)]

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
	for rect: Rect2 in ARENAS:
		if rect.has_point(Vector2(pos.x, pos.z)):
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
		if prop.level_id != &"level_4":
			fail("%s is not level_4" % prop.name)
		if _in_arena(prop.global_position):
			in_arena += 1
	if ids.size() != 12 or ids.has(&""):
		fail("marked props need 12 distinct prop_ids, got %d" % ids.size())
	if in_arena > 3:
		fail("at most 3 marked props inside the arenas, got %d" % in_arena)
	var cover_arenas: Dictionary = {}
	for crate: Node in cover:
		if crate.marked:
			fail("cover crate %s must not be marked" % crate.name)
		cover_arenas[crate.arena_id] = true
	if cover.size() < 8 or not (cover_arenas.has(&"l4_a1_checkpoint_rampart") and cover_arenas.has(&"l4_a2_killing_yard")):
		fail("expected cover-crate Breakables in both arenas, got %d in %s" % [cover.size(), str(cover_arenas.keys())])
	var remnants: Array = []
	_all(scene, remnants, load("res://pickups/remnant/remnant_pickup.gd"))
	var remnant_ids: Dictionary = {}
	for pickup: Node in remnants:
		var entry: Dictionary = Catalog.CATALOG.get(pickup.remnant_id, {})
		if entry.is_empty() or entry["level_id"] != &"level_4":
			fail("Remnant %s is not a level_4 catalog entry" % pickup.remnant_id)
		if _in_arena(pickup.global_position):
			fail("Remnant %s sits inside an arena" % pickup.remnant_id)
		remnant_ids[pickup.remnant_id] = true
	if remnants.size() != 5 or remnant_ids.size() != 5:
		fail("expected 5 distinct Remnants, got %d (%d distinct)" % [remnants.size(), remnant_ids.size()])
	var pockets: Array = []
	_all(scene, pockets, load("res://systems/secret/secret_pocket.gd"))
	if pockets.size() != 2:
		fail("expected 2 Secrets, got %d" % pockets.size())
	var tools: Array = pockets.filter(func(p: Node) -> bool: return p.tool != &"")
	if tools.size() != 1 or tools[0].tool != &"any" or tools[0].secret_id != &"l4_tool":
		fail("expected exactly one Secret, l4_tool, with tool = any")
	var open: Array = pockets.filter(func(p: Node) -> bool: return p.tool == &"")
	if open.size() != 1 or open[0].secret_id != &"l4_open":
		fail("expected one padlock Secret, l4_open")
	var locks: Array = []
	_all(scene, locks, load("res://systems/secret/secret_padlock.gd"))
	if locks.size() != 1 or locks[0].get_node_or_null(locks[0].pocket) != open[0]:
		fail("the padlock must open l4_open")
	var contraband: Array = []
	_all(scene, contraband, load("res://levels/level4/l4_contraband.gd"))
	if contraband.size() != 1 or contraband[0].contraband_id != &"l4_contraband":
		fail("expected the l4_contraband in the Tool Secret")
	# the Tool Secret is in the Armory Gallery (level z -277 .. -475), off its centre line
	if tools.size() == 1:
		var at: Vector3 = tools[0].global_position
		if at.z > -277.0 or at.z < -330.0:
			fail("the Tool Secret must sit in the Armory Gallery hall, got %s" % str(at))
	_free(tree, scene)


func test_nothing_is_buried_in_geometry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var items: Array = []
	_all(scene, items, load("res://systems/breakable/breakable.gd"))
	_all(scene, items, load("res://pickups/remnant/remnant_pickup.gd"))
	_all(scene, items, load("res://levels/level4/l4_contraband.gd"))
	for item: Node3D in items:
		if item.get(&"kind") == "cover_crate":
			continue # placed from the slab it replaces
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
	var open: SecretPocket = scene.get_node("L4Ledger/Secrets/OpenSecret")
	var tool_pocket: SecretPocket = scene.get_node("L4Ledger/Secrets/ToolSecret")
	# a body hit leaves the padlock shut, the amber weakpoint opens it
	var lock: Node = scene.get_node("L4Ledger/Secrets/OpenSecret/Padlock")
	(lock.get_node("Body") as Hurtbox).hit(20.0, null)
	if open.is_open:
		fail("a body hit opened the padlock")
	(lock.get_node("Weakpoint") as Hurtbox).hit(20.0, null)
	for i: int in 30:
		await tree.physics_frame
	if not open.is_open:
		fail("a weakpoint hit did not open l4_open")
	# the `any` pocket has both a dead hook and a vent plate, inert until the tool is owned
	var unlocks: Node = scene.get_node("Player/ToolUnlocks")
	var none: Array[StringName] = []
	unlocks.call(&"start_with", none)
	var plate: Node3D = tool_pocket.get_node("Door/VentPlate")
	var hook: Node3D = tool_pocket.get_node_or_null("DeadHook")
	Events.explosion.emit(plate.global_position, 4.0, 10.0, null)
	if hook == null:
		fail("the any pocket needs its dead hook")
	if tool_pocket.is_open:
		fail("the tool pocket opened before the satchel was owned")
	unlocks.call(&"unlock", &"satchel")
	Events.explosion.emit(plate.global_position, 4.0, 10.0, null)
	if not tool_pocket.is_open:
		fail("a satchel blast did not open l4_tool")
	_free(tree, scene)

	# the same pocket on a fresh run opens to the hook
	var scene2: Node3D = await _load(tree)
	var pocket2: SecretPocket = scene2.get_node("L4Ledger/Secrets/ToolSecret")
	scene2.get_node("Player/ToolUnlocks").call(&"start_with", none)
	Events.grapple_started.emit(pocket2.get_node("DeadHook"))
	if pocket2.is_open:
		fail("the dead hook opened the pocket before the grapple was owned")
	scene2.get_node("Player/ToolUnlocks").call(&"unlock", &"grapple")
	for i: int in 3:
		await tree.physics_frame
	Events.grapple_started.emit(pocket2.get_node("DeadHook"))
	if not pocket2.is_open:
		fail("a grapple hit on the dead hook did not open l4_tool")
	_free(tree, scene2)


func test_cover_crates_take_over_the_sandbags_and_barriers() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	# #1792: the Rampart is baked too: the slab is a kept mesh, its collision the shape of the same name
	var slab := scene.get_node("A1CheckpointRampart/Geometry/Cover/Sandbags_SW") as MeshInstance3D
	var slab_shape := scene.get_node("A1CheckpointRampart/Geometry/Cover/BakedCollision/Sandbags_SW") as CollisionShape3D
	if not slab_shape.disabled or slab.visible:
		fail("the sandbag slab should stop colliding and hide once cover crates replace it")
	# #792: the yard is baked, so a barrier is its kept mesh plus the BakedCollision shape of the same name
	var yard_slab := scene.get_node("A2KillingYard/Geometry/Cover/Barrier1") as MeshInstance3D
	var yard_shape := scene.get_node("A2KillingYard/BakedCollision/Barrier1") as CollisionShape3D
	if not yard_shape.disabled or yard_slab.visible:
		fail("the yard barrier slab should stop colliding and hide")
	var crate: Breakable = scene.get_node("L4Ledger/Breakables/Cover_Sandbags_SW_0")
	if crate.marked or crate.arena_id != &"l4_a1_checkpoint_rampart":
		fail("a cover crate belongs to its arena and is never marked")
	crate.apply_damage(10.0, null)
	await tree.physics_frame
	crate.apply_damage(10.0, null)
	if not crate.is_broken:
		fail("two hits should break a cover crate")
	_free(tree, scene)
