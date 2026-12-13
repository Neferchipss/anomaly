class_name CharacterLook
extends RefCounted
## How every enemy wears the shared comic shader, in one place. The world's shadows go to the zone tint with
## halftone dots; a character's keep its own colour, have no dots, and get a hard light along the silhouette,
## so it reads against a shadowed wall.


## `edge` is the strength of that light: dark enemies need more of it.
static func apply(mat: ShaderMaterial, edge: float = 0.65) -> void:
	mat.set_shader_parameter(&"band_mid_brightness", 0.78)
	mat.set_shader_parameter(&"band_shadow_brightness", 0.56)
	mat.set_shader_parameter(&"shadow_tint_strength", 0.10)
	mat.set_shader_parameter(&"halftone_enabled", false)
	mat.set_shader_parameter(&"edge_light", edge)
	mat.set_shader_parameter(&"edge_light_width", 0.30)
