extends RefCounted
## #902: Level 3's street dressing. Every SAM 3D prop stands on solid floor, outside the arena fight lanes and
## away from the reserved-colour lights, there are enough of them, and the extra draw items stay inside the budget.

## #1511: the Bazaar / Plaza street left Level 3; this is its old assembly until #1510 puts it in Level 2.
const SCENE_PATH := "res://tests/fixtures/l3_street_assembly.tscn"
const MIN_PROPS := 12
## Draw items the dressing may add: one per surface plus one for its ink pass, per prop (#777 gives no per-level entry).
const DRAW_ITEM_BUDGET := 90
const FLOOR_TOLERANCE := 0.06
## Metres a prop's centre must keep from a fight lane (spawn chute -> arena centre, entry -> arena centre).
const LANE_CLEARANCE := 2.0
const LIGHT_CLEARANCE := 1.5
const ARENAS: Array[String] = ["A2OverpassPlaza", "A1SlantedBazaar"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_props_on_floor_off_lanes_and_inside_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var level: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(level)
	for i: int in range(6):
		await tree.physics_frame
	var dressing: Node3D = level.get_node_or_null("StreetDressing") as Node3D
	if dressing == null:
		fail("Level 3 has no StreetDressing node")
		level.get_parent().remove_child(level)
		level.free()
		return
	var props: Array[Node3D] = []
	for c: Node in dressing.get_children():
		if c is Node3D:
			props.append(c as Node3D)
	if props.size() < MIN_PROPS:
		fail("only %d props placed, need %d" % [props.size(), MIN_PROPS])
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var lanes: Array = _fight_lanes(level)
	var lights: Array[Vector3] = _reserved_lights(level)
	var kinds: Dictionary = {}
	var draw_items := 0
	for p: Node3D in props:
		kinds[p.name.get_slice("_", 1)] = true
		var pos: Vector3 = p.global_position
		var skip: Array[RID] = []
		if p is CollisionObject3D:
			skip.append((p as CollisionObject3D).get_rid())
		var ray := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 4.0, 0), pos + Vector3(0, -4.0, 0))
		ray.exclude = skip
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			fail("%s has no floor under it at %s" % [p.name, str(pos)])
		elif absf((hit.position as Vector3).y - pos.y) > FLOOR_TOLERANCE:
			fail("%s floats or sinks: floor y %.2f, prop y %.2f" % [p.name, (hit.position as Vector3).y, pos.y])
		var flat := Vector2(pos.x, pos.z)
		for lane: Array in lanes:
			var d: float = _dist_to_segment(flat, lane[0] as Vector2, lane[1] as Vector2)
			if d < LANE_CLEARANCE:
				fail("%s is %.2f m from a fight lane (needs %.1f)" % [p.name, d, LANE_CLEARANCE])
		for l: Vector3 in lights:
			if pos.distance_to(l) < LIGHT_CLEARANCE:
				fail("%s sits on a reserved-colour light at %s" % [p.name, str(l)])
		for mi: Node in p.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi as MeshInstance3D
			if m.mesh == null:
				continue
			for s: int in m.mesh.get_surface_count():
				draw_items += 1
				var mat: Material = m.get_surface_override_material(s)
				if mat == null:
					mat = m.mesh.surface_get_material(s)
				if mat != null and mat.next_pass != null:
					draw_items += 1
		# Not intersecting the level: a small sphere just above the base finds nothing but the prop itself.
		var shape := SphereShape3D.new()
		shape.radius = 0.12
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.3, 0))
		q.exclude = skip
		var hits: Array[Dictionary] = space.intersect_shape(q, 4)
		for h: Dictionary in hits:
			var col: Node = h.collider as Node
			if col != null and not dressing.is_ancestor_of(col):
				fail("%s intersects %s" % [p.name, str(col.get_path())])
	for need: String in ["Gas", "Toolbox", "Lantern", "Barrow", "Pallet", "Jerry"]:
		var found := false
		for k: String in kinds:
			if k.begins_with(need):
				found = true
		if not found:
			fail("no %s placed anywhere" % need)
	if draw_items > DRAW_ITEM_BUDGET:
		fail("dressing adds %d draw items, budget %d" % [draw_items, DRAW_ITEM_BUDGET])
	level.get_parent().remove_child(level)
	level.free()


## Segments (Vector2 pairs, x/z) from every spawn marker of each arena to the arena's centre, and from its
## checkpoint spawn to the centre.
func _fight_lanes(level: Node3D) -> Array:
	var lanes: Array = []
	for nm: String in ARENAS:
		var piece: Node3D = level.get_node_or_null(nm) as Node3D
		if piece == null:
			continue
		var centre := Vector2(piece.global_position.x, piece.global_position.z)
		var spawns: Node = piece.get_node_or_null("Arena/SpawnPoints")
		if spawns != null:
			for s: Node in spawns.get_children():
				if s is Node3D:
					var sp: Vector3 = (s as Node3D).global_position
					lanes.append([Vector2(sp.x, sp.z), centre])
		var cp: Node3D = piece.get_node_or_null("Arena/CheckpointSpawn") as Node3D
		if cp != null:
			lanes.append([Vector2(cp.global_position.x, cp.global_position.z), centre])
	return lanes


func _reserved_lights(level: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n: Node in level.find_children("*", "Light3D", true, false):
		var l: Light3D = n as Light3D
		if l is DirectionalLight3D:
			continue
		var c: Color = l.light_color
		var red: bool = c.r > 0.7 and c.g < 0.35 and c.b < 0.35
		var green: bool = c.g > 0.7 and c.r < 0.75 and c.b < 0.45
		if red or green:
			out.append(l.global_position)
	return out


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len2: float = ab.length_squared()
	if len2 < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
