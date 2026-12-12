extends RefCounted
## #1489: welds a prop part's surfaces into one, so it costs one draw and one ink-hull pass instead of one per
## material. The flat colours move into a small palette texture (one texel per source surface) read by the same
## comic surface shader, so the per-surface materials in the prop's .tscn stay the place to edit colours.
## Unshaded source materials (the lamps) go through the shader's emissive mask.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")

static var _cache: Dictionary = {}  # source Mesh -> welded ArrayMesh


## Welds `target`'s surfaces, plus those of `extras` (which are freed), into `target`. `specular` is the one
## specular strength the welded part uses.
static func weld(target: MeshInstance3D, specular: float, extras: Array[MeshInstance3D] = []) -> void:
	if target == null or target.mesh == null:
		return
	var key: Mesh = target.mesh
	if not _cache.has(key):
		_cache[key] = _build(target, specular, extras)
	for extra: MeshInstance3D in extras:
		extra.free()
	var mesh: ArrayMesh = _cache[key]
	target.mesh = mesh
	target.set_surface_override_material(0, mesh.surface_get_material(0))


static func _build(target: MeshInstance3D, specular: float, extras: Array[MeshInstance3D]) -> ArrayMesh:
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

			var arrays: Array = part.mesh.surface_get_arrays(s)
			var base: int = verts.size()
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var point_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uv := Vector2((texel + 0.5) / texels, 0.5)
			for i: int in points.size():
				verts.append(xf * points[i])
				normals.append((xf.basis * point_normals[i]).normalized())
				uvs.append(uv)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			if index == null or (index as PackedInt32Array).is_empty():
				for i: int in points.size():
					indices.append(base + i)
			else:
				for i: int in (index as PackedInt32Array):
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
	material.next_pass = outline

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
