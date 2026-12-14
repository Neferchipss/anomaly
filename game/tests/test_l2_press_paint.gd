extends RefCounted
## #2117: the Crusher Pit press heads are painted worn blue-grey steel, not near-black slabs, and cost the same
## draw items: one material override per surface of the unchanged glb.

const SCENE_PATH := "res://levels/level2/l2_a1_crusher_pit.tscn"
const GLB := "res://art/env/level2/cp_press_head.glb"
const PRESS_SHADER := "res://art/env/level2/press_head.gdshader"
const PAINTED := ["cp_iron", "cp_hazard", "cp_steel", "cp_streak"]
const OLD_IRON := Color("35302f")
const FLOOR_ALBEDO := Color("6a5b52")
## Two value steps (of ten) over the old iron.
const MIN_LIFT := 0.19

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_press_heads_are_painted_steel_below_the_floor() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await tree.physics_frame
	var source: Node = (load(GLB) as PackedScene).instantiate()
	var want_surfaces: int = _body(source).mesh.get_surface_count()
	source.free()
	for block: String in ["PressHead_W", "PressHead_E"]:
		var mi: MeshInstance3D = _body(scene.get_node("Dressing/CrusherBlocks/" + block))
		if mi.mesh.get_surface_count() != want_surfaces:
			fail("%s has %d surfaces, the glb has %d" % [block, mi.mesh.get_surface_count(), want_surfaces])
		var painted: int = 0
		for s: int in mi.mesh.get_surface_count():
			var key: String = mi.mesh.surface_get_material(s).resource_name
			var m := mi.get_surface_override_material(s) as ShaderMaterial
			var is_press: bool = m != null and m.shader.resource_path == PRESS_SHADER
			if is_press != PAINTED.has(key):
				fail("%s surface %s: painted is %s" % [block, key, is_press])
			if not is_press:
				continue
			painted += 1
			var base: Color = _median(m.get_shader_parameter("press_paint") as Texture2D)
			if base.v < OLD_IRON.v + MIN_LIFT:
				fail("%s paint value %.2f is not two steps over %.2f" % [block, base.v, OLD_IRON.v])
			# the median pixel is the body steel, not the pale stencil or the dark chevrons
			if base.get_luminance() >= FLOOR_ALBEDO.get_luminance():
				fail("%s paint is brighter than the floor: %.3f" % [block, base.get_luminance()])
			if base.b <= base.r:
				fail("%s paint is not blue-grey: %s" % [block, base])
		if painted < 3:
			fail("%s has only %d painted surfaces" % [block, painted])
	tree.root.remove_child(scene)
	scene.free()


func _body(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.name != InkHull.HULL_NAME:
		return node as MeshInstance3D
	for c: Node in node.get_children():
		var found: MeshInstance3D = _body(c)
		if found != null:
			return found
	return null


## The pixel of middle brightness on a 128 x 128 sample of the sheet.
func _median(tex: Texture2D) -> Color:
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var pixels: Array[Color] = []
	for y: int in 128:
		for x: int in 128:
			pixels.append(img.get_pixel(x * img.get_width() / 128, y * img.get_height() / 128))
	pixels.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return pixels[pixels.size() / 2]
