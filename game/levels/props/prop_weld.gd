extends RefCounted
## #1489: welds a prop part's surfaces into one, so it costs one draw and one ink-hull pass instead of one per
## material. The flat colours move into a small palette texture (one texel per source surface) read by the same
## comic surface shader, so the per-surface materials in the prop's .tscn stay the place to edit colours.
## Bolt heads (16-triangle pieces no wider than `BOLT_MAX_M`) become 4-triangle pyramids, so Level 1's 20 props
## stay inside the assembled level's triangle budget.
## Unshaded source materials (the lamps) go through the shader's emissive mask.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")

const BOLT_MAX_M := 0.105
const BOLT_TRIS := 16

static var _cache: Dictionary = {}  # source Mesh -> welded ArrayMesh


## Welds `target`'s surfaces, plus those of `extras` (which are freed), into `target`. `specular` is the one
## specular strength the welded part uses; `outlined` false leaves the ink hull off.
static func weld(target: MeshInstance3D, specular: float, extras: Array[MeshInstance3D] = [],
		outlined: bool = true) -> void:
	if target == null or target.mesh == null:
		return
	var key: Mesh = target.mesh
	if not _cache.has(key):
		_cache[key] = _build(target, specular, extras, outlined)
	for extra: MeshInstance3D in extras:
		extra.free()
	var mesh: ArrayMesh = _cache[key]
	target.mesh = mesh
	target.set_surface_override_material(0, mesh.surface_get_material(0))


static func _build(target: MeshInstance3D, specular: float, extras: Array[MeshInstance3D],
		outlined: bool) -> ArrayMesh:
	var parts: Array[MeshInstance3D] = [target]
	parts.append_array(extras)
	var texels: int = 0
	for part: MeshInstance3D in parts:
		texels += part.mesh.get_surface_count()

	var albedo := Image.create(texels, 1, false, Image.FORMAT_RGBA8)
	var glow := Image.create(texels, 1, false, Image.FORMAT_RGBA8)
	glow.fill(Color.BLACK)
	var glow_color := Color.BLACK
	var outline: Material = null
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var texel: int = 0
	for part: MeshInstance3D in parts:
		var xf: Transform3D = Transform3D.IDENTITY if part == target else target.transform.affine_inverse() * part.transform
		for s: int in part.mesh.get_surface_count():
			var mat: Material = part.get_active_material(s)
			var color := Color.WHITE
			if mat is ShaderMaterial:
				color = (mat as ShaderMaterial).get_shader_parameter(&"albedo_color")
			elif mat is BaseMaterial3D:
				color = (mat as BaseMaterial3D).albedo_color
				if (mat as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
					glow_color = color
					glow.set_pixel(texel, 0, Color.WHITE)
			if outline == null and mat != null:
				outline = mat.next_pass
			albedo.set_pixel(texel, 0, color)

			var arrays: Array = _with_pyramid_bolts(part.mesh.surface_get_arrays(s), part.mesh.get_aabb().get_center())
			var base: int = verts.size()
			var points: PackedVector3Array = arrays[0]
			var point_normals: PackedVector3Array = arrays[1]
			var uv := Vector2((texel + 0.5) / texels, 0.5)
			for i: int in points.size():
				verts.append(xf * points[i])
				normals.append((xf.basis * point_normals[i]).normalized())
				uvs.append(uv)
			for i: int in (arrays[2] as PackedInt32Array):
				indices.append(base + i)
			texel += 1

	var material := ShaderMaterial.new()
	material.shader = COMIC_SHADER
	material.set_shader_parameter(&"albedo_color", Color.WHITE)
	material.set_shader_parameter(&"albedo_texture", ImageTexture.create_from_image(albedo))
	material.set_shader_parameter(&"roughness_value", 0.9)
	material.set_shader_parameter(&"specular_strength", specular)
	if glow_color != Color.BLACK:
		material.set_shader_parameter(&"emissive_enabled", true)
		material.set_shader_parameter(&"emissive_color", glow_color)
		material.set_shader_parameter(&"emissive_energy", 1.0)
		material.set_shader_parameter(&"emissive_mask", ImageTexture.create_from_image(glow))
	material.next_pass = outline if outlined else null

	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, material)
	return mesh


## [vertices, normals, indices] of one surface, with every bolt head replaced by a pyramid pointing away from
## `center` (the mesh's middle) along the bolt's thinnest axis.
static func _with_pyramid_bolts(arrays: Array, center: Vector3) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		index = arrays[Mesh.ARRAY_INDEX]
	if index.is_empty():
		for i: int in points.size():
			index.append(i)

	# Pieces are triangles joined by shared positions (flat shading splits the vertices).
	var parent := {}
	var keys: Array[Vector3i] = []
	for p: Vector3 in points:
		var key := Vector3i((p * 1000.0).round())
		keys.append(key)
		parent[key] = key
	for t: int in range(0, index.size(), 3):
		for e: int in [1, 2]:
			parent[_root(parent, keys[index[t + e]])] = _root(parent, keys[index[t]])
	var pieces := {}  # root -> first index position of each of its triangles
	for t: int in range(0, index.size(), 3):
		var root: Vector3i = _root(parent, keys[index[t]])
		if not pieces.has(root):
			pieces[root] = []
		(pieces[root] as Array).append(t)

	var out_points: PackedVector3Array = points.duplicate()
	var out_normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var out_index := PackedInt32Array()
	for triangles: Array in pieces.values():
		var box := AABB(points[index[int(triangles[0])]], Vector3.ZERO)
		for t: int in triangles:
			for e: int in 3:
				box = box.expand(points[index[t + e]])
		if triangles.size() == BOLT_TRIS and box.size[box.get_longest_axis_index()] <= BOLT_MAX_M:
			_add_pyramid(box, center, out_points, out_normals, out_index)
			continue
		for t: int in triangles:
			for e: int in 3:
				out_index.append(index[t + e])
	# The bolts' old vertices are now unused; keep only what the triangles read.
	var remap := {}
	var used_points := PackedVector3Array()
	var used_normals := PackedVector3Array()
	for i: int in out_index.size():
		var old: int = out_index[i]
		if not remap.has(old):
			remap[old] = used_points.size()
			used_points.append(out_points[old])
			used_normals.append(out_normals[old])
		out_index[i] = remap[old]
	return [used_points, used_normals, out_index]


## Appends a four-sided pyramid filling `box`: its base on the side facing `center`, its tip on the other.
static func _add_pyramid(box: AABB, center: Vector3, points: PackedVector3Array, normals: PackedVector3Array,
		index: PackedInt32Array) -> void:
	var axis: int = box.get_shortest_axis_index()
	var u: int = (axis + 1) % 3
	var v: int = (axis + 2) % 3
	var outward: float = 1.0 if box.get_center()[axis] >= center[axis] else -1.0
	var apex: Vector3 = box.get_center()
	apex[axis] += outward * box.size[axis] * 0.5
	var corners: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector3 = box.get_center()
		corner[axis] -= outward * box.size[axis] * 0.5
		corner[u] += c.x * box.size[u] * 0.5
		corner[v] += c.y * box.size[v] * 0.5
		corners.append(corner)
	for i: int in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var normal: Vector3 = (b - a).cross(apex - a).normalized()
		if normal.dot((a + b + apex) / 3.0 - box.get_center()) < 0.0:
			normal = -normal
		# Godot's front faces wind clockwise: the right-hand cross of the edges points away from the normal.
		if (b - a).cross(apex - a).dot(normal) > 0.0:
			var swap: Vector3 = a
			a = b
			b = swap
		for p: Vector3 in [a, b, apex]:
			index.append(points.size())
			points.append(p)
			normals.append(normal)


static func _root(parent: Dictionary, key: Vector3i) -> Vector3i:
	while parent[key] != key:
		parent[key] = parent[parent[key]]
		key = parent[key]
	return key
