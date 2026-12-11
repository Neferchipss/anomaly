class_name InkHull
extends RefCounted
## Distance-culled ink outline for kit props (#793). The inverted-hull outline used to be a `next_pass` on
## every outlined surface, so each prop drew twice at any distance. Now it is a child mesh of the prop's
## mesh that shares the mesh, uses `material_override = ink`, casts no shadow and disappears past 35 m,
## where the hull is sub-pixel. Small scatter gets no hull at all.

const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
const RANGE_END_M := 35.0
const RANGE_MARGIN_M := 3.0
## A mesh whose longest side is under this (metres, node scale applied) is scatter: no outline.
const SCATTER_MAX_M := 1.0
## Material or file names that mark scatter whatever their size.
const SCATTER_WORDS: PackedStringArray = ["litter", "rubble", "silt", "laundry", "decal", "scatter", "debris"]
const HULL_NAME := "InkHull"

static var _ink_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func ink_material(grow_m: float) -> StandardMaterial3D:
	if _ink_cache.has(grow_m):
		return _ink_cache[grow_m]
	var ink := StandardMaterial3D.new()
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = INK
	ink.grow = true
	ink.grow_amount = grow_m
	_ink_cache[grow_m] = ink
	return ink


static func is_scatter_name(key: String) -> bool:
	var k := key.to_lower()
	for w: String in SCATTER_WORDS:
		if k.contains(w):
			return true
	return false


## `outlined(surface_index, source_material_name) -> bool` says which surfaces of a mesh get an outline.
## Adds the hull child to every MeshInstance3D under `root` that has at least one outlined surface and is
## not scatter (by size or by name; `scatter_max_m` 0 turns the size rule off, as breakable props need). Returns the number of hull children added.
static func add_hulls(root: Node, grow_m: float, outlined: Callable, scatter_max_m: float = SCATTER_MAX_M) -> int:
	var n: int = 0
	var meshes: Array[Node] = []
	if root is MeshInstance3D:
		meshes.append(root)
	meshes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	var ink := ink_material(grow_m)
	for node: Node in meshes:
		var mi := node as MeshInstance3D
		if mi.name == HULL_NAME or mi.mesh == null:
			continue
		if is_scatter_name(String(mi.name)) or _is_small(mi, scatter_max_m):
			continue
		var hull_mesh := _hull_mesh(mi.mesh, outlined)
		if hull_mesh == null:
			continue
		# A one-instance MultiMeshInstance3D, not a MeshInstance3D: it shares the mesh and draws identically, but
		# stays out of surface counts that walk MeshInstance3D nodes (test_l3_facade_c).
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = hull_mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var hull := MultiMeshInstance3D.new()
		hull.name = HULL_NAME
		hull.multimesh = mm
		hull.material_override = ink
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hull.visibility_range_end = RANGE_END_M
		hull.visibility_range_end_margin = RANGE_MARGIN_M
		hull.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mi.add_child(hull)
		n += 1
	return n


static func _is_small(mi: MeshInstance3D, limit: float) -> bool:
	var size: Vector3 = mi.mesh.get_aabb().size
	var s: Vector3 = Vector3.ONE
	var cur: Node = mi
	while cur is Node3D:
		s *= (cur as Node3D).scale.abs()
		if cur.get_parent() == null or not (cur.get_parent() is Node3D):
			break
		cur = cur.get_parent()
	return maxf(size.x * s.x, maxf(size.y * s.y, size.z * s.z)) < limit


## The source mesh itself when every surface is outlined, null when none is, else a copy holding only the
## outlined surfaces (cached per source mesh).
static func _hull_mesh(src: Mesh, outlined: Callable) -> Mesh:
	var keep: Array[int] = []
	for s: int in src.get_surface_count():
		var mat: Material = src.surface_get_material(s)
		var key: String = mat.resource_name if mat != null else ""
		if bool(outlined.call(s, key)):
			keep.append(s)
	if keep.is_empty():
		return null
	if keep.size() == src.get_surface_count():
		return src
	var ck := "%d|%s" % [src.get_instance_id(), str(keep)]
	if _mesh_cache.has(ck):
		return _mesh_cache[ck]
	var out := ArrayMesh.new()
	for s: int in keep:
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), src.surface_get_arrays(s))
	_mesh_cache[ck] = out
	return out
