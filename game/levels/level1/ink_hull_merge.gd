extends RefCounted
## #1238: a kit mesh has one surface per material, and its InkHull copies them all, so one outline cost 2-6
## draws. The ink is one flat `material_override`, so the surfaces can be welded into a single one: same
## silhouette, same 35 m cull, one hull pass per prop.

static var _cache: Dictionary = {}


## Welds the surfaces of every InkHull under `root`. Call after the props have built their hulls (`_ready`).
static func merge(root: Node) -> void:
	for n: Node in root.find_children("InkHull", "MultiMeshInstance3D", true, false):
		var multi: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if multi != null and multi.mesh != null and multi.mesh.get_surface_count() > 1:
			multi.mesh = _welded(multi.mesh)


## One triangle surface with the positions and normals (`grow` needs only those) of every surface of `src`.
static func _welded(src: Mesh) -> Mesh:
	if _cache.has(src):
		return _cache[src]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for s: int in src.get_surface_count():
		var arrays: Array = src.surface_get_arrays(s)
		var base: int = verts.size()
		var part: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		verts.append_array(part)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx == null or (idx as PackedInt32Array).is_empty():
			for i: int in part.size():
				indices.append(base + i)
		else:
			for i: int in (idx as PackedInt32Array):
				indices.append(base + i)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	_cache[src] = mesh
	return mesh
