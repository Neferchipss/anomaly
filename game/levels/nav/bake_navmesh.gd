extends SceneTree
## Bakes the navigation mesh of each combat arena (#800) from its static colliders into
## `<arena>_navmesh.res` next to the scene. The scene holds a `NavRegion` node that uses that file.
## Re-run after moving or adding cover, walls or ramps:
##   godot --headless --path game --script res://levels/nav/bake_navmesh.gd
## (add `-- <scene name>...` to re-bake only those).
##
## The moving part of doors and shutters is left out of the bake: spawn points can sit behind them. Their frames stay
## in, or enemies path through the pillars.
##
## It also writes `levels/nav/<arena>_navlinks.tscn` (the scene's `NavLinks` node), the ways the 0.5 m agent radius loses:
## two-way links through squeezes an enemy capsule still fits (ramp foot gaps, alleys beside cover), and one-way
## drop links off roofs and ledges.

const ARENAS: Array[String] = [
	"res://levels/level1/l1_onboarding.tscn",
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
	"res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"res://levels/level3/l3_a2_overpass_plaza.tscn",
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_a1_furnace_foundry.tscn",
	"res://levels/level5/l5_boss_heart.tscn",
]
## Where drop links lead (arena-local), for arenas whose `CheckpointSpawn` is not on the fighting floor: the
## Rampart's sits inside the alcove block, the Foundry's up on the 6 m entry ledge. The onboarding path has none, and
## its `PlayerSpawn` is behind the jump wall from the Claws: the goal is where the drums are shot from.
const FLOOR_GOALS: Dictionary = {
	"l1_onboarding": Vector3(0.0, 0.05, -84.0),
	"l4_a1_checkpoint_rampart": Vector3(0.0, 0.05, 10.8),
	"l5_a1_furnace_foundry": Vector3(0.0, 0.05, 10.0),
}
const AGENT_RADIUS_M := 0.5
const AGENT_HEIGHT_M := 1.8
const AGENT_MAX_CLIMB_M := 0.25
const AGENT_MAX_SLOPE_DEG := 46.0
const WORLD_LAYER := 1
const FLOOR_GAP_M := 0.05
## A squeeze link joins two pieces of navmesh no further apart than this, if a capsule of this size fits between.
const SQUEEZE_MAX_M := 4.5
const SQUEEZE_MAX_STEP_M := 0.6
const PROBE_RADIUS_M := 0.38
const PROBE_HEIGHT_M := 1.4
const PROBE_LIFT_M := 0.25
## Drop links: fall heights an enemy may take, and how far past the edge it lands.
const DROP_MIN_M := 1.0
const DROP_MAX_M := 8.0
const DROP_REACH_M: Array[float] = [1.25, 1.75, 2.25, 3.0]
const MIN_ISLAND_M2 := 0.5
## Corners closer than this become one: the engine joins edges on a 0.25 m grid and mixes up the two.
const WELD_M := 0.15


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await bake_all(self)
	quit()


static func bake_all(tree: SceneTree) -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for path: String in ARENAS:
		if not only.is_empty() and not only.has(path.get_file().get_basename()):
			continue
		var arena: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(arena)
		# A piece script (the onboarding's) must not keep watching the nodes stripped below.
		arena.set_physics_process(false)
		for i: int in 5:
			await tree.physics_frame
		for stale: String in ["NavRegion", "NavLinks"]:
			var old: Node = arena.get_node_or_null(NodePath(stale))
			if old != null:
				arena.remove_child(old)
				old.free()
		for node: Node in arena.find_children("*", "Node3D", true, false):
			if is_instance_valid(node) and node.has_node(^"Frame"):
				for part: Node in node.get_children():
					if part.name != &"Frame":
						node.remove_child(part)
						part.free()
			elif is_instance_valid(node) and (node is AnimatableBody3D or String(node.name).ends_with("Door") or String(node.name).ends_with("Shutter") or String(node.name) == "AnnexRoof" or String(node.name) == "Targets"):
				node.get_parent().remove_child(node)
				node.free()
		var mesh: NavigationMesh = NavigationMesh.new()
		mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		mesh.geometry_collision_mask = WORLD_LAYER
		mesh.cell_size = 0.25
		mesh.cell_height = 0.25
		mesh.agent_radius = AGENT_RADIUS_M
		mesh.agent_height = AGENT_HEIGHT_M
		mesh.agent_max_climb = AGENT_MAX_CLIMB_M
		mesh.agent_max_slope = AGENT_MAX_SLOPE_DEG
		mesh.region_min_size = 4.0
		var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(mesh, source, arena)
		NavigationServer3D.bake_from_source_geometry_data(mesh, source)
		_snap_to_floor(mesh, arena)
		_drop_buried(mesh, arena)
		weld_close_corners(mesh)
		var out: String = path.trim_suffix(".tscn") + "_navmesh.res"
		var err: Error = ResourceSaver.save(mesh, out)
		var low: float = INF
		for v: Vector3 in mesh.get_vertices():
			low = minf(low, v.y)
		print("%s: %d polygons, lowest y %.2f, save %d" % [out.get_file(), mesh.get_polygon_count(), low, err])
		var links: int = await _bake_links(tree, arena, mesh, "res://levels/nav/%s_navlinks.tscn" % path.get_file().get_basename())
		print("%s: %d links" % [path.get_file(), links])
		arena.queue_free()
		await tree.process_frame


## Recast leaves the mesh up to two voxels above the floor. The agents count a waypoint as reached by 3D distance
## (Claws 0.4 m), so a floating path is never walked: each vertex is put back on the floor under it.
static func _snap_to_floor(mesh: NavigationMesh, arena: Node3D) -> void:
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var vertices: PackedVector3Array = mesh.get_vertices()
	for i: int in vertices.size():
		var v: Vector3 = vertices[i]
		var query := PhysicsRayQueryParameters3D.create(v + Vector3.UP * 0.05, v + Vector3.DOWN * 1.0, WORLD_LAYER)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			vertices[i] = Vector3(v.x, (hit["position"] as Vector3).y + FLOOR_GAP_M, v.z)
	mesh.vertices = vertices


## Recast reads a box as six faces, so it also finds "floor" inside a solid terrace or block: drop those polygons.
static func _drop_buried(mesh: NavigationMesh, arena: Node3D) -> void:
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var vertices: PackedVector3Array = mesh.get_vertices()
	var keep: Array[PackedInt32Array] = []
	for i: int in mesh.get_polygon_count():
		var poly: PackedInt32Array = mesh.get_polygon(i)
		var centre := Vector3.ZERO
		for k: int in poly:
			centre += vertices[k] / poly.size()
		var query := PhysicsPointQueryParameters3D.new()
		query.position = centre + Vector3.UP * 0.6
		query.collision_mask = WORLD_LAYER
		if space.intersect_point(query, 1).is_empty():
			keep.append(poly)
	mesh.clear_polygons()
	for poly: PackedInt32Array in keep:
		mesh.add_polygon(poly)


## Recast can leave two corners a few centimetres apart. Seen on the 0.25 m grid both are one point, three edges share one
## place and the engine warns "Navigation region synchronization had N edge error(s)" (the Overpass Plaza, 2026-12-14).
static func weld_close_corners(mesh: NavigationMesh) -> int:
	var vertices: PackedVector3Array = mesh.get_vertices()
	var same: PackedInt32Array = []
	var welded: int = 0
	for i: int in vertices.size():
		same.append(i)
		for j: int in i:
			if same[j] == j and vertices[i].distance_to(vertices[j]) < WELD_M:
				same[i] = j
				welded += 1
				break
	if welded == 0:
		return 0
	var keep: Array[PackedInt32Array] = []
	for i: int in mesh.get_polygon_count():
		var poly: PackedInt32Array = []
		for k: int in mesh.get_polygon(i):
			if not poly.has(same[k]):
				poly.append(same[k])
		if poly.size() >= 3:
			keep.append(poly)
	mesh.clear_polygons()
	for poly: PackedInt32Array in keep:
		mesh.add_polygon(poly)
	return welded


## Builds the arena's links against its fresh navmesh and saves them as their own small scene.
static func _bake_links(tree: SceneTree, arena: Node3D, mesh: NavigationMesh, out: String) -> int:
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	arena.add_child(region)
	var holder := Node3D.new()
	holder.name = "NavLinks"
	arena.add_child(holder)
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var islands: Array[Dictionary] = _islands(mesh)
	_add_squeeze_links(space, islands, holder)
	for i: int in 6:
		await tree.physics_frame
	var goal: Node3D = arena.get_node_or_null(^"Arena/CheckpointSpawn") as Node3D
	if goal == null:
		goal = arena.get_node(^"PlayerSpawn") as Node3D
	var target: Vector3 = goal.global_position
	var label: String = out.get_file().trim_suffix("_navlinks.tscn")
	if FLOOR_GOALS.has(label):
		target = arena.to_global(FLOOR_GOALS[label])
	var map: RID = arena.get_world_3d().navigation_map
	# Twice: a roof may only drop onto another piece that got its own way down in the first round.
	var done: Dictionary = {}
	for pass_index: int in 2:
		for i: int in islands.size():
			if not done.has(i) and _add_drop_link(space, map, islands[i], target, holder):
				done[i] = true
		for f: int in 6:
			await tree.physics_frame
	var packed := PackedScene.new()
	var count: int = holder.get_child_count()
	for link: Node in holder.get_children():
		link.owner = holder
	packed.pack(holder)
	ResourceSaver.save(packed, out)
	return count


## Connected pieces of the navmesh, each with its border edges (`[a, b, point inside]`).
static func _islands(mesh: NavigationMesh) -> Array[Dictionary]:
	var v: PackedVector3Array = mesh.get_vertices()
	var parent: Array = range(v.size())
	var owners: Dictionary = {}
	for i: int in mesh.get_polygon_count():
		var poly: PackedInt32Array = mesh.get_polygon(i)
		for k: int in poly:
			parent[_find(parent, k)] = _find(parent, poly[0])
		for j: int in poly.size():
			var a: int = poly[j]
			var b: int = poly[(j + 1) % poly.size()]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if owners.has(key):
				(owners[key] as Array).append(i)
			else:
				owners[key] = [i]
	var by_root: Dictionary = {}
	for key: Vector2i in owners:
		if (owners[key] as Array).size() != 1:
			continue
		var poly: PackedInt32Array = mesh.get_polygon((owners[key] as Array)[0])
		var inside := Vector3.ZERO
		for k: int in poly:
			inside += v[k] / poly.size()
		var root_id: int = _find(parent, key.x)
		if not by_root.has(root_id):
			by_root[root_id] = {"edges": [], "area": 0.0}
		(by_root[root_id]["edges"] as Array).append([v[key.x], v[key.y], inside])
	for i: int in mesh.get_polygon_count():
		var poly: PackedInt32Array = mesh.get_polygon(i)
		var root_id: int = _find(parent, poly[0])
		if not by_root.has(root_id):
			continue
		for j: int in range(1, poly.size() - 1):
			by_root[root_id]["area"] += (v[poly[j]] - v[poly[0]]).cross(v[poly[j + 1]] - v[poly[0]]).length() * 0.5
	var islands: Array[Dictionary] = []
	for island: Dictionary in by_root.values():
		if float(island["area"]) >= MIN_ISLAND_M2:
			islands.append(island)
	return islands


static func _find(parent: Array, i: int) -> int:
	while int(parent[i]) != i:
		i = int(parent[i])
	return i


static func _border_points(island: Dictionary) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for edge: Array in island["edges"]:
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		var steps: int = maxi(1, ceili(a.distance_to(b) / 0.25))
		for s: int in steps + 1:
			points.append(a.lerp(b, float(s) / steps))
	return points


static func _capsule_fits(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = PROBE_RADIUS_M
	shape.height = PROBE_HEIGHT_M
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = WORLD_LAYER
	var lift := Vector3.UP * (PROBE_HEIGHT_M * 0.5 + PROBE_LIFT_M)
	query.transform = Transform3D(Basis.IDENTITY, from + lift)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	query.motion = to - from
	var fractions: PackedFloat32Array = space.cast_motion(query)
	if fractions.is_empty() or fractions[0] < 0.99:
		return false
	var mid: Vector3 = from.lerp(to, 0.5)
	var ground := PhysicsRayQueryParameters3D.create(mid + Vector3.UP, mid + Vector3.DOWN, WORLD_LAYER)
	return not space.intersect_ray(ground).is_empty()


## The shortest walkable squeeze between each pair of pieces gets one two-way link.
static func _add_squeeze_links(space: PhysicsDirectSpaceState3D, islands: Array[Dictionary], holder: Node3D) -> void:
	for i: int in islands.size():
		var from_points: Array[Vector3] = _border_points(islands[i])
		for j: int in range(i + 1, islands.size()):
			var pairs: Array = []
			var to_points: Array[Vector3] = _border_points(islands[j])
			for a: Vector3 in from_points:
				for b: Vector3 in to_points:
					var flat: float = Vector2(a.x - b.x, a.z - b.z).length()
					if flat <= SQUEEZE_MAX_M and absf(a.y - b.y) <= SQUEEZE_MAX_STEP_M:
						pairs.append([a.distance_to(b), a, b])
			pairs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			for pair: Array in pairs:
				if _capsule_fits(space, pair[1], pair[2]):
					_add_link(holder, pair[1], pair[2], true)
					break


## One drop off a piece that stands above other ground, at the edge that gives the shortest way to `goal`.
static func _add_drop_link(space: PhysicsDirectSpaceState3D, map: RID, island: Dictionary, goal: Vector3, holder: Node3D) -> bool:
	var best: float = INF
	var pick: Array[Vector3] = []
	for edge: Array in island["edges"]:
		var mid: Vector3 = ((edge[0] as Vector3) + (edge[1] as Vector3)) * 0.5
		var side: Vector3 = (edge[1] as Vector3) - (edge[0] as Vector3)
		var outward := Vector3(side.z, 0.0, -side.x).normalized()
		if outward.dot(mid - (edge[2] as Vector3)) < 0.0:
			outward = -outward
		for reach: float in DROP_REACH_M:
			var over: Vector3 = mid + outward * reach
			var down := PhysicsRayQueryParameters3D.create(over + Vector3.UP, over + Vector3.DOWN * DROP_MAX_M, WORLD_LAYER)
			var hit: Dictionary = space.intersect_ray(down)
			if hit.is_empty():
				continue
			var land: Vector3 = hit["position"]
			var head := PhysicsRayQueryParameters3D.create(mid + Vector3.UP * 1.3, over + Vector3.UP * 1.3, WORLD_LAYER)
			if mid.y - land.y < DROP_MIN_M or not space.intersect_ray(head).is_empty():
				continue
			var on: Vector3 = NavigationServer3D.map_get_closest_point(map, land)
			if on.distance_to(land) > 0.4:
				continue
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, on, goal, true)
			if path.size() < 2 or path[path.size() - 1].distance_to(goal) > 1.0:
				continue
			var total: float = mid.distance_to(on)
			for p: int in path.size() - 1:
				total += path[p].distance_to(path[p + 1])
			if total < best:
				best = total
				pick = [mid, on]
			break
	if pick.is_empty():
		return false
	_add_link(holder, pick[0], pick[1], false)
	return true


static func _add_link(holder: Node3D, from: Vector3, to: Vector3, two_way: bool) -> void:
	var link := NavigationLink3D.new()
	link.name = ("Squeeze_%d" if two_way else "Drop_%d") % holder.get_child_count()
	link.bidirectional = two_way
	link.start_position = from
	link.end_position = to
	holder.add_child(link)
