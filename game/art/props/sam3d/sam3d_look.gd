class_name Sam3dLook
extends RefCounted
## SAM 3D models inside the level kits (#1675): their one material is named `sam3d_<prop>` and its painted texture is
## `textures/<prop>.png`. The kit prop scripts call `apply` after building their comic material, so a SAM model
## keeps the zone's light bands and shadow tint and shows its own texture instead of a flat palette colour.

const PREFIX := "sam3d_"
const TEXTURE := "res://art/props/sam3d/textures/%s.png"


static func apply(m: ShaderMaterial, key: String) -> void:
	if not key.begins_with(PREFIX):
		return
	m.set_shader_parameter("albedo_color", Color.WHITE)
	m.set_shader_parameter("albedo_texture", load(TEXTURE % key.trim_prefix(PREFIX)))
