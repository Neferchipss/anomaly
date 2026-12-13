extends RefCounted
## No-stranding check (#701), Levels 1-5 plus the boss stage. Players can grapple or blast to spots with no way
## back, forcing a restart. For every piece of every level this collects each enabled `GrapplePoint` and each
## satchel `Ledge_*` slab (a `CSGBox3D`, or a baked `BoxShape3D` collider), finds where the player ends up (a raycast down from the point / the ledge top) and
## checks that from there there is a way back to the main route:
##   1. GROUND: the landing floor is at route height (within ROUTE_DY of a route node, within ROUTE_DIST of it); or
##   2. DROP:   from the landing spot, open air with clear line leads to a floor at route height within MAX_DROP; or
##   3. HOOK:   another enabled grapple point is within `grapple_range_m`, in line of sight, and (recursively) its
##              own landing has a way back.
## Simple geometry only (rays + distances), no navmesh. Failures name the node path. Prints spots checked per level.

## A spot may opt out here with a reason: "<piece file name>:<node path from the piece root>" -> why it is fine.
const KNOWN_OK: Dictionary = {}

const PIECES: Dictionary = {
	"Level 1": [
		"res://levels/level1/l1_c1a_sunlit_ridge.tscn", "res://levels/level1/l1_a1_dry_cistern.tscn",
		"res://levels/level1/l1_c1b_siphon_culvert.tscn", "res://levels/level1/l1_a2_windmill_basin.tscn",
	],
	"Level 2": [
		"res://levels/level2/l2_c2a_riggers_gap.tscn", "res://levels/level2/l2_a1_crusher_pit.tscn",
		"res://levels/level2/l2_c2b_cable_catwalk.tscn", "res://levels/level2/l2_a2_hanging_derrick.tscn",
	],
	"Level 3": [
		"res://levels/level3/l3_c3a_shanty_overpass.tscn", "res://levels/level3/l3_a1_slanted_bazaar.tscn",
		"res://levels/level3/l3_c3b_blast_breach.tscn", "res://levels/level3/l3_a2_overpass_plaza.tscn",
	],
	"Level 4": [
		"res://levels/level4/l4_c4a_perimeter_trench.tscn", "res://levels/level4/l4_c4b_armory_gallery.tscn",
		"res://levels/level4/l4_a1_checkpoint_rampart.tscn", "res://levels/level4/l4_a2_killing_yard.tscn",
	],
	"Level 5": [
		"res://levels/level5/l5_c5a_breach_intake.tscn", "res://levels/level5/l5_a1_furnace_foundry.tscn",
		"res://levels/level5/l5_c5b_spine_catwalk.tscn",
	],
	"Boss stage": ["res://levels/level5/l5_boss_heart.tscn"],
}

const ROUTE_DY := 1.0 ## a floor this close in height to a route node counts as the main route's level
const ROUTE_DIST := 60.0 ## ... and this close horizontally
const MAX_DROP := 12.0 ## a drop the player can take back to the route level (fall damage is not stranding)
const CELL := 1.5 ## flood-fill cell size in metres
const STEP_UP := 0.9 ## climb per cell: a ramp or kerb the player can walk, not a wall
const MAX_CELLS := 2500
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]
const MAX_HOPS := 6

var _failed: Array[String] = []
var _counts: Dictionary = {}


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_stranding_levels_1_to_5_and_boss() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for level: String in PIECES:
		var checked: int = 0
		for path: String in PIECES[level]:
			var scene: Node3D = await _load(tree, path)
			if scene == null:
				fail("%s: failed to load %s" % [level, path])
				continue
			checked += _check_piece(scene, path.get_file())
			tree.root.remove_child(scene)
			scene.free()
		_counts[level] = checked
		print("no-strand: %s: %d spots checked" % [level, checked])


## A baked ledge 6.5 m up over a walled pit 4 m below the route has no way back and must be reported; the same
## ledge over route-level floor must not be.
func test_baked_ledge_without_way_back_is_reported() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for trapped: bool in [true, false]:
		var scene: Node3D = _baked_ledge_scene(-4.0 if trapped else 0.0, trapped)
		tree.root.add_child(scene)
		for i: int in range(4):
			await tree.physics_frame
		var before: int = _failed.size()
		var checked: int = _check_piece(scene, "synthetic.tscn")
		var reports: Array[String] = _failed.slice(before)
		_failed.resize(before)
		tree.root.remove_child(scene)
		scene.free()
		if checked != 1:
			fail("synthetic: expected 1 baked ledge checked, got %d" % checked)
		var reported: bool = reports.size() == 1 and reports[0].contains("Ledge_WestBunker") and reports[0].contains("no way back")
		if trapped and not reported:
			fail("synthetic: a baked ledge with no way back was not reported: %s" % str(reports))
		if not trapped and not reports.is_empty():
			fail("synthetic: a baked ledge over route floor was reported: %s" % str(reports))
		if trapped and reported:
			print("no-strand: synthetic trap reported: %s" % reports[0])


## Spawn on its own floor, and 30 m away a baked ledge (top at 6.5 m) over a floor at `floor_y`, optionally walled in.
func _baked_ledge_scene(floor_y: float, walled: bool) -> Node3D:
	var scene := Node3D.new()
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	scene.add_child(spawn)
	var body := StaticBody3D.new()
	body.name = "BakedCollision"
	scene.add_child(body)
	_add_box(body, "SpawnFloor", Vector3(0, -0.5, 0), Vector3(4, 1, 4))
	_add_box(body, "Floor", Vector3(30, floor_y - 0.5, 0), Vector3(12, 1, 12))
	_add_box(body, "Ledge_WestBunker", Vector3(30, 6.1, 0), Vector3(3, 0.8, 3))
	if walled:
		for side: float in [-6.0, 6.0]:
			_add_box(body, "WallX%d" % int(side), Vector3(30 + side, 0, 0), Vector3(0.5, 8, 12.5))
			_add_box(body, "WallZ%d" % int(side), Vector3(30, 0, side), Vector3(12.5, 8, 0.5))
	return scene


func _add_box(body: StaticBody3D, node_name: String, pos: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = node_name
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	body.add_child(col)


## Returns the number of spots checked in this piece; failures are recorded by node path.
func _check_piece(scene: Node3D, file: String) -> int:
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var excluded: Array[RID] = _bodies_to_ignore(scene)
	var route: Array[Vector3] = _route_nodes(scene)
	if route.is_empty():
		fail("%s: no route nodes (PlayerSpawn / Start / End / PathWaypoints) to measure against" % file)
		return 0
	var points: Array[Node3D] = []
	for n: Node in scene.get_tree().get_nodes_in_group(&"grapple_point"):
		if scene.is_ancestor_of(n) and n is Node3D and bool(n.get(&"enabled")):
			points.append(n as Node3D)
	var checked: int = 0
	var ledges: Array[Node] = _ledges(scene)
	print("no-strand:   %s: %d ledges, %d grapple points" % [file, ledges.size(), points.size()])
	if ledges.is_empty() and _expects_ledges(scene):
		fail("%s: has satchel ledges but 0 were checked" % file)
	for gp: Node3D in points:
		checked += 1
		var key: String = "%s:%s" % [file, scene.get_path_to(gp)]
		if KNOWN_OK.has(key):
			continue
		var visited: Dictionary = {}
		if not _point_has_way_back(space, excluded, route, points, gp, visited, 0):
			fail("%s: grapple point %s lands somewhere with no way back (%s)" % [file, scene.get_path_to(gp), _landing_text(space, excluded, gp)])
	for ledge: Node in ledges:
		checked += 1
		var key: String = "%s:%s" % [file, scene.get_path_to(ledge)]
		if KNOWN_OK.has(key):
			continue
		if not _ledge_has_way_back(space, excluded, route, points, ledge as Node3D):
			fail("%s: ledge %s has no way back down or out" % [file, scene.get_path_to(ledge)])
	return checked


func _landing_text(space: PhysicsDirectSpaceState3D, excluded: Array[RID], gp: Node3D) -> String:
	var land: Dictionary = _floor_below(space, excluded, gp.global_position + Vector3(0, 0.1, 0))
	if land.is_empty():
		return "no floor under it"
	return "lands at %s" % str(land.position)


# ---------- the three ways back ----------

func _point_has_way_back(space: PhysicsDirectSpaceState3D, excluded: Array[RID], route: Array[Vector3], points: Array[Node3D], gp: Node3D, visited: Dictionary, depth: int) -> bool:
	visited[gp] = true
	var land: Dictionary = _floor_below(space, excluded, gp.global_position + Vector3(0, 0.1, 0))
	if land.is_empty():
		return false
	var spot: Vector3 = land.position
	if _on_route_level(route, spot):
		return true
	if _drop_to_route(space, excluded, route, spot):
		return true
	if depth >= MAX_HOPS:
		return false
	# Hook: from the landing spot the player can aim at another point in range, with a clear line.
	var eye: Vector3 = spot + Vector3(0, 1.6, 0)
	var rng: float = _grapple_range()
	for other: Node3D in points:
		if visited.has(other):
			continue
		var d: float = eye.distance_to(other.global_position)
		if d > rng or d < 1.5:
			continue
		if _blocked(space, excluded, eye, other.global_position):
			continue
		if _point_has_way_back(space, excluded, route, points, other, visited, depth + 1):
			return true
	return false


func _ledge_has_way_back(space: PhysicsDirectSpaceState3D, excluded: Array[RID], route: Array[Vector3], points: Array[Node3D], ledge: Node3D) -> bool:
	var half: Vector3 = _box_size(ledge) * 0.5
	var top: Vector3 = ledge.global_position + Vector3(0, half.y, 0)
	if _on_route_level(route, top):
		return true
	# Walk off any side of the slab: step just past each edge and see whether a route-level floor is under it.
	for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var reach: float = (half.x if side.x != 0.0 else half.z) + 1.0
		var from: Vector3 = top + side * reach + Vector3(0, 0.5, 0)
		if _blocked(space, excluded, top + Vector3(0, 0.5, 0), from):
			continue
		var land: Dictionary = _floor_below(space, excluded, from)
		if not land.is_empty() and top.y - land.position.y <= MAX_DROP and _on_route_level(route, land.position):
			return true
		if not land.is_empty() and _drop_to_route(space, excluded, route, land.position):
			return true
	# Or hook off it.
	var eye: Vector3 = top + Vector3(0, 1.6, 0)
	for gp: Node3D in points:
		var d: float = eye.distance_to(gp.global_position)
		if d <= _grapple_range() and d >= 1.5 and not _blocked(space, excluded, eye, gp.global_position):
			return true
	return false


## Flood-fill over floor cells from `spot`: a neighbour cell is reachable when the line to it is clear and its floor
## is at most STEP_UP above (ramps, kerbs) or MAX_DROP below the cell we are on. True once a cell at route height
## is reached.
func _drop_to_route(space: PhysicsDirectSpaceState3D, excluded: Array[RID], route: Array[Vector3], spot: Vector3) -> bool:
	var seen: Dictionary = {Vector3i(0, 0, roundi(spot.y)): true}
	var queue: Array[Vector3] = [spot]
	var head: int = 0
	while head < queue.size() and seen.size() < MAX_CELLS:
		var cur: Vector3 = queue[head]
		head += 1
		var cx: int = roundi((cur.x - spot.x) / CELL)
		var cz: int = roundi((cur.z - spot.z) / CELL)
		var chest: Vector3 = cur + Vector3(0, 1.0, 0)
		for d: Vector2i in NEIGHBOURS:
			var ahead := Vector3(spot.x + (cx + d.x) * CELL, chest.y, spot.z + (cz + d.y) * CELL)
			if _blocked(space, excluded, chest, ahead):
				continue
			var land: Dictionary = _floor_below(space, excluded, ahead)
			if land.is_empty():
				continue
			var p: Vector3 = land.position
			if p.y - cur.y > STEP_UP or cur.y - p.y > MAX_DROP:
				continue
			# A cell can hold several floors (a trench floor and a ramp above it): key on height too.
			var key := Vector3i(cx + d.x, cz + d.y, roundi(p.y))
			if seen.has(key):
				continue
			seen[key] = true
			if _on_route_level(route, p):
				return true
			queue.append(p)
	return false


# ---------- geometry helpers ----------

func _on_route_level(route: Array[Vector3], p: Vector3) -> bool:
	for r: Vector3 in route:
		if absf(p.y - r.y) <= ROUTE_DY and Vector2(p.x - r.x, p.z - r.z).length() <= ROUTE_DIST:
			return true
	return false


func _floor_below(space: PhysicsDirectSpaceState3D, excluded: Array[RID], from: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -80, 0))
	q.exclude = excluded
	return space.intersect_ray(q)


func _blocked(space: PhysicsDirectSpaceState3D, excluded: Array[RID], a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = excluded
	return not space.intersect_ray(q).is_empty()


func _grapple_range() -> float:
	return float(Tune.data.grapple_range_m)


## The main route: spawn, checkpoints, Start/End and every PathWaypoints child, at floor height.
func _route_nodes(scene: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n: String in ["PlayerSpawn", "Start", "End", "Arena/CheckpointSpawn"]:
		var node: Node3D = scene.get_node_or_null(n) as Node3D
		if node != null:
			out.append(node.global_position)
	var wps: Node = scene.get_node_or_null("PathWaypoints")
	if wps != null:
		for c: Node in wps.get_children():
			if c is Node3D:
				out.append((c as Node3D).global_position)
	return out


func _ledges(scene: Node3D) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if _is_ledge_name(n) and _box_size(n) != Vector3.ZERO:
			out.append(n)
	return out


func _is_ledge_name(n: Node) -> bool:
	return String(n.name).begins_with("Ledge") and not String(n.name).ends_with("Post")


## A ledge is a CSGBox3D, or (baked pieces have no CSG) the BoxShape3D collider named after it.
func _box_size(n: Node) -> Vector3:
	if n is CSGBox3D:
		return (n as CSGBox3D).size
	if n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
		return ((n as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


## True for a piece that is meant to have ledges: the `Geometry/SatchelLedges` group, or a baked `Ledge_*` shape
## (of any shape type, so a bake that changes it is noticed rather than skipped).
func _expects_ledges(scene: Node3D) -> bool:
	if scene.get_node_or_null("Geometry/SatchelLedges") != null:
		return true
	for n: Node in scene.find_children("Ledge_*", "CollisionShape3D", true, false):
		if _is_ledge_name(n):
			return true
	return false


func _bodies_to_ignore(scene: Node3D) -> Array[RID]:
	var out: Array[RID] = []
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is CharacterBody3D or n.is_in_group(&"player") or n.is_in_group(&"enemy"):
			if n is CollisionObject3D:
				out.append((n as CollisionObject3D).get_rid())
	return out


func _load(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	for i: int in range(4):
		await tree.physics_frame
	return inst
