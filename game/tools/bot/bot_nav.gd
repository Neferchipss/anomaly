extends RefCounted
## Walking routes for the arena bot (#1525): bakes a navigation mesh from the arena's static
## colliders into its own NavigationServer map, so enemy NavigationAgents on the world map are
## not affected. Drops and jumps are not in the mesh: a route that cannot get near the goal
## returns an empty path and the bot walks straight.

const AGENT_RADIUS_M := 0.5
const AGENT_HEIGHT_M := 1.75
const MAX_CLIMB_M := 0.5
const CELL_M := 0.25
const GOAL_NEAR_M := 2.5

var _map: RID = RID()
var _region: RID = RID()


func bake(world_root: Node) -> void:
	free_map()
	if world_root == null or not world_root.is_inside_tree():
		return
	var mesh := NavigationMesh.new()
	mesh.agent_radius = AGENT_RADIUS_M
	mesh.agent_height = AGENT_HEIGHT_M
	mesh.agent_max_climb = MAX_CLIMB_M
	mesh.cell_size = CELL_M
	mesh.cell_height = CELL_M
	var source := NavigationMeshSourceGeometryData3D.new()
	_add_colliders(source, world_root)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	_drop_overlaps(mesh)
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, CELL_M)
	NavigationServer3D.map_set_cell_height(_map, CELL_M)
	NavigationServer3D.map_set_use_async_iterations(_map, false)
	NavigationServer3D.map_set_active(_map, true)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_region, _map)
	NavigationServer3D.region_set_navigation_mesh(_region, mesh)
	NavigationServer3D.map_force_update(_map)


## Baking a whole level at once can leave a few floor polygons stacked on one edge (a thin floor inside a solid block).
## The engine joins two polygons per edge and warns about any more ("N edge error(s)"), so the extra ones go.
static func _drop_overlaps(mesh: NavigationMesh) -> int:
	var vertices: PackedVector3Array = mesh.get_vertices()
	var used: Dictionary = {}
	var keep: Array[PackedInt32Array] = []
	for i: int in mesh.get_polygon_count():
		var poly: PackedInt32Array = mesh.get_polygon(i)
		var keys: Array = []
		for k: int in poly.size():
			var ends: Array = [Vector3i((vertices[poly[k]] / CELL_M).floor()), Vector3i((vertices[poly[(k + 1) % poly.size()]] / CELL_M).floor())]
			ends.sort()
			keys.append(ends)
		if keys.any(func(key: Array) -> bool: return int(used.get(key, 0)) >= 2):
			continue
		for key: Array in keys:
			used[key] = int(used.get(key, 0)) + 1
		keep.append(poly)
	var dropped: int = mesh.get_polygon_count() - keep.size()
	if dropped > 0:
		mesh.clear_polygons()
		for poly: PackedInt32Array in keep:
			mesh.add_polygon(poly)
	return dropped


## The static collision faces, gathered here: Godot's own parser reads CSG meshes back from the
## renderer and warns about it (which `test_bot_log_clean` rejects).
func _add_colliders(source: NavigationMeshSourceGeometryData3D, node: Node) -> void:
	var csg := node as CSGShape3D
	if csg != null and csg.use_collision and csg.is_root_shape():
		var baked: ConcavePolygonShape3D = csg.bake_collision_shape()
		if baked != null and not baked.get_faces().is_empty():
			source.add_faces(baked.get_faces(), csg.global_transform)
	var body := node as StaticBody3D
	if body != null:
		for child: Node in body.get_children():
			var col := child as CollisionShape3D
			if col != null and col.shape != null and not col.disabled:
				_add_shape(source, col.shape, col.global_transform)
	for child: Node in node.get_children():
		_add_colliders(source, child)


func _add_shape(source: NavigationMeshSourceGeometryData3D, shape: Shape3D, xform: Transform3D) -> void:
	if shape is ConcavePolygonShape3D:
		source.add_faces((shape as ConcavePolygonShape3D).get_faces(), xform)
		return
	var box := BoxMesh.new()
	if shape is BoxShape3D:
		box.size = (shape as BoxShape3D).size
	elif shape is CylinderShape3D:
		var cyl := shape as CylinderShape3D
		box.size = Vector3(cyl.radius * 2.0, cyl.height, cyl.radius * 2.0)
	elif shape is ConvexPolygonShape3D:
		var points: PackedVector3Array = (shape as ConvexPolygonShape3D).points
		if points.is_empty():
			return
		var bounds := AABB(points[0], Vector3.ZERO)
		for point: Vector3 in points:
			bounds = bounds.expand(point)
		box.size = bounds.size
		xform = xform.translated_local(bounds.get_center())
	else:
		return
	source.add_faces(box.get_faces(), xform)


## Waypoints from `from` to `to`; empty when the mesh cannot take the bot near `to`.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not _map.is_valid():
		return PackedVector3Array()
	var points: PackedVector3Array = NavigationServer3D.map_get_path(_map, from, to, true)
	if points.is_empty():
		return points
	var end: Vector3 = points[points.size() - 1]
	if Vector2(end.x - to.x, end.z - to.z).length() > GOAL_NEAR_M:
		return PackedVector3Array()
	return points


func free_map() -> void:
	if _region.is_valid():
		NavigationServer3D.free_rid(_region)
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
	_region = RID()
	_map = RID()
