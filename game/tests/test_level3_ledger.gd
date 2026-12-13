extends RefCounted
## #663: Level 3's Ledger layer. Counts what the level holds (12 marked Breakables, 5 distinct Remnants,
## 2 Secrets, one a satchel tool Secret), checks nothing is buried in geometry, and plays the two Secrets.

## #1511: the Bazaar / Plaza street left Level 3; this is its old assembly until #1510 puts it in Level 2.
const SCENE_PATH := "res://tests/fixtures/l3_street_assembly.tscn"
const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")
## Level-space z ranges of the two arenas (A1 Slanted Bazaar, A2 Overpass Plaza).
const ARENA_Z: Array = [Vector2(-285.0, -230.0), Vector2(-566.0, -524.0)]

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
		if prop.level_id != &"level_3":
			fail("%s is not level_3" % prop.name)
		if _in_arena(prop.global_position):
			in_arena += 1
	if ids.size() != 12 or ids.has(&""):
		fail("marked props need 12 distinct prop_ids, got %d" % ids.size())
	if in_arena > 3:
		fail("at most 3 marked props inside arenas, got %d" % in_arena)
	if cover.size() < 4:
		fail("expected cover-crate Breakables in both arenas, got %d" % cover.size())
	for crate: Node in cover:
		if crate.marked:
			fail("cover crate %s must not be marked" % crate.name)
	var remnants: Array = []
	_all(scene, remnants, load("res://pickups/remnant/remnant_pickup.gd"))
	var remnant_ids: Dictionary = {}
	for pickup: Node in remnants:
		var entry: Dictionary = Catalog.CATALOG.get(pickup.remnant_id, {})
		if entry.is_empty() or entry["level_id"] != &"level_3":
			fail("Remnant %s is not a level_3 catalog entry" % pickup.remnant_id)
		remnant_ids[pickup.remnant_id] = true
	if remnants.size() != 5 or remnant_ids.size() != 5:
		fail("expected 5 distinct Remnants, got %d (%d distinct)" % [remnants.size(), remnant_ids.size()])
	var pockets: Array = []
	_all(scene, pockets, load("res://systems/secret/secret_pocket.gd"))
	if pockets.size() != 2:
		fail("expected 2 Secrets, got %d" % pockets.size())
	var tools: Array = pockets.filter(func(p: Node) -> bool: return p.tool != &"")
	if tools.size() != 1 or tools[0].tool != &"satchel" or tools[0].secret_id != &"l3_tool":
		fail("expected exactly one Secret, l3_tool, with tool = satchel")
	var open: Array = pockets.filter(func(p: Node) -> bool: return p.tool == &"")
	if open.size() != 1 or open[0].secret_id != &"l3_open":
		fail("expected one padlock Secret, l3_open")
	var locks: Array = []
	_all(scene, locks, load("res://systems/secret/secret_padlock.gd"))
	if locks.size() != 1 or locks[0].get_node_or_null(locks[0].pocket) != open[0]:
		fail("the padlock must open l3_open")
	var contraband: Array = []
	_all(scene, contraband, load("res://levels/level3/l3_contraband.gd"))
	if contraband.size() != 1 or contraband[0].contraband_id != &"l3_contraband":
		fail("expected the l3_contraband in the Tool Secret")
	_free(tree, scene)


func test_nothing_is_buried_in_geometry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var items: Array = []
	_all(scene, items, load("res://systems/breakable/breakable.gd"))
	_all(scene, items, load("res://pickups/remnant/remnant_pickup.gd"))
	_all(scene, items, load("res://levels/level3/l3_contraband.gd"))
	for item: Node3D in items:
		if item.get_parent().name == "Breakables" and item.get(&"kind") == "cover_crate" and String(item.name).begins_with("CoverCrate_A1"):
			continue # sits on its own step crate by design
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


func test_the_padlock_and_the_vent_open_their_pockets() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var open: SecretPocket = scene.get_node("L3Ledger/Secrets/OpenSecret")
	var vent: SecretPocket = scene.get_node("L3Ledger/Secrets/ToolSecret")
	# a body hit leaves the padlock shut, the amber weakpoint opens it
	var lock: Node = scene.get_node("L3Ledger/Secrets/OpenSecret/Padlock")
	(lock.get_node("Body") as Hurtbox).hit(20.0, null)
	if open.is_open:
		fail("a body hit opened the padlock")
	(lock.get_node("Weakpoint") as Hurtbox).hit(20.0, null)
	for i: int in 30:
		await tree.physics_frame
	if not open.is_open:
		fail("a weakpoint hit did not open l3_open")
	# the vent ignores a blast until the satchel is owned, then opens to one
	var unlocks: Node = scene.get_node("Player/ToolUnlocks")
	var plate: Node3D = vent.get_node("Door/VentPlate")
	Events.explosion.emit(plate.global_position, 4.0, 10.0, null)
	if vent.is_open:
		fail("the vent opened before the satchel was owned")
	unlocks.call(&"unlock", &"satchel")
	Events.explosion.emit(plate.global_position, 4.0, 10.0, null)
	if not vent.is_open:
		fail("a satchel blast did not open l3_tool")
	_free(tree, scene)


func test_a_cover_crate_takes_over_its_step_crate() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var step := scene.get_node("A1SlantedBazaar/Geometry/Cover/BusHull_1_StepCrate") as Node3D
	var step_box := scene.get_node("A1SlantedBazaar/BakedCollision/BusHull_1_StepCrate") as CollisionShape3D
	var crate: Breakable = scene.get_node("L3Ledger/Breakables/CoverCrate_A1_1")
	if not step_box.disabled:
		fail("the step crate still collides on its own")
	if not step.visible:
		fail("the step crate should show until it is broken")
	crate.apply_damage(10.0, null)
	await tree.physics_frame
	crate.apply_damage(10.0, null)
	if not crate.is_broken or step.visible:
		fail("two hits should break the cover crate and hide its step crate")
	_free(tree, scene)
