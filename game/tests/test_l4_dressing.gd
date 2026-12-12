extends RefCounted
## Level 4 dressing (#903): the SAM 3D props (sandbags, ammo crates, field radios, jerry cans, gas cylinders,
## cable spools) stand on solid floor, clear of the level, outside the arena fight lanes and away from the grapple
## points, and cost few enough draw items.

const SCENE_PATH := "res://levels/level4/level_4.tscn"
const MIN_PLACEMENTS := 12
## Ground-fight lanes (world x/z rectangles): the open middle of A1's yard and A2's killing yard.
const FIGHT_LANES: Array[Rect2] = [
	Rect2(-8.0, -262.0, 16.0, 20.0),
	Rect2(-78.0, -476.0, 32.0, 40.0),
]
const MIN_GRAPPLE_GAP_M := 2.5
## Draw items the dressing may add to the level. The level's own piece budget (#777, `test_perf_budget.gd`) is far
## larger; this is the share the dressing may take.
const DRAW_ITEM_BUDGET := 100
const PROP_NAMES: Array[String] = ["sandbags", "ammo_crate", "field_radio", "jerry_can", "gas_cylinders", "cable_spool"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_props_on_floor_clear_of_level_and_lanes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var scene: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(scene)
	for i: int in 8:
		await tree.physics_frame
	var dressing: Node3D = scene.get_node_or_null(^"Dressing") as Node3D
	if dressing == null:
		fail("Level4 has no Dressing node")
		scene.free()
		return
	if dressing.get_child_count() < MIN_PLACEMENTS:
		fail("only %d placements, need %d" % [dressing.get_child_count(), MIN_PLACEMENTS])
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var hooks: Array[Node] = tree.get_nodes_in_group(&"grapple_point")
	var kinds: Dictionary = {}
	for prop: Node in dressing.get_children():
		var p3: Node3D = prop as Node3D
		if p3 == null:
			continue
		var exclude: Array[RID] = []
		if prop is CollisionObject3D:
			exclude.append((prop as CollisionObject3D).get_rid())
		for body: Node in prop.find_children("*", "CollisionObject3D", true, false):
			exclude.append((body as CollisionObject3D).get_rid())
		for kind: String in PROP_NAMES:
			if String(prop.scene_file_path).ends_with("/%s.tscn" % kind):
				kinds[kind] = true
		# On the floor: a ray from just above the origin hits solid ground at the origin height.
		var origin: Vector3 = p3.global_position
		var query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 1.0, origin + Vector3.DOWN * 1.0)
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			fail("%s has no floor under it" % prop.name)
		elif absf(float((hit["position"] as Vector3).y) - origin.y) > 0.08:
			fail("%s floats or sinks: floor y %.2f, prop y %.2f" % [prop.name, (hit["position"] as Vector3).y, origin.y])
		# Not intersecting the level: each mesh's box, lifted 5 cm, touches nothing but the prop.
		for mi: Node in prop.find_children("*", "MeshInstance3D", true, false):
			var mesh_node: MeshInstance3D = mi as MeshInstance3D
			var box := BoxShape3D.new()
			box.size = mesh_node.get_aabb().size - Vector3.ONE * 0.04
			var shape_query := PhysicsShapeQueryParameters3D.new()
			shape_query.shape = box
			var t: Transform3D = mesh_node.global_transform
			t.origin = t * mesh_node.get_aabb().get_center() + Vector3.UP * 0.05
			shape_query.transform = t
			shape_query.exclude = exclude
			var overlaps: Array[Dictionary] = space.intersect_shape(shape_query, 4)
			if not overlaps.is_empty():
				fail("%s intersects %s" % [prop.name, (overlaps[0]["collider"] as Node).get_path()])
		# Outside the fight lanes and clear of the grapple points.
		for lane: Rect2 in FIGHT_LANES:
			if lane.has_point(Vector2(origin.x, origin.z)):
				fail("%s stands in a fight lane" % prop.name)
		for hook: Node in hooks:
			var hp: Vector3 = (hook as Node3D).global_position
			if Vector2(hp.x, hp.z).distance_to(Vector2(origin.x, origin.z)) < MIN_GRAPPLE_GAP_M:
				fail("%s is within %.1f m of grapple point %s" % [prop.name, MIN_GRAPPLE_GAP_M, hook.name])
	for kind: String in PROP_NAMES:
		if not kinds.has(kind):
			fail("no %s placed" % kind)
	scene.free()


func test_draw_items_within_budget() -> void:
	var packed: PackedScene = load("res://levels/level4/l4_dressing.tscn") as PackedScene
	if packed == null:
		fail("failed to load l4_dressing.tscn")
		return
	var dressing: Node3D = packed.instantiate() as Node3D
	var items: int = 0
	for mi: Node in dressing.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = mi as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		for s: int in mesh_node.mesh.get_surface_count():
			var mat: Material = mesh_node.get_surface_override_material(s)
			if mat == null:
				mat = mesh_node.mesh.surface_get_material(s)
			items += 1
			while mat != null and mat.next_pass != null:
				items += 1
				mat = mat.next_pass
	dressing.free()
	if items > DRAW_ITEM_BUDGET:
		fail("dressing costs %d draw items, budget %d" % [items, DRAW_ITEM_BUDGET])
	if items == 0:
		fail("no draw items counted")
