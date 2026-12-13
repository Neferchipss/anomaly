extends RefCounted
## #929: Level 1's scavenger camp dressing (`levels/level1/l1_camp_dressing.tscn`, SAM 3D props from #927).
## Every placed prop stands on solid floor (raycast), does not intersect the level, stays out of the walking
## line, the arena cores, the fight lanes and the lights/pickups/doors/chutes/Ledger props, comes in clusters
## of 2-5, and the draw items it adds stay a small share of each piece's budget (#777: arena 1500, corridor 800).

const SCENE_PATH := "res://levels/level1/level_1.tscn"
## Footprint x, y, z (m) from art/props/sam3d/README.md.
const SIZES := {
	"barrel": Vector3(0.77, 0.90, 0.77),
	"jerry_can": Vector3(0.24, 0.45, 0.36),
	"tarp_bundle": Vector3(1.00, 0.96, 0.81),
	"water_tank": Vector3(1.20, 1.80, 1.34),
	"crate_stack": Vector3(1.20, 0.77, 0.99),
	"oil_lantern": Vector3(0.23, 0.35, 0.17),
}
const BUDGET := {"Ridge": 800, "Culvert": 800, "A1": 1500, "A2": 1500}
## Piece scene node each dressing group belongs to (the budget is per piece). The old Ridge and Culvert props
## stand along the onboarding path since #1509.
const PIECE_NODE := {"Ridge": "Onboarding", "Culvert": "Onboarding", "A1": "A1DryCistern", "A2": "A2WindmillBasin"}
const ARENA_GROUPS := ["A1", "A2"]
const MIN_PLACEMENTS := 12
const LANE_CLEAR_M := 2.5
const POINT_CLEAR_M := 3.0
const LEDGER_CLEAR_M := 1.5
## Distance from a prop to the walked centreline (PathWaypoints polyline) in a connector.
const WALK_LANE_M := 2.0
## Distance from the arena centre; the figure-8 lanes and the central pylon live inside this.
const ARENA_CORE_M := 9.0
## Dressing may take at most this share of a piece's budget.
const DRESSING_SHARE := 0.1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_dressing_is_placed_clean() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var dressing: Node3D = scene.get_node_or_null("CampDressing") as Node3D
	if dressing == null:
		fail("level_1 has no CampDressing node")
		_cleanup(tree, scene)
		return
	var props: Array[Node3D] = _props(dressing)
	if props.size() < MIN_PLACEMENTS:
		fail("only %d placements, need %d" % [props.size(), MIN_PLACEMENTS])
	var kinds := {}
	for p: Node3D in props:
		kinds[_kind(p)] = true
	for k: String in SIZES:
		if not kinds.has(k):
			fail("prop %s is never placed" % k)
	var instances := {}
	for p: Node3D in props:
		instances[_kind(p)] = int(instances.get(_kind(p), 0)) + 1
	# The level is close to its tri budget, so only the light props are repeated; at least two kinds
	# must be placed in several clusters (instance reuse).
	var reused := 0
	for k: String in instances:
		if int(instances[k]) >= 2:
			reused += 1
	if reused < 2:
		fail("only %d prop kinds are placed in several clusters; want at least 2 (instance reuse)" % reused)

	var exclude: Array[RID] = []
	for body: Node in dressing.find_children("*", "CollisionObject3D", true, false):
		exclude.append((body as CollisionObject3D).get_rid())
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state

	var chutes: Array[Node3D] = []
	var doors: Array[Node3D] = []
	for n: Node in scene.find_children("*", "Node3D", true, false):
		if n.get_script() == null:
			continue
		var gname: StringName = n.get_script().get_global_name()
		if gname == &"SpawnChute":
			chutes.append(n as Node3D)
		elif gname in [&"ArenaDoor", &"BlastShutter"]:
			doors.append(n as Node3D)
	var pickups: Array[Node3D] = []
	for n: Node in scene.find_children("PickupSpots", "Node3D", true, false):
		for c: Node in n.get_children():
			if c is Node3D:
				pickups.append(c as Node3D)
	var ledger: Array[Node3D] = []
	var ledger_root: Node = scene.get_node_or_null("Ledger")
	if ledger_root != null:
		for n: Node in ledger_root.find_children("*", "Node3D", true, false):
			if n.scene_file_path != "":
				ledger.append(n as Node3D)
	var lights: Array[Node] = scene.find_children("*", "Light3D", true, false)
	var walk_lines := {}
	for group_name: String in PIECE_NODE:
		if group_name in ARENA_GROUPS:
			continue
		var piece: Node3D = scene.get_node(PIECE_NODE[group_name]) as Node3D
		var pts: Array[Vector3] = [(piece.get_node("Start") as Node3D).global_position]
		var waypoints: Node = piece.get_node_or_null("PathWaypoints")
		if waypoints != null: # the onboarding path is straight and has none
			for w: Node in waypoints.get_children():
				pts.append((w as Node3D).global_position)
		pts.append((piece.get_node("End") as Node3D).global_position)
		walk_lines[group_name] = pts

	for p: Node3D in props:
		var label: String = "%s/%s" % [p.get_parent().name, p.name]
		var pos: Vector3 = p.global_position
		var group_name: String = String(p.get_parent().name)
		var size: Vector3 = SIZES.get(_kind(p), Vector3(1, 1, 1))

		# On solid floor: the ray from just above the base hits level geometry at the base height.
		var ray := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos + Vector3(0, -0.8, 0))
		ray.exclude = exclude
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			fail("%s: no floor under the prop at %s" % [label, str(pos)])
		else:
			if absf((hit.position as Vector3).y - pos.y) > 0.08:
				fail("%s: floats or sinks, floor at y %.2f, base y %.2f" % [label, (hit.position as Vector3).y, pos.y])
			if (hit.normal as Vector3).y < 0.9:
				fail("%s: floor under the prop is not flat" % label)
		# The four footprint corners have floor too (no prop hanging over an edge).
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.5, 0.5]:
				var corner: Vector3 = p.global_transform * Vector3(size.x * sx, 0.0, size.z * sz)
				var cray := PhysicsRayQueryParameters3D.create(corner + Vector3(0, 0.6, 0), corner + Vector3(0, -0.8, 0))
				cray.exclude = exclude
				var chit: Dictionary = space.intersect_ray(cray)
				if chit.is_empty() or absf((chit.position as Vector3).y - pos.y) > 0.12:
					fail("%s: footprint corner %s has no floor at the base height" % [label, str(corner)])

		# Not intersecting the level: a box of the footprint, lifted a hair off the floor, touches nothing.
		var box := BoxShape3D.new()
		box.size = Vector3(size.x * 0.9, maxf(size.y - 0.3, 0.1), size.z * 0.9)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(p.global_transform.basis, pos + Vector3(0, 0.15 + box.size.y * 0.5, 0))
		q.exclude = exclude
		var overlaps: Array[Dictionary] = space.intersect_shape(q, 4)
		if not overlaps.is_empty():
			fail("%s: intersects the level (%s)" % [label, str(overlaps[0].get("collider"))])

		# Walking line (connectors) and arena core (arenas) stay clear.
		if group_name in ARENA_GROUPS:
			var centre: Vector3 = (scene.get_node(PIECE_NODE[group_name]) as Node3D).global_position
			if _flat(pos).distance_to(_flat(centre)) < ARENA_CORE_M:
				fail("%s: inside the arena core (< %.0f m from the centre)" % [label, ARENA_CORE_M])
		else:
			var pts: Array[Vector3] = walk_lines[group_name]
			var best: float = INF
			for i: int in range(pts.size() - 1):
				best = minf(best, _dist_to_segment_flat(pos, pts[i], pts[i + 1]))
			if best < WALK_LANE_M:
				fail("%s: %.1f m from the walking line (< %.1f)" % [label, best, WALK_LANE_M])

		# Fight lanes: the straight line between two chutes of one arena at the same height.
		for i: int in chutes.size():
			for j: int in range(i + 1, chutes.size()):
				if absf(chutes[i].global_position.y - chutes[j].global_position.y) > 0.5:
					continue
				if absf(chutes[i].global_position.y - pos.y) > 6.0:
					continue
				if _flat(chutes[i].global_position).distance_to(_flat(chutes[j].global_position)) > 45.0:
					continue
				var d: float = _dist_to_segment_flat(pos, chutes[i].global_position, chutes[j].global_position)
				if d < LANE_CLEAR_M:
					fail("%s: %.1f m from a chute-to-chute fight lane (%s - %s)" % [label, d, chutes[i].name, chutes[j].name])
		for list: Array[Node3D] in [chutes, doors, pickups]:
			for n: Node3D in list:
				if _flat(n.global_position).distance_to(_flat(pos)) < POINT_CLEAR_M and absf(n.global_position.y - pos.y) < 8.0:
					fail("%s: within %.0f m of %s" % [label, POINT_CLEAR_M, n.name])
		for n: Node3D in ledger:
			if n.global_position.distance_to(pos) < LEDGER_CLEAR_M:
				fail("%s: within %.1f m of the Ledger prop %s" % [label, LEDGER_CLEAR_M, n.name])
		for l: Node in lights:
			if l is DirectionalLight3D:
				continue
			var lp: Vector3 = (l as Node3D).global_position
			if _flat(lp).distance_to(_flat(pos)) < 2.0 and absf(lp.y - pos.y) < 8.0:
				fail("%s: under the light %s" % [label, l.name])
	_cleanup(tree, scene)


func test_clusters_are_two_to_five() -> void:
	var packed: PackedScene = load("res://levels/level1/l1_camp_dressing.tscn") as PackedScene
	var root: Node3D = packed.instantiate() as Node3D
	var props: Array[Node3D] = _props(root)
	var seen := {}
	for p: Node3D in props:
		if seen.has(p):
			continue
		var cluster: Array[Node3D] = []
		var queue: Array[Node3D] = [p]
		seen[p] = true
		while not queue.is_empty():
			var cur: Node3D = queue.pop_back()
			cluster.append(cur)
			for q: Node3D in props:
				if seen.has(q) or q.get_parent() != cur.get_parent():
					continue
				if cur.position.distance_to(q.position) <= 3.0:
					seen[q] = true
					queue.append(q)
		if cluster.size() < 2 or cluster.size() > 5:
			fail("cluster at %s has %d props (want 2-5)" % [str(p.position), cluster.size()])
	root.free()


func test_draw_items_stay_in_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var dressing: Node3D = scene.get_node("CampDressing") as Node3D
	for group_name: String in BUDGET:
		var group: Node = dressing.get_node(group_name)
		var added: int = _draw_items(group)
		var piece_items: int = _draw_items(scene.get_node(PIECE_NODE[group_name])) + added
		var budget: int = BUDGET[group_name]
		if added > int(budget * DRESSING_SHARE):
			fail("%s dressing adds %d draw items, more than %d%% of the %d budget" % [group_name, added, int(DRESSING_SHARE * 100), budget])
		if piece_items > budget and added > 0:
			# The piece was over before (the #777 ratchet allowlists it); the dressing must not be what tips it.
			var before: int = piece_items - added
			if before <= budget:
				fail("%s: dressing pushes the piece from %d to %d draw items (budget %d)" % [group_name, before, piece_items, budget])
		print("l1 dressing: %s adds %d draw items, piece total %d (budget %d)" % [group_name, added, piece_items, budget])
	_cleanup(tree, scene)


## Draw items: one per surface plus one per `next_pass` link, one per CSG root.
func _draw_items(node: Node) -> int:
	var n: int = 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(s)
				if m == null:
					m = mi.material_override
				if m == null:
					m = mi.mesh.surface_get_material(s)
				n += 1 + _pass_chain(m)
	elif node is CSGShape3D and not (node.get_parent() is CSGShape3D):
		n += 1
	for c: Node in node.get_children():
		n += _draw_items(c)
	return n


func _pass_chain(m: Material) -> int:
	var n: int = 0
	var cur: Material = m.next_pass if m != null else null
	while cur != null:
		n += 1
		cur = cur.next_pass
	return n


func _props(root: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for group: Node in root.get_children():
		for p: Node in group.get_children():
			if p is Node3D:
				out.append(p as Node3D)
	return out


func _kind(p: Node3D) -> String:
	if p.scene_file_path != "":
		return p.scene_file_path.get_file().get_basename()
	return ""


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _dist_to_segment_flat(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pp: Vector2 = _flat(p)
	var aa: Vector2 = _flat(a)
	var bb: Vector2 = _flat(b)
	var ab: Vector2 = bb - aa
	var t: float = clampf((pp - aa).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return pp.distance_to(aa + ab * t)


func _load_scene(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	for i: int in range(6):
		await tree.physics_frame
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
