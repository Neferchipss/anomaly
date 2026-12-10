extends RefCounted
## The Jackal Claw's mask wears the concept colours (#926): crimson crown, teal face plate,
## and the amber (#ffb21f) weakpoint read in the eyes and seams, brighter on hit and stagger.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const CRIMSON := Color("#c23a6e")
const TEAL := Color("#3f8f8a")
const AMBER := Color("#ffb21f")
const Visual := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func _pixel(tex: Texture2D, head_point: Vector3) -> Color:
	var img: Image = tex.get_image()
	var uv: Vector2 = Visual.mask_uv(head_point)
	return img.get_pixel(int(uv.x * img.get_width()), int(uv.y * img.get_height()))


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
		var crown := Vector3(0.0, 0.225, 0.0)
		var plate := Vector3(0.05, 0.10, 0.0)
		var eye := Vector3(Visual.MASK_EYE_X, Visual.MASK_EYE_Y, 0.0)
		var seam := Vector3(0.10, Visual.MASK_SEAM_Y, 0.0)
		if not _close(_pixel(albedo, crown), CRIMSON):
			fail("crown should be crimson #c23a6e")
		if not _close(_pixel(albedo, plate), TEAL):
			fail("face plate should be teal #3f8f8a")
		for p: Vector3 in [eye, Vector3(-eye.x, eye.y, 0.0), seam]:
			if not _close(_pixel(albedo, p), AMBER):
				fail("eye and seam should be amber #ffb21f at %s" % [p])
			if _pixel(glow, p).r < 0.99:
				fail("eyes and seams must glow at %s" % [p])
		if _pixel(glow, crown).r > 0.01 or _pixel(glow, plate).r > 0.01:
			fail("crown and plate must not glow")
		if not _close(mat.get_shader_parameter(&"emissive_color"), AMBER):
			fail("eye and seam emission should be #ffb21f")

		# Whole-head colours: the head part is crimson on top, teal on the muzzle.
		var head := visual.find_child("head", true, false) as MeshInstance3D
		var hmat := head.get_surface_override_material(0) as ShaderMaterial
		var pal: Image = (hmat.get_shader_parameter(&"albedo_texture") as Texture2D).get_image()
		if not _close(pal.get_pixel(0, 0), CRIMSON) or not _close(pal.get_pixel(1, 0), TEAL):
			fail("head palette should be crimson and teal")
		if Visual.head_zone_for(Vector3(0.0, 0.4, -0.1)) != Visual.MASK_ZONE_CROWN:
			fail("ears and crown should be crimson")
		if Visual.head_zone_for(Vector3(0.0, 0.02, -0.3)) != Visual.MASK_ZONE_PLATE:
			fail("muzzle should be teal")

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


func test_second_claw_reuses_paint_and_meshes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var claws: Array[Node3D] = []
	for i: int in 2:
		var c: Node3D = ClawScene.instantiate()
		c.set("ai_enabled", false)
		tree.root.add_child(c)
		claws.append(c)
	await tree.process_frame
	var mats: Array[ShaderMaterial] = []
	var meshes: Array[Mesh] = []
	for c: Node3D in claws:
		var m := c.get_node(^"VisualRoot").find_child("mask", true, false) as MeshInstance3D
		mats.append(m.get_surface_override_material(0) as ShaderMaterial)
		meshes.append(m.mesh)
	if mats[0] == mats[1]:
		fail("each Claw needs its own mask material so one flashes alone")
	if mats[0].get_shader_parameter(&"albedo_texture") != mats[1].get_shader_parameter(&"albedo_texture"):
		fail("the mask albedo texture should be shared between Claws")
	if mats[0].get_shader_parameter(&"emissive_mask") != mats[1].get_shader_parameter(&"emissive_mask"):
		fail("the mask emission texture should be shared between Claws")
	if meshes[0] != meshes[1]:
		fail("the re-UV'd mask mesh should be shared between Claws")
	for c: Node3D in claws:
		tree.root.remove_child(c)
		c.free()
