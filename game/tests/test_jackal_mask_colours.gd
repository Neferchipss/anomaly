extends RefCounted
## The Jackal Claw's mask wears the concept colours (#926): crimson crown, teal face plate,
## and the amber (#ffb21f) weakpoint read in the eyes and seams, brighter on hit and stagger.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const CRIMSON := Color("#c23a6e")
const TEAL := Color("#3f8f8a")
const AMBER := Color("#ffb21f")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func _zone_colour(tex: Texture2D, zone: int) -> Color:
	var img: Image = tex.get_image()
	return img.get_pixel(zone * 16 + 8, 8)


func test_mask_colours_and_glow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	tree.root.add_child(claw)
	await tree.process_frame

	var visual: Node = claw.get_node(^"VisualRoot")
	var mask := visual.find_child("mask", true, false) as MeshInstance3D
	var mat := mask.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		fail("mask has no comic shader material")
	else:
		var albedo := mat.get_shader_parameter(&"albedo_texture") as Texture2D
		var glow := mat.get_shader_parameter(&"emissive_mask") as Texture2D
		if not _close(_zone_colour(albedo, 0), CRIMSON):
			fail("crown zone should be crimson #c23a6e")
		if not _close(_zone_colour(albedo, 1), TEAL):
			fail("face plate zone should be teal #3f8f8a")
		if not _close(_zone_colour(albedo, 2), AMBER) or not _close(_zone_colour(albedo, 3), AMBER):
			fail("eye and seam zones should be amber #ffb21f")
		if _zone_colour(glow, 0).r > 0.01 or _zone_colour(glow, 1).r > 0.01:
			fail("crown and plate must not glow")
		if _zone_colour(glow, 2).r < 0.99 or _zone_colour(glow, 3).r < 0.99:
			fail("eyes and seams must glow")
		if not _close(mat.get_shader_parameter(&"emissive_color"), AMBER):
			fail("eye and seam emission should be #ffb21f")

		# All four zones are really used by the mesh (UV u picks the zone).
		var seen := {}
		var uvs: PackedVector2Array = mask.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		for uv: Vector2 in uvs:
			seen[int(uv.x * 4.0)] = true
		if seen.size() != 4:
			fail("mask mesh should use crown, plate, eye and seam zones, got %s" % [seen.keys()])

		var idle: float = mat.get_shader_parameter(&"emissive_energy")
		visual.call(&"set_staggered", true)
		var staggered: float = mat.get_shader_parameter(&"emissive_energy")
		visual.call(&"set_staggered", false)
		visual.call(&"trigger_hit_flash", true)
		var hit: float = mat.get_shader_parameter(&"emissive_energy")
		if not (staggered > idle and hit > staggered):
			fail("glow should rise idle %.2f < stagger %.2f < hit %.2f" % [idle, staggered, hit])

	tree.root.remove_child(claw)
	claw.free()
