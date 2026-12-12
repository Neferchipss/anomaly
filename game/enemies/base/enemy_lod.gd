class_name EnemyLod
extends RefCounted
## Far-LOD meshes for the enemy models (#1323).
##
## A wave of Claws, Pouncers and Kites drew 120k+ triangles before the arena's own. The `.glb` imports
## already carry Godot's auto LODs for the Claw and Pouncer; the Kite's meshes do not simplify (so its
## far LOD is clustered here) and the Herald's `.glb` has no import at all (so its LODs are generated at
## load). All of it is Godot's own mesh LOD: the same surfaces and materials draw at a lower index
## count, so the comic shader and the `next_pass` ink hull stay on the mesh and the outline does not swap.
##
## Which LOD draws is Godot's screen-space rule: a LOD is used once its `edge_length` projects under
## `mesh_lod_threshold` pixels, scaled by the instance's `lod_bias`. The clustered LOD is keyed at
## `FAR_EDGE_M`, which at a 68 degree / 1080p camera is about 12 m (edge * 800 px/m).

const FAR_EDGE_M := 0.015
## 1.0 = the engine's own distances; < 1 would switch earlier.
const LOD_BIAS := 1.0
const MAX_STEPS := 24

static var _cache: Dictionary = {} # "<key>/<node name>" -> ArrayMesh


## Triangles of the farthest LOD of every surface of `mesh` (the plain count when it has none).
static func far_tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total: int = 0
	for s: int in mesh.get_surface_count():
		var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), s)
		var tris: int = int(d.get("index_count", 0)) / 3
		var lods: Array = d.get("lods", [])
		if not lods.is_empty():
			var bytes: int = (lods[lods.size() - 1]["index_data"] as PackedByteArray).size()
			tris = bytes / (4 if int(d.get("vertex_count", 0)) > 65535 else 2) / 3
		total += tris
	return total


## Gives every mesh under `root` a far LOD so the whole model draws at `far_budget` triangles or fewer
## beyond about 12 m. `cache_key` names the model (meshes are cached per key and node name, so a second
## spawn costs nothing). Returns the far triangle count.
static func apply(root: Node, cache_key: String, far_budget: int) -> int:
	var instances: Array[MeshInstance3D] = []
	_collect(root, instances)
	var all_cached: bool = true
	for mi: MeshInstance3D in instances:
		if not _cache.has(_key(cache_key, mi)):
			all_cached = false
	if not all_cached:
		_build(instances, cache_key, far_budget)
	var total: int = 0
	for mi: MeshInstance3D in instances:
		var lodded: ArrayMesh = _cache[_key(cache_key, mi)]
		if mi.mesh != lodded:
			mi.mesh = lodded
		mi.lod_bias = LOD_BIAS
		total += far_tris(lodded)
	return total


static func _key(cache_key: String, mi: MeshInstance3D) -> String:
	return "%s/%s" % [cache_key, mi.name]


static func _collect(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect(child, out)


static func _build(instances: Array[MeshInstance3D], cache_key: String, far_budget: int) -> void:
	# 1. Godot's own simplifier. Meshes the import already simplified are kept as they are.
	var auto: Dictionary = {} # MeshInstance3D -> ArrayMesh
	var total: int = 0
	for mi: MeshInstance3D in instances:
		var mesh: Mesh = mi.mesh
		var made: ArrayMesh = mesh as ArrayMesh
		if made == null or not _has_lods(mesh):
			var im := ImporterMesh.new()
			for s: int in mesh.get_surface_count():
				im.add_surface(mesh.surface_get_primitive_type(s), mesh.surface_get_arrays(s), [], {}, mesh.surface_get_material(s), mesh.surface_get_name(s))
			im.generate_lods(180.0, 180.0, [])
			made = im.get_mesh()
		auto[mi] = made
		total += far_tris(made)
	if total <= far_budget:
		for mi: MeshInstance3D in instances:
			_cache[_key(cache_key, mi)] = auto[mi]
		return
	# 2. The meshes would not simplify enough: cluster vertices on a grid, coarser until it fits.
	var cell_frac: float = 0.004
	var best: Dictionary = {}
	for _step: int in MAX_STEPS:
		best = {}
		total = 0
		for mi: MeshInstance3D in instances:
			var made2: ArrayMesh = _clustered(mi.mesh, cell_frac)
			best[mi] = made2
			total += far_tris(made2)
		if total <= far_budget:
			break
		cell_frac *= 1.3
	for mi: MeshInstance3D in instances:
		_cache[_key(cache_key, mi)] = best[mi]


static func _has_lods(mesh: Mesh) -> bool:
	for s: int in mesh.get_surface_count():
		if not (RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", []) as Array).is_empty():
			return true
	return false


static func _clustered(mesh: Mesh, cell_frac: float) -> ArrayMesh:
	var aabb: AABB = mesh.get_aabb()
	var cell: float = maxf(aabb.get_longest_axis_size() * cell_frac, 0.0005)
	var im := ImporterMesh.new()
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var lods := {}
		var far: PackedInt32Array = _cluster_indices(arrays, cell)
		var full: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arrays[Mesh.ARRAY_INDEX] != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if not far.is_empty() and far.size() < full: # the engine rejects a LOD that is not smaller
			lods[FAR_EDGE_M] = far
		im.add_surface(mesh.surface_get_primitive_type(s), arrays, [], lods, mesh.surface_get_material(s), mesh.surface_get_name(s))
	return im.get_mesh()


## Triangles of `arrays` with every vertex snapped to the first vertex seen in its grid cell; the
## triangles that collapse are dropped. Empty when nothing would be left.
static func _cluster_indices(arrays: Array, cell: float) -> PackedInt32Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if src.is_empty():
		src.resize(verts.size())
		for i: int in verts.size():
			src[i] = i
	var rep := PackedInt32Array()
	rep.resize(verts.size())
	var seen := {} # Vector3i -> vertex index
	for i: int in verts.size():
		var v: Vector3 = verts[i]
		var key := Vector3i(floori(v.x / cell), floori(v.y / cell), floori(v.z / cell))
		if not seen.has(key):
			seen[key] = i
		rep[i] = seen[key]
	var out := PackedInt32Array()
	for t: int in range(0, src.size() - 2, 3):
		var a: int = rep[src[t]]
		var b: int = rep[src[t + 1]]
		var c: int = rep[src[t + 2]]
		if a != b and b != c and a != c:
			out.append_array(PackedInt32Array([a, b, c]))
	return out
