extends RefCounted

# Web export config (#797): the web preset ships only the game, mobile texture formats are on, the web audio
# latency is set, and the gore decal pool has a quad stand-in for the Compatibility renderer.

const GoreVfxScript := preload("res://vfx/gore/gore_vfx.gd")

var _failed: Array[String] = []


func _web_exclude() -> PackedStringArray:
	var text: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	var in_web: bool = false
	for line: String in text.split("\n"):
		var l: String = line.strip_edges()
		if l.begins_with("[preset."):
			in_web = false
		if l == "name=\"Web\"":
			in_web = true
		if in_web and l.begins_with("exclude_filter="):
			var raw: String = l.trim_prefix("exclude_filter=").trim_prefix("\"").trim_suffix("\"")
			return PackedStringArray(raw.split(",", false))
	return PackedStringArray()


func test_web_exclude_filter() -> void:
	var ex: PackedStringArray = _web_exclude()
	for pattern: String in ["tests/*", "tools/*", "*/dev/*", "*/proof/*", "proof_out/*", "*_viewer*.tscn", "shaders/test/*", "art/enemies/brute/brute.glb"]:
		if not (pattern in ex):
			_failed.append("web exclude_filter misses %s" % pattern)
	# herald.glb is loaded by herald_visual.gd, so it must ship.
	if "art/enemies/herald/herald.glb" in ex:
		_failed.append("herald.glb is used by herald_visual.gd and must not be excluded")


func test_mobile_textures_and_latency() -> void:
	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	if not presets.contains("vram_texture_compression/for_mobile=true"):
		_failed.append("web preset: for_mobile must be true")
	var project: String = FileAccess.get_file_as_string("res://project.godot")
	if not project.contains("driver/output_latency.web=50"):
		_failed.append("project.godot: audio driver/output_latency.web=50 missing")


func test_gore_decal_web_quad_fallback() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var gore: Node = GoreVfxScript.new()
	gore.set("use_quad_fallback", true)
	tree.root.add_child(gore)
	gore.call("_ensure_decal_pool_capacity", 3)
	var decals: Array = gore.get("_decals")
	var quads: Array = gore.get("_decal_quads")
	if decals.is_empty() or quads.size() != decals.size() or quads[0] == null:
		_failed.append("web fallback: expected one quad per decal, got %d / %d" % [decals.size(), quads.size()])
	else:
		(decals[0] as Decal).size = Vector3(2.0, 0.78, 3.0)
		(decals[0] as Decal).modulate.a = 0.5
		gore.call("_sync_decal_quad", 0)
		var mi: MeshInstance3D = quads[0]
		if not is_equal_approx(mi.scale.x, 2.0) or not is_equal_approx(mi.scale.z, 3.0):
			_failed.append("web quad footprint %s does not follow the decal size" % str(mi.scale))
		if not is_equal_approx((mi.material_override as StandardMaterial3D).albedo_color.a, 0.5):
			_failed.append("web quad alpha does not follow the decal fade")
	gore.queue_free()


func test_gore_decal_desktop_has_no_quads() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var gore: Node = GoreVfxScript.new()
	gore.set("use_quad_fallback", false)
	tree.root.add_child(gore)
	gore.call("_ensure_decal_pool_capacity", 2)
	if (gore.get("_decals") as Array).is_empty():
		_failed.append("desktop decal pool did not build")
	for q: Variant in gore.get("_decal_quads"):
		if q != null:
			_failed.append("desktop decal pool must not build web quads")
	gore.queue_free()
