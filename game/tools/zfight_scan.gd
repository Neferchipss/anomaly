class_name ZFightScan
extends RefCounted
## #2259: finds pairs of visible, overlapping, nearly coplanar, same-facing faces in an assembled scene: the
## surfaces that flicker (z-fight). Reads what is really drawn: MeshInstance3D meshes, the meshes CSG roots
## and MultiMesh instances produce at run time. Faces of one mesh instance never pair with each other.
## Pairs whose materials are both transparent with different `render_priority` are ordered, not flickering.
##
## `ZFightScan.scan(root)` -> Array of finding Dictionaries { a, b, pos, gap, area, normal } (a, b = node paths).
## `ZFightScan.by_piece(findings, root)` -> { piece name: count } where a piece is a direct child of `root`.

const GAP_M := 0.01 ## planes closer than this fight at gameplay distances (depth is fine above ~1 cm)
const MIN_AREA_M2 := 0.02 ## overlap smaller than this is an edge sliver, not a surface
const NORMAL_DOT := 0.9995
const CELL_M := 4.0
const MAX_TRIS := 400000
const INCLUDE_MULTIMESH := true


class Tri:
	var a: Vector3
	var b: Vector3
	var c: Vector3
	var n: Vector3
	var d: float
	var src: int ## index into the source list
	var box: AABB


## With `root` inside the tree, a pair whose overlap lies under solid collision (a wall face buried in another
## solid, found by a short ray along the face normal) is dropped: nobody can see it.
static func scan(root: Node, gap_m: float = GAP_M, min_area: float = MIN_AREA_M2) -> Array:
	var sources: Array = []
	var tris: Array[Tri] = []
	_collect(root, sources, tris)
	var space: PhysicsDirectSpaceState3D = null
	if root is Node3D and (root as Node3D).is_inside_tree():
		space = (root as Node3D).get_world_3d().direct_space_state
	return _pair_up(sources, tris, gap_m, min_area, space)


static func _buried(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3) -> bool:
	if space == null:
		return false
	var q := PhysicsRayQueryParameters3D.create(p + n * 0.4, p + n * 0.06)
	q.collide_with_areas = false
	return not space.intersect_ray(q).is_empty()


static func by_piece(findings: Array, root: Node) -> Dictionary:
	var out: Dictionary = {}
	for f: Dictionary in findings:
		var piece: String = _piece_of(NodePath(f["a"]), root)
		out[piece] = int(out.get(piece, 0)) + 1
	return out


static func _piece_of(path: NodePath, root: Node) -> String:
	var rp: String = String(root.get_path())
	var s: String = String(path)
	if s.begins_with(rp + "/"):
		s = s.substr(rp.length() + 1)
	return s.get_slice("/", 0)


static func _collect(root: Node, sources: Array, tris: Array[Tri]) -> void:
	for n: Node in [root] + root.find_children("*", "Node3D", true, false):
		var n3 := n as Node3D
		if n3 == null or not n3.is_visible_in_tree() or String(n3.name).begins_with("InkHull"):
			continue # ink hulls are the outline shells (front-culled), not surfaces
		if n3 is MultiMeshInstance3D and String(n3.name).begins_with("@"):
			continue # anonymous MultiMesh copies are the outline hulls of a batch; the Batch_ node is the surface
		if n3 is GeometryInstance3D and (n3 as GeometryInstance3D).material_override is BaseMaterial3D \
				and ((n3 as GeometryInstance3D).material_override as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_FRONT:
			continue # a hull whose node name was lost (batched copies are named @MultiMeshInstance3D@n)
		if n3 is CSGShape3D:
			var csg := n3 as CSGShape3D
			if not csg.is_root_shape():
				continue
			var arr: Array = csg.get_meshes()
			if arr.size() >= 2 and arr[1] is Mesh:
				_add_mesh(n3, arr[1], csg.global_transform * (arr[0] as Transform3D), null, sources, tris)
			continue
		if n3 is MeshInstance3D:
			var mi := n3 as MeshInstance3D
			if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			_add_mesh(n3, mi.mesh, mi.global_transform, mi.material_override, sources, tris)
		elif n3 is MultiMeshInstance3D and INCLUDE_MULTIMESH: # off: ink-hull shells and scatter, see the PR
			var mm := (n3 as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
				continue
			var shadows_only: bool = (n3 as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if shadows_only:
				continue
			for i: int in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
				_add_mesh(n3, mm.mesh, n3.global_transform * mm.get_instance_transform(i), (n3 as GeometryInstance3D).material_override, sources, tris, i)


static func _add_mesh(node: Node3D, mesh: Mesh, xf: Transform3D, override: Material, sources: Array, tris: Array[Tri], instance: int = -1) -> void:
	if tris.size() > MAX_TRIS:
		return
	var src: int = sources.size()
	var surf_priority: Array = []
	for s: int in mesh.get_surface_count():
		var m: Material = override if override != null else mesh.surface_get_material(s)
		surf_priority.append(_priority(m))
	sources.append({"node": node, "instance": instance, "prio": surf_priority})
	var mirrored: bool = xf.basis.determinant() < 0.0
	for s: int in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count: int = idx.size() if idx.size() > 0 else verts.size()
		for i: int in range(0, count - 2, 3):
			var i0: int = idx[i] if idx.size() > 0 else i
			var i1: int = idx[i + 1] if idx.size() > 0 else i + 1
			var i2: int = idx[i + 2] if idx.size() > 0 else i + 2
			var t := Tri.new()
			t.a = xf * verts[i0]
			t.b = xf * verts[i1]
			t.c = xf * verts[i2]
			if mirrored:
				var tmp: Vector3 = t.b
				t.b = t.c
				t.c = tmp
			var cr: Vector3 = (t.b - t.a).cross(t.c - t.a)
			var len: float = cr.length()
			if len < 0.0001: # under 1 cm2 of area: nothing to fight over
				continue
			t.n = cr / len
			t.d = t.n.dot(t.a)
			t.src = src
			t.box = AABB(t.a, Vector3.ZERO).expand(t.b).expand(t.c)
			tris.append(t)


static func _priority(m: Material) -> Variant:
	if m == null:
		return null
	var transparent: bool = false
	if m is BaseMaterial3D:
		transparent = (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		transparent = (m as ShaderMaterial).shader.code.contains("blend_mix") or (m as ShaderMaterial).shader.code.contains("blend_add")
	if not transparent:
		return null
	return m.render_priority


static func _pair_up(sources: Array, tris: Array[Tri], gap_m: float, min_area: float, space: PhysicsDirectSpaceState3D = null) -> Array:
	var cells: Dictionary = {}
	for ti: int in tris.size():
		var t: Tri = tris[ti]
		var nk := Vector3i((t.n * 8.0).round())
		var lo := Vector3i((t.box.position / CELL_M).floor())
		var hi := Vector3i((t.box.end / CELL_M).floor())
		# a huge triangle would fill thousands of cells: clamp by testing it against its own cell range only
		if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) * (hi.z - lo.z + 1) > 512:
			hi = lo
		for x: int in range(lo.x, hi.x + 1):
			for y: int in range(lo.y, hi.y + 1):
				for z: int in range(lo.z, hi.z + 1):
					var key := Vector4i(x, y, z, nk.x * 289 + nk.y * 17 + nk.z)
					var bucket: PackedInt32Array = cells.get(key, PackedInt32Array())
					bucket.append(ti)
					cells[key] = bucket
	var seen: Dictionary = {}
	var found: Array = []
	for key: Vector4i in cells:
		var list: PackedInt32Array = cells[key]
		if list.size() < 2:
			continue
		for i: int in list.size():
			var t1: Tri = tris[list[i]]
			for j: int in range(i + 1, list.size()):
				var t2: Tri = tris[list[j]]
				if t1.src == t2.src:
					continue
				if t1.n.dot(t2.n) < NORMAL_DOT:
					continue
				var gap: float = absf(t1.n.dot(t2.a) - t1.d)
				if gap > gap_m:
					continue
				var na: int = (sources[t1.src]["node"] as Node).get_instance_id()
				var nb: int = (sources[t2.src]["node"] as Node).get_instance_id()
				if na == nb:
					continue # instances of one MultiMesh overlapping each other are scatter, not a surface pair
				# one finding per pair of nodes per plane: the first overlapping triangle pair stands for the rest
				var pk: String = "%d_%d" % [mini(na, nb), maxi(na, nb)]
				if seen.has(pk):
					continue
				if not t1.box.grow(gap_m).intersects(t2.box):
					continue
				var ov: Dictionary = _overlap(t1, t2)
				var area: float = ov["area"]
				if area < min_area:
					continue
				if _ordered(sources[t1.src], sources[t2.src]):
					continue
				if _buried(space, ov["point"], t1.n):
					continue
				seen[pk] = true
				var mid: Vector3 = (t1.a + t1.b + t1.c + t2.a + t2.b + t2.c) / 6.0
				found.append({
					"a": String((sources[t1.src]["node"] as Node).get_path()),
					"b": String((sources[t2.src]["node"] as Node).get_path()),
					"pos": ov["point"], "gap": gap, "area": area, "normal": t1.n,
				})
	return found


## Two layers with different priorities that are both blended are drawn in a fixed order: not a flicker.
static func nk_of(t: Tri) -> int:
	var k := Vector3i((t.n * 8.0).round())
	return k.x * 289 + k.y * 17 + k.z


static func _ordered(sa: Dictionary, sb: Dictionary) -> bool:
	var pa: Array = sa["prio"]
	var pb: Array = sb["prio"]
	if pa.is_empty() or pb.is_empty():
		return false
	for x: Variant in pa:
		for y: Variant in pb:
			if x == null or y == null or x == y:
				return false
	return true


static func _overlap(t1: Tri, t2: Tri) -> Dictionary:
	var u: Vector3 = (t1.b - t1.a).normalized()
	var v: Vector3 = t1.n.cross(u)
	var p1 := PackedVector2Array([_p(t1.a, t1.a, u, v), _p(t1.b, t1.a, u, v), _p(t1.c, t1.a, u, v)])
	var p2 := PackedVector2Array([_p(t2.a, t1.a, u, v), _p(t2.b, t1.a, u, v), _p(t2.c, t1.a, u, v)])
	var total: float = 0.0
	var best: PackedVector2Array = PackedVector2Array()
	var best_area: float = 0.0
	for poly: PackedVector2Array in Geometry2D.intersect_polygons(p1, p2):
		var pa: float = absf(_poly_area(poly))
		total += pa
		if pa > best_area:
			best_area = pa
			best = poly
	var c2 := Vector2.ZERO
	for q: Vector2 in best:
		c2 += q
	if best.size() > 0:
		c2 /= best.size()
	return {"area": total, "point": t1.a + u * c2.x + v * c2.y}


static func _p(q: Vector3, o: Vector3, u: Vector3, v: Vector3) -> Vector2:
	var r: Vector3 = q - o
	return Vector2(r.dot(u), r.dot(v))


static func _poly_area(p: PackedVector2Array) -> float:
	var s: float = 0.0
	for i: int in p.size():
		var q: Vector2 = p[(i + 1) % p.size()]
		s += p[i].x * q.y - q.x * p[i].y
	return s * 0.5


## One line per finding, worst first (biggest overlap), for a printed report.
static func report(findings: Array, root: Node, limit: int = 40) -> String:
	var sorted: Array = findings.duplicate()
	sorted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["area"]) > float(y["area"]))
	var lines: PackedStringArray = []
	for f: Dictionary in sorted.slice(0, limit):
		lines.append("%s  (%.1f, %.1f, %.1f)  gap %.1f cm  %.2f m2  %s | %s" % [
			_piece_of(NodePath(f["a"]), root), f["pos"].x, f["pos"].y, f["pos"].z,
			float(f["gap"]) * 100.0, f["area"], String(f["a"]).get_file(), String(f["b"]).get_file()])
	return "\n".join(lines)
