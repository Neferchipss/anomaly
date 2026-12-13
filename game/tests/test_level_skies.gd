extends RefCounted
## Painted skies (#2016): one panorama per level. No shipping level scene keeps a ProceduralSkyMaterial,
## every environment points at its level's sky, ambient light stays a flat colour with today's values, the
## sky turns so the painted sun (middle of the picture) stands where the level's sun does, and the closing
## dawn replaces the night when the Heart dies.

const SKY_DIR := "res://levels/sky/"

## Sky name -> the stand-alone scenes that wear it.
const SCENES: Dictionary = {
	"l1": ["level1/l1_onboarding", "level1/l1_a1_dry_cistern", "level1/l1_a2_windmill_basin",
		"level1/l1_c1a_sunlit_ridge", "level1/l1_c1b_siphon_culvert", "level2/l2_c2a_riggers_gap",
		"level2/l2_a1_crusher_pit", "m2/m2_arena"],
	"l2": ["level2/l2_a2_hanging_derrick", "level2/l2_c2b_cable_catwalk", "level3/l3_a1_slanted_bazaar",
		"level3/l3_a2_overpass_plaza", "level3/l3_c3a_shanty_overpass", "level3/l3_c3b_blast_breach"],
	"l3": ["level4/l4_a1_checkpoint_rampart", "level4/l4_a2_killing_yard", "level4/l4_c4a_perimeter_trench",
		"level4/l4_c4b_armory_gallery"],
	"boss": ["level5/l5_boss_heart", "level5/l5_c5a_breach_intake", "level5/l5_c5b_spine_catwalk"],
}

## The levels the menu plays: scene, sky, and the ambient colour and energy they had before the skies.
const PLAYED: Array = [
	["level1/level_1", "l1", Color(0.86, 0.76, 0.66), 0.58],
	["level2/level_2", "l2", Color(0.78, 0.68, 0.6), 0.5],
	["level3/level_3", "l3", Color(0.8, 0.8, 0.82), 0.6],
	["boss/boss_stage", "boss", Color(0.7, 0.45, 0.42), 0.55],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_shipping_level_has_a_procedural_sky() -> void:
	for path: String in _level_scenes("res://levels"):
		if FileAccess.get_file_as_string(path).contains("ProceduralSkyMaterial"):
			fail("%s still has a ProceduralSkyMaterial" % path)


func test_five_skies_are_compressed_mipmapped_panoramas() -> void:
	for sky_name: String in ["l1", "l2", "l3", "boss", "dawn"]:
		var sky := load(SKY_DIR + "sky_%s.tres" % sky_name) as Sky
		if sky == null:
			fail("sky_%s.tres is not a Sky" % sky_name)
			continue
		var material := sky.sky_material as ShaderMaterial
		var picture := material.get_shader_parameter("panorama") as Texture2D if material != null else null
		if picture == null or picture.resource_path != SKY_DIR + "sky_%s.webp" % sky_name:
			fail("sky_%s.tres does not show sky_%s.webp" % [sky_name, sky_name])
			continue
		if picture.get_width() != picture.get_height() * 2:
			fail("sky_%s.webp is %dx%d, not a 2:1 panorama" % [sky_name, picture.get_width(), picture.get_height()])
		var settings: String = FileAccess.get_file_as_string(picture.resource_path + ".import")
		if not settings.contains("compress/mode=2") or not settings.contains("mipmaps/generate=true"):
			fail("sky_%s.webp is not VRAM-compressed with mipmaps" % sky_name)


func test_each_scene_environment_points_at_its_sky() -> void:
	for sky_name: String in SCENES:
		for scene_name: String in SCENES[sky_name]:
			var scene: Node = (load("res://levels/%s.tscn" % scene_name) as PackedScene).instantiate()
			var worlds: Array = scene.find_children("*", "WorldEnvironment", true, false)
			if worlds.is_empty():
				fail("%s has no WorldEnvironment" % scene_name)
			else:
				_check(scene_name, (worlds[0] as WorldEnvironment).environment, sky_name)
			scene.free()


func test_played_levels_show_their_sky_with_unchanged_ambient_and_a_matching_sun() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for entry: Array in PLAYED:
		var scene: Node = (load("res://levels/%s.tscn" % entry[0]) as PackedScene).instantiate()
		tree.root.add_child(scene)
		await tree.process_frame
		await tree.process_frame
		var worlds: Array = scene.find_children("*", "WorldEnvironment", true, false)
		if worlds.size() != 1:
			fail("%s: expected one WorldEnvironment, got %d" % [entry[0], worlds.size()])
		else:
			var environment: Environment = (worlds[0] as WorldEnvironment).environment
			_check(entry[0], environment, entry[1])
			if not environment.ambient_light_color.is_equal_approx(entry[2]) \
					or not is_equal_approx(environment.ambient_light_energy, entry[3]):
				fail("%s: ambient light changed" % entry[0])
			if entry[1] != "boss":
				_check_sun(entry[0], scene, environment)
		scene.queue_free()
		await tree.process_frame


func test_the_boss_night_turns_to_dawn_when_the_heart_dies() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load("res://levels/boss/boss_stage.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	var dawn: Node = scene.get_node_or_null(^"ClosingDawn")
	if dawn == null:
		fail("boss_stage has no ClosingDawn")
	else:
		var events: Node = tree.root.get_node(^"Events")
		if not events.is_connected(&"boss_defeated", Callable(dawn, &"_on_boss_defeated")):
			fail("ClosingDawn does not listen for boss_defeated")
		var world := scene.get_node(^"BossHall/WorldEnvironment") as WorldEnvironment
		var night: Environment = world.environment
		# The handler itself: the real signal would also end the run and save progress.
		dawn.call(&"_on_boss_defeated")
		if world.environment.sky.resource_path != SKY_DIR + "sky_dawn.tres":
			fail("the sky did not turn to dawn")
		if night.sky.resource_path != SKY_DIR + "sky_boss.tres":
			fail("the hall's own night environment was overwritten")
		if world.environment.ambient_light_color != night.ambient_light_color:
			fail("dawn changed the ambient light")
	scene.queue_free()
	await tree.process_frame


func _check(label: String, environment: Environment, sky_name: String) -> void:
	var path: String = SKY_DIR + "sky_%s.tres" % sky_name
	if environment.sky == null or environment.sky.resource_path != path:
		fail("%s: sky is not %s" % [label, path])
		return
	if environment.background_mode != Environment.BG_SKY:
		fail("%s: the sky is not the background" % label)
	if environment.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
		fail("%s: ambient light source is not a colour" % label)
	if environment.fog_enabled and not is_zero_approx(environment.fog_sky_affect):
		fail("%s: fog paints over the sky" % label)
	var yaw: float = (environment.sky.sky_material as ShaderMaterial).get_shader_parameter("reflection_yaw")
	if absf(yaw - environment.sky_rotation.y) > 0.001:
		fail("%s: sky_rotation %f but the sky's reflection_yaw %f" % [label, environment.sky_rotation.y, yaw])


## The painted sun is in the middle of the picture, which unrotated faces +Z.
func _check_sun(label: String, scene: Node, environment: Environment) -> void:
	for sun: Node in scene.find_children("*", "DirectionalLight3D", true, false):
		var light := sun as DirectionalLight3D
		if light.visible and light.light_energy > 0.0:
			var toward: Vector3 = light.global_basis.z
			var azimuth: float = atan2(toward.x, toward.z)
			if absf(angle_difference(azimuth, environment.sky_rotation.y)) > deg_to_rad(2.0):
				fail("%s: sun azimuth %f, sky turned %f" % [label, rad_to_deg(azimuth),
						rad_to_deg(environment.sky_rotation.y)])
			return
	fail("%s: no sun" % label)


func _level_scenes(dir: String) -> Array[String]:
	var found: Array[String] = []
	for sub: String in DirAccess.get_directories_at(dir):
		if sub not in ["blockout", "proof", "test"]:
			found.append_array(_level_scenes(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn") and not file.ends_with("_proof.tscn"):
			found.append(dir.path_join(file))
	return found
