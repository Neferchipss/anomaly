extends RefCounted
## Headless test for #853: a Kite whose lift core breaks swaps to scrap_kite_core_broken.glb.

const VisualScript := preload("res://enemies/scrap_kite/scrap_kite_visual.gd")

var _failed: Array[String] = []


func fail(message: String) -> void:
	_failed.append(message)


func test_broken_core_replaces_intact_core_on_burst() -> void:
	var holder := Node3D.new()
	Engine.get_main_loop().root.add_child(holder)
	var visual: ScrapKiteVisual = VisualScript.new()
	holder.add_child(visual)
	var broken: MeshInstance3D = visual.get_broken_core()
	var intact: MeshInstance3D = visual.get_core_mesh()
	if broken == null:
		fail("the broken core glb must load")
	else:
		if broken.visible:
			fail("the broken core stays hidden while the core is intact")
		if broken.get_parent() != intact.get_parent():
			fail("the broken core must sit in the same pivot as lift_core")
		if broken.mesh.get_surface_count() == 0:
			fail("the broken core must have geometry")
		var tris: int = 0
		for i: int in broken.mesh.get_surface_count():
			var arrays: Array = broken.mesh.surface_get_arrays(i)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3 if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		if tris > 3000:
			fail("the broken core is %d tris, too heavy for the Kite's 8k budget" % tris)
		visual.burst_core()
		if intact.visible:
			fail("the intact core must be hidden after the core breaks")
		if not broken.visible:
			fail("the broken core must show after the core breaks")
		for i: int in broken.mesh.get_surface_count():
			var mat := broken.get_surface_override_material(i) as ShaderMaterial
			if mat != null and mat.get_shader_parameter(&"emissive_enabled") == true:
				fail("no amber emission on the broken core")
	holder.queue_free()
