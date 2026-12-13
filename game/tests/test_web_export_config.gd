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
	for pattern: String in ["tests/*", "tools/*", "*/dev/*", "*/proof/*", "proof_out/*", "*_viewer*.tscn", "shaders/test/*"]:
		if not (pattern in ex):
			_failed.append("web exclude_filter misses %s" % pattern)
	# brute.glb is loaded by brute_visual.gd and herald.glb by herald_visual.gd, so both must ship.
	if _is_excluded("res://art/enemies/brute/brute.glb", ex):
		_failed.append("brute.glb is used by brute_visual.gd and must not be excluded")
	if "art/enemies/herald/herald.glb" in ex:
		_failed.append("herald.glb is used by herald_visual.gd and must not be excluded")


## Godot matches each pattern against the res:// path and the path without it; `*` crosses folders.
func _is_excluded(res_path: String, patterns: PackedStringArray) -> bool:
	for p: String in patterns:
		if res_path.match(p) or res_path.trim_prefix("res://").match(p):
			return true
	return false


func test_web_build_drops_viewer_scripts_and_stray_proofs() -> void:
	var ex: PackedStringArray = _web_exclude()
	for sample: String in ["res://art/enemies/herald/herald_viewer.gd", "res://art/enemies/brute/brute_broken_proof.tscn",
			"res://art/enemies/jackal_pouncer/jackal_claw_proof.tscn", "res://levels/test/test_arena.tscn"]:
		if not _is_excluded(sample, ex):
			_failed.append("%s should be excluded from the web build" % sample)


func test_web_filter_keeps_menu_scenes() -> void:
	var ex: PackedStringArray = _web_exclude()
	var seen: Dictionary = {}
	var queue: Array[String] = ["res://ui/menu/main_menu.tscn"]
	var re := RegEx.create_from_string("\\[ext_resource [^\\]]*path=\"(res://[^\"]+)\"")
	while not queue.is_empty():
		var path: String = queue.pop_back()
		if seen.has(path):
			continue
		seen[path] = true
		if _is_excluded(path, ex):
			_failed.append("%s is reachable from the main menu but the web filter excludes it" % path)
		if path.get_extension() != "tscn" and path.get_extension() != "tres":
			continue
		for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(path)):
			queue.append(m.get_string(1))
	if seen.size() < 2:
		_failed.append("walk from the main menu found nothing")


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
