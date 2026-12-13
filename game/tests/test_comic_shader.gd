extends RefCounted

const OutlineEffectScript := preload("res://shaders/comic/compositor_comic_outline.gd")
const GrainEffectScript := preload("res://shaders/comic/compositor_comic_grain.gd")
const ComicTestScript := preload("res://shaders/test/comic_test.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_comic_shader_exposes_all_visible_parameters() -> void:
	var shader: Shader = load("res://shaders/comic/spatial_comic_surface.gdshader") as Shader
	if shader == null:
		fail("failed to load spatial_comic_surface.gdshader")
		return

	var expected_uniforms: Array[String] = [
		"albedo_color",
		"band_lit_threshold",
		"band_mid_threshold",
		"band_feather",
		"band_lit_brightness",
		"band_mid_brightness",
		"band_shadow_brightness",
		"shadow_tint",
		"shadow_tint_strength",
		"specular_threshold",
		"specular_strength",
		"halftone_enabled",
		"halftone_cell_px_1080p",
		"halftone_angle_deg",
		"halftone_min_radius",
		"halftone_max_radius",
		"halftone_dot_darkness",
		"halftone_dot_color",
		"halftone_fade_start_m",
		"halftone_fade_end_m",
		"emissive_enabled",
		"emissive_color",
		"emissive_energy",
	]
	var shader_code: String = shader.code
	var uniform_list: Array = shader.get_shader_uniform_list()
	var runtime_names: Dictionary = {}
	for info: Variant in uniform_list:
		if info is Dictionary:
			runtime_names[str((info as Dictionary).get("name", ""))] = true

	var re: RegEx = RegEx.new()
	for u_name: String in expected_uniforms:
		re.compile("uniform\\s+[A-Za-z0-9_]+\\s+%s\\b" % u_name)
		if re.search(shader_code) == null:
			fail("spatial_comic_surface.gdshader missing uniform declaration '%s'" % u_name)
		if not runtime_names.is_empty() and not runtime_names.has(u_name):
			fail("spatial_comic_surface.gdshader runtime uniform list missing '%s'" % u_name)

	for glsl_path: String in [
		"res://shaders/comic/compositor_comic_outline.glsl",
		"res://shaders/comic/compositor_comic_grain.glsl",
	]:
		var src: String = FileAccess.get_file_as_string(glsl_path)
		if not src.contains("#[compute]"):
			fail("%s missing #[compute] header" % glsl_path)


func test_comic_compositor_has_outline_and_grain_effects() -> void:
	var comp: Compositor = load("res://shaders/comic/comic_compositor.tres") as Compositor
	if comp == null:
		fail("failed to load comic_compositor.tres")
		return

	var found_outline: bool = false
	var found_grain: bool = false
	for fx: CompositorEffect in comp.compositor_effects:
		if is_instance_of(fx, OutlineEffectScript):
			found_outline = true
			if fx.effect_callback_type != CompositorEffect.EFFECT_CALLBACK_TYPE_POST_OPAQUE:
				fail("outline callback type must be POST_OPAQUE, got %d" % fx.effect_callback_type)
			if not fx.needs_normal_roughness:
				fail("outline must set needs_normal_roughness = true")
			var outer_w: float = float(fx.get(&"outer_width_px"))
			var inner_w: float = float(fx.get(&"inner_width_px"))
			var ink_val: Variant = fx.get(&"ink_color")
			var ink_col: Color = ink_val if ink_val is Color else Color.BLACK
			if not is_equal_approx(outer_w, 2.5):
				fail("expected outer_width_px 2.5, got %s" % outer_w)
			if not is_equal_approx(inner_w, 1.25):
				fail("expected inner_width_px 1.25, got %s" % inner_w)
			if ink_col.to_html(false) != "141012":
				fail("expected ink_color #141012, got #%s" % ink_col.to_html(false))
		elif is_instance_of(fx, GrainEffectScript):
			found_grain = true
			var amp: float = float(fx.get(&"grain_amplitude"))
			if amp > 0.03:
				fail("paper grain amplitude %s exceeds 3%% art-bible cap" % amp)

	if not found_outline:
		fail("comic_compositor.tres missing CompositorComicOutline")
	if not found_grain:
		fail("comic_compositor.tres missing CompositorComicGrain")


func test_comic_test_scene_structure_outskirts_env_and_modes() -> void:
	var packed: PackedScene = load("res://shaders/test/comic_test.tscn") as PackedScene
	if packed == null:
		fail("failed to load res://shaders/test/comic_test.tscn")
		return

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var scene: Node = packed.instantiate()
	tree.root.add_child(scene)
	await tree.process_frame

	if not is_instance_of(scene, ComicTestScript):
		fail("comic_test.tscn root must use comic_test.gd")
		tree.root.remove_child(scene)
		scene.free()
		return

	var world_env: WorldEnvironment = scene.get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	if world_env == null or world_env.environment == null:
		fail("comic_test.tscn missing WorldEnvironment or Environment")
	else:
		var env: Environment = world_env.environment
		if not env.fog_enabled or env.fog_mode != Environment.FOG_MODE_DEPTH:
			fail("expected flat depth fog enabled")
		if not is_equal_approx(env.fog_depth_begin, 40.0) or not is_equal_approx(env.fog_depth_end, 180.0):
			fail("expected fog depth 40..180 m, got %s..%s" % [env.fog_depth_begin, env.fog_depth_end])
		if env.glow_hdr_threshold < 1.2:
			fail("expected glow_hdr_threshold >= 1.2, got %s" % env.glow_hdr_threshold)

	if scene.get_node_or_null(^"GeneratedStage/CharacterStandIn") == null:
		fail("comic_test.tscn missing CharacterStandIn")
	if scene.get_node_or_null(^"GeneratedStage/BandHalftoneSphere") == null:
		fail("comic_test.tscn missing BandHalftoneSphere")
	var mats: Array = scene.call(&"get_comic_materials")
	if mats.is_empty():
		fail("comic_test.tscn built zero comic ShaderMaterials")

	# Verify mode switching (HIGH -> LOW -> OFF -> HIGH) without errors
	scene.call(&"apply_comic_mode", ComicTestScript.ComicMode.LOW)
	var outline_fx: CompositorEffect = scene.call(&"get_outline_effect")
	if outline_fx == null or int(outline_fx.get(&"quality_preset")) != int(OutlineEffectScript.QualityPreset.LOW_ROBERTS_CROSS):
		fail("LOW mode did not switch outline to LOW_ROBERTS_CROSS")

	scene.call(&"apply_comic_mode", ComicTestScript.ComicMode.OFF)
	if world_env != null and world_env.compositor != null:
		fail("OFF mode did not disable compositor")

	scene.call(&"apply_comic_mode", ComicTestScript.ComicMode.HIGH)
	if world_env != null and world_env.compositor == null:
		fail("HIGH mode did not re-enable compositor")

	tree.root.remove_child(scene)
	scene.free()


## #2009: bodies must read against a shadowed wall, and the world must not change.
func test_enemies_wear_the_character_look_and_the_world_does_not() -> void:
	var shader: Shader = load("res://shaders/comic/spatial_comic_surface.gdshader") as Shader
	if not shader.code.contains("uniform float edge_light : hint_range(0.0, 2.0, 0.01) = 0.0;"):
		fail("the edge light must be off unless CharacterLook turns it on")
	for id: String in ["jackal_claw", "jackal_pouncer", "scrap_kite", "brute", "herald"]:
		var enemy: Node = (load("res://enemies/%s/%s.tscn" % [id, id]) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(enemy)
		var seen: int = 0
		for n: Node in enemy.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			for i: int in mi.get_surface_override_material_count():
				var mat := mi.get_active_material(i) as ShaderMaterial
				if mat == null or mat.shader != shader:
					continue
				seen += 1
				if mat.get_shader_parameter(&"halftone_enabled") != false or mat.get_shader_parameter(&"edge_light") == null:
					fail("%s: %s does not wear CharacterLook" % [id, mi.name])
		if seen == 0:
			fail("%s: no comic-shaded mesh found" % id)
		enemy.free()
