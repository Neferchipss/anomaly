extends RefCounted
## #2259: trim baked flush with the wall it sits on (a wall's rim, an archway, a bunker's cap) flickers: both faces are
## at the same depth. This grows the trim's picture mesh a few millimetres, so it always wins. Colliders, the walkable
## floor and the saved scene do not change. Give trims that touch each other different amounts.

const WELD_M := 0.001


## `trims`: mesh path under `root` -> metres. A path that is not there is skipped (levels strip some pieces).
static func lift(root: Node, trims: Dictionary) -> void:
	for path: String in trims:
		var piece := root.get_node_or_null(NodePath(path)) as MeshInstance3D
		if piece != null and piece.mesh != null:
			piece.mesh = grown(piece.mesh, trims[path])


## A copy with every face moved out by `amount`. Corners move along all their faces at once, so no seam opens.
static func grown(mesh: Mesh, amount: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var faces_at: Dictionary = {}
		for i: int in points.size():
			var corner := Vector3i((points[i] / WELD_M).round())
			var faces: Array = faces_at.get_or_add(corner, [])
			var known: bool = false
			for n: Vector3 in faces:
				if n.dot(normals[i]) > 0.999:
					known = true
					break
			if not known:
				faces.append(normals[i])
		for i: int in points.size():
			var push := Vector3.ZERO
			for n: Vector3 in faces_at[Vector3i((points[i] / WELD_M).round())]:
				push += n
			points[i] += push * amount
		arrays[Mesh.ARRAY_VERTEX] = points
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(surface, mesh.surface_get_material(surface))
	return out
