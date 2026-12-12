extends RefCounted
## #930: Level 5's machine-floor dressing (`levels/level5/l5_{intake,foundry,catwalk}_dressing.tscn`, SAM 3D props
## from #900/#927). Same checks as test_l2_dressing.gd: every placed prop stands on solid floor (raycast), does not
## intersect the level, stays out of the arena fight lanes, the walking line, grapple lines, the lights/pickups/
## doors/chutes and the Ledger's marked props, Remnants and secrets, comes in clusters of 2-5, and the draw items
## it adds keep each piece inside its budget entry (#777: arena 1500, corridor 800).

const SCENE_PATH := "res://levels/level5/level_5.tscn"
## Footprint x, y, z (m) from art/props/sam3d/README.md.
const SIZES := {
	"generator": Vector3(0.73, 0.94, 1.00),
	"cable_spool": Vector3(0.80, 1.10, 0.98),
	"car_battery": Vector3(0.35, 0.25, 0.29),
	"searchlight": Vector3(0.73, 0.57, 1.10),
	"fuel_pump": Vector3(1.18, 0.77, 1.50),
	"gas_cylinders": Vector3(1.19, 1.40, 0.60),
	"barrel": Vector3(0.77, 0.77, 0.90),
}
## Draw item budget per piece kind (#777 text): arena 1500, corridor 800.
const BUDGET := {"IntakeDressing": 800, "CatwalkDressing": 800, "FoundryDressing": 1500}
const PIECE_NODE := {
	"IntakeDressing": "C5AIntake", "CatwalkDressing": "C5BCatwalk", "FoundryDressing": "A1Foundry",
}
const DRESSING_SCENES := [
	"res://levels/level5/l5_intake_dressing.tscn", "res://levels/level5/l5_foundry_dressing.tscn",
	"res://levels/level5/l5_catwalk_dressing.tscn",
]
const ARENA_GROUPS := ["FoundryDressing"]
## Triangles one dressing scene may add (#777 corridor budget is 120000).
const TRI_BUDGET := 120000
const LEDGER_CLEAR_M := 2.0
const MIN_PLACEMENTS := 12
const LANE_CLEAR_M := 2.5
const POINT_CLEAR_M := 3.0
const WALK_LANE_M := 5.5
const ARENA_CORE_M := 9.0
const GRAPPLE_CLEAR_M := 1.2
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
	var props: Array[Node3D] = []
	var dressings: Array[Node3D] = []
	for group_name: String in PIECE_NODE:
		var d: Node3D = scene.get_node_or_null(group_name) as Node3D
		if d == null:
			fail("level_5 has no %s node" % group_name)
			continue
		dressings.append(d)
		props.append_array(_props(d))
	if dressings.size() != PIECE_NODE.size():
		_cleanup(tree, scene)
		return
	if props.size() < MIN_PLACEMENTS:
		fail("only %d placements, need %d" % [props.size(), MIN_PLACEMENTS])
	var kinds := {}
	for p: Node3D in props:
		kinds[_kind(p)] = true
	for k: String in SIZES:
		if not kinds.has(k):
			fail("prop %s is never placed" % k)

	var exclude: Array[RID] = []
	for d: Node3D in dressings:
		for body: Node in d.find_children("*", "CollisionObject3D", true, false):
			exclude.append((body as CollisionObject3D).get_rid())
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state

	var chutes: Array[Node3D] = []
	for n: Node in scene.find_children("*", "Node3D", true, false):
		if n.get_script() != null and n.get_script().get_global_name() == &"SpawnChute":
			chutes.append(n as Node3D)
	var doors: Array[Node3D] = []
	for n: Node in scene.find_children("*", "Node3D", true, false):
		if n.get_script() != null and n.get_script().get_global_name() in [&"ArenaDoor", &"BlastShutter"]:
			doors.append(n as Node3D)
	var pickups: Array[Node3D] = []
	for n: Node in scene.find_children("*", "Node3D", true, false):
		if n.get_parent() != null and n.get_parent().name == &"PickupSpots":
			pickups.append(n as Node3D)
	var lights: Array[Node] = scene.find_children("*", "Light3D", true, false)
	var ledger: Array[Node3D] = []
	var ledger_root: Node = scene.get_node_or_null("L5Ledger")
	if ledger_root == null:
		fail("level_5 has no L5Ledger node to keep clear of")
	else:
		for grp: String in ["Breakables", "Remnants", "Secrets", "Signs"]:
			var gn: Node = ledger_root.get_node_or_null(grp)
			if gn != null:
				for c: Node in gn.get_children():
					if c is Node3D:
						ledger.append(c as Node3D)
		if ledger.size() < 10:
			fail("found only %d ledger nodes to keep clear of" % ledger.size())
	var hooks_by_piece := {}
	for group_name: String in PIECE_NODE:
		var hooks: Array[Node3D] = []
		var piece: Node = scene.get_node(PIECE_NODE[group_name])
		for n: Node in piece.find_children("*", "Node3D", true, false):
			if n.get_script() != null and n.get_script().get_global_name() == &"GrapplePoint":
				hooks.append(n as Node3D)
		hooks_by_piece[group_name] = hooks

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
			var other: Object = overlaps[0].get("collider")
			fail("%s: intersects the level (%s)" % [label, str(other)])

		# The Ledger's marked props, Remnants, secrets and signs keep their own space.
		for n: Node3D in ledger:
			if _flat(n.global_position).distance_to(_flat(pos)) < LEDGER_CLEAR_M and absf(n.global_position.y - pos.y) < 3.0:
				fail("%s: within %.0f m of the Ledger node %s" % [label, LEDGER_CLEAR_M, n.name])

		# Walking line and arena core stay clear.
		if group_name in ARENA_GROUPS:
			var centre: Vector3 = (scene.get_node(PIECE_NODE[group_name]) as Node3D).global_position
			if _flat(pos).distance_to(_flat(centre)) < ARENA_CORE_M:
				fail("%s: inside the arena core (< %.0f m from the centre)" % [label, ARENA_CORE_M])
		else:
			var line_x: float = (scene.get_node(PIECE_NODE[group_name]) as Node3D).global_position.x
			if absf(pos.x - line_x) < WALK_LANE_M:
				fail("%s: on the walking line (|dx| %.1f < %.1f)" % [label, absf(pos.x - line_x), WALK_LANE_M])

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
		for l: Node in lights:
			var lp: Vector3 = (l as Node3D).global_position
			if l is DirectionalLight3D:
				continue
			if _flat(lp).distance_to(_flat(pos)) < 2.0 and absf(lp.y - pos.y) < 8.0:
				fail("%s: under the light %s" % [label, l.name])

		# Grapple lines: no hook-to-hook line (< 25 m) passes within reach of the prop's body.
		var hooks: Array = hooks_by_piece[group_name]
		var top: Vector3 = pos + Vector3(0, size.y, 0)
		for hook: Node3D in hooks:
			if _flat(hook.global_position).distance_to(_flat(pos)) < 2.0:
				fail("%s: under the grapple point %s" % [label, hook.name])
		for i: int in hooks.size():
			for j: int in range(i + 1, hooks.size()):
				var a: Vector3 = (hooks[i] as Node3D).global_position
				var b: Vector3 = (hooks[j] as Node3D).global_position
				if a.distance_to(b) > 25.0:
					continue
				var dd: float = _segment_segment_dist(a, b, pos, top)
				if dd < GRAPPLE_CLEAR_M:
					fail("%s: %.2f m from the grapple line %s - %s" % [label, dd, hooks[i].name, hooks[j].name])
	_cleanup(tree, scene)


func test_clusters_are_two_to_five() -> void:
	var seen := {}
	var roots: Array[Node3D] = []
	for path: String in DRESSING_SCENES:
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			fail("failed to load %s" % path)
			continue
		var root: Node3D = packed.instantiate() as Node3D
		roots.append(root)
		_check_clusters(root, seen)
	for r: Node3D in roots:
		r.free()


func _check_clusters(root: Node3D, seen: Dictionary) -> void:
	var props: Array[Node3D] = _props(root)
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
				if seen.has(q):
					continue
				if cur.position.distance_to(q.position) <= 3.0:
					seen[q] = true
					queue.append(q)
		if cluster.size() < 2 or cluster.size() > 5:
			fail("cluster at %s has %d props (want 2-5)" % [str(p.position), cluster.size()])


func test_draw_items_stay_in_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	for group_name: String in BUDGET:
		var group: Node = scene.get_node(group_name)
		var added: int = _draw_items(group)
		var tris: int = _tris(group)
		if tris > TRI_BUDGET:
			fail("%s adds %d triangles, over the %d corridor budget" % [group_name, tris, TRI_BUDGET])
		var piece_items: int = _draw_items(scene.get_node(PIECE_NODE[group_name])) + added
		var budget: int = BUDGET[group_name]
		if added > int(budget * DRESSING_SHARE):
			fail("%s dressing adds %d draw items, more than %d%% of the %d budget" % [group_name, added, int(DRESSING_SHARE * 100), budget])
		if piece_items > budget and added > 0:
			# The piece was over before (the #777 ratchet allowlists it); the dressing must not be what tips it.
			var before: int = piece_items - added
			if before <= budget:
				fail("%s: dressing pushes the piece from %d to %d draw items (budget %d)" % [group_name, before, piece_items, budget])
		print("l5 dressing: %s adds %d draw items, piece total %d (budget %d)" % [group_name, added, piece_items, budget])
	_cleanup(tree, scene)


func _tris(node: Node) -> int:
	var n: int = 0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var idx: Variant = arrays[Mesh.ARRAY_INDEX]
			n += (idx as PackedInt32Array).size() / 3 if idx != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	for c: Node in node.get_children():
		n += _tris(c)
	return n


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
	for p: Node in root.get_children():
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


func _segment_segment_dist(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	# Closest distance between two 3D segments (Ericson, Real-Time Collision Detection).
	var d1: Vector3 = q1 - p1
	var d2: Vector3 = q2 - p2
	var r: Vector3 = p1 - p2
	var a: float = d1.dot(d1)
	var e: float = d2.dot(d2)
	var f: float = d2.dot(r)
	var s: float = 0.0
	var t: float = 0.0
	var c: float = d1.dot(r)
	var b: float = d1.dot(d2)
	var denom: float = a * e - b * b
	if denom > 0.0001:
		s = clampf((b * f - c * e) / denom, 0.0, 1.0)
	t = (b * s + f) / maxf(e, 0.0001)
	if t < 0.0:
		t = 0.0
		s = clampf(-c / maxf(a, 0.0001), 0.0, 1.0)
	elif t > 1.0:
		t = 1.0
		s = clampf((b - c) / maxf(a, 0.0001), 0.0, 1.0)
	return (p1 + d1 * s).distance_to(p2 + d2 * t)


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
