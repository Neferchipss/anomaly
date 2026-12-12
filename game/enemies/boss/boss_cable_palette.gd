class_name BossCablePalette
extends RefCounted
## One draw per cable part (#1236). `siphon_cable.glb` splits a segment into 4 flat-colour surfaces and the
## anchor into 6, and a chain has 10 segments. `join()` puts them on one surface and points each part's UVs
## at its own pixel of a tiny palette, so `material()` draws the same colours and roughness in one go.
## The amber weakpoint surface is kept apart (the cable lights and darkens it).

## Pixel order of the palette: the glb's material names.
const NAMES: Array[String] = ["siphon_steel", "siphon_cable", "siphon_clamp", "siphon_iron",
		"siphon_girder", "siphon_scorch"]
const ROPE := 1
const PIXELS := &"palette_pixels"

## Colour and roughness of each pixel, read from the glb's materials by `join()`.
static var _colors: PackedColorArray = PackedColorArray()
static var _roughness: PackedFloat32Array = PackedFloat32Array()


## `mesh` with every palette surface merged into surface 0; other surfaces (the weakpoint) follow as they were.
## Surface 0 carries `carrier` as its material, so callers can still find it by name.
static func join(mesh: Mesh, carrier: String) -> ArrayMesh:
	_init_tables()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var kept: Array[int] = []
	for s: int in mesh.get_surface_count():
		var source := mesh.surface_get_material(s) as BaseMaterial3D
		var slot: int = -1 if source == null else NAMES.find(source.resource_name)
		if slot < 0:
			kept.append(s)
			continue
		_colors[slot] = source.albedo_color
		_roughness[slot] = source.roughness
		var arrays: Array = mesh.surface_get_arrays(s)
		var base: int = verts.size()
		var part: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		verts.append_array(part)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var uv := Vector2((slot + 0.5) / NAMES.size(), 0.5)
		for i: int in part.size():
			uvs.append(uv)
		var part_indices: PackedInt32Array = PackedInt32Array() if arrays[Mesh.ARRAY_INDEX] == null \
				else arrays[Mesh.ARRAY_INDEX]
		if part_indices.is_empty():
			for i: int in part.size():
				indices.append(base + i)
		else:
			for i: int in part_indices:
				indices.append(base + i)
	var out := ArrayMesh.new()
	var joined: Array = []
	joined.resize(Mesh.ARRAY_MAX)
	joined[Mesh.ARRAY_VERTEX] = verts
	joined[Mesh.ARRAY_NORMAL] = normals
	joined[Mesh.ARRAY_TEX_UV] = uvs
	joined[Mesh.ARRAY_INDEX] = indices
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined)
	var name_material := StandardMaterial3D.new()
	name_material.resource_name = carrier
	out.surface_set_material(0, name_material)
	for s: int in kept:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(s))
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


## A material that paints a joined surface. `rope` (colour, roughness) replaces the rope's pixel; leave the
## colour transparent to keep the glb's own rope.
static func material(rope: Color = Color.TRANSPARENT, rope_roughness: float = 0.0) -> StandardMaterial3D:
	_init_tables()
	var albedo := Image.create(NAMES.size(), 1, false, Image.FORMAT_RGBA8)
	var rough := Image.create(NAMES.size(), 1, false, Image.FORMAT_RGBA8)
	for i: int in NAMES.size():
		var own: bool = i == ROPE and rope.a > 0.0
		albedo.set_pixel(i, 0, rope if own else _colors[i])
		var r: float = rope_roughness if own else _roughness[i]
		rough.set_pixel(i, 0, Color(r, r, r))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.roughness = 1.0
	mat.roughness_texture = ImageTexture.create_from_image(rough)
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED # as the glb's materials
	mat.set_meta(PIXELS, albedo)
	return mat


## Repaints only the rope's pixel of a material made by `material()`.
static func set_rope_color(mat: StandardMaterial3D, color: Color) -> void:
	var image: Image = pixels(mat)
	image.set_pixel(ROPE, 0, color)
	(mat.albedo_texture as ImageTexture).update(image)


## The palette's pixels as last painted (kept on the CPU: reading a texture back is slow, and empty headless).
static func pixels(mat: StandardMaterial3D) -> Image:
	return mat.get_meta(PIXELS) as Image


static func _init_tables() -> void:
	if _colors.is_empty():
		_colors.resize(NAMES.size())
		_roughness.resize(NAMES.size())
