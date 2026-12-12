extends RefCounted
## Real UVs for the Level 5 prop primitives (#1034): the detail shader's uv mode reads UV in metres (u along
## the band, v up). Boxes: each face by its normal (walls u = along the face, v = up; tops u = x, v = z).
## Cylinders: u = metres along the axis, v = metres round the circumference. Triangle count is unchanged.


static func metric(mesh: Mesh) -> Mesh:
	if not (mesh is BoxMesh or mesh is CylinderMesh):
		return mesh
	var arrays: Array = (mesh as PrimitiveMesh).get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var old_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uvs := PackedVector2Array()
	uvs.resize(verts.size())
	var circ: float = 0.0
	if mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		circ = TAU * (cm.top_radius + cm.bottom_radius) * 0.5
	for i: int in range(verts.size()):
		var p: Vector3 = verts[i]
		var n: Vector3 = norms[i]
		if mesh is CylinderMesh and absf(n.y) < 0.7:
			uvs[i] = Vector2(p.y, -old_uv[i].x * circ)
		elif absf(n.y) > 0.7:
			uvs[i] = Vector2(p.x, -p.z)
		elif absf(n.x) > 0.7:
			uvs[i] = Vector2(p.z * signf(n.x), -p.y)
		else:
			uvs[i] = Vector2(p.x * -signf(n.z), -p.y)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am
