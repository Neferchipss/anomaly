@tool
class_name ComicTestScene
extends Node3D
## Test arena for the FMF2-style comic shading pipeline under Zone 1 (Abandoned Outskirts) light.
## Builds beveled primitives, a 2 m Jackal-inspired character stand-in, sunlit dark-albedo check,
## cluttered mid-ground scrap, multi-light alcove, reserved emissive beacons, and distant wreck
## silhouettes so 5 m, 20 m, grazing-angle, and off/on comparisons can be verified directly.

enum ComicMode {
	OFF = 0,
	LOW = 1,
	HIGH = 2,
}

const COMIC_SHADER_PATH := "res://shaders/comic/spatial_comic_surface.gdshader"
const COMPOSITOR_PATH := "res://shaders/comic/comic_compositor.tres"
const OutlineEffectScript := preload("res://shaders/comic/compositor_comic_outline.gd")
const GrainEffectScript := preload("res://shaders/comic/compositor_comic_grain.gd")

# Zone 1 Abandoned Outskirts palette (kb/art-bible.md)
const COL_SAND := Color(0.756863, 0.67451, 0.568627, 1.0) # #c1ac91
const COL_TAN := Color(0.698039, 0.584314, 0.427451, 1.0) # #b2956d
const COL_SLATE_SHADOW := Color(0.313726, 0.32549, 0.345098, 1.0) # #505358
const COL_CREAM := Color(0.823529, 0.733333, 0.552941, 1.0) # #d2bb8d
const COL_RUST := Color(0.584314, 0.396078, 0.266667, 1.0) # #956544
const COL_CHARCOAL := Color(0.192157, 0.168627, 0.176471, 1.0) # #312b2d
const COL_WRECK_DARK := Color(0.156863, 0.0941176, 0.0980392, 1.0) # #281819
const COL_INK := Color(0.0784314, 0.0627451, 0.0705882, 1.0) # #141012
const COL_HAZE := Color(0.435294, 0.45098, 0.462745, 1.0) # #6f7376

# Jackal Claw stand-in colours (kb/art-bible.md)
const COL_JACKAL_MAGENTA := Color(0.760784, 0.227451, 0.431373, 1.0) # #c23a6e
const COL_JACKAL_TEAL := Color(0.247059, 0.560784, 0.541176, 1.0) # #3f8f8a

# Reserved gameplay colours (kb/art-bible.md)
const COL_RES_AMBER := Color(1.0, 0.698039, 0.121569, 1.0) # #ffb21f
const COL_RES_CYAN := Color(0.211765, 0.941176, 1.0, 1.0) # #36f0ff
const COL_RES_RED := Color(1.0, 0.176471, 0.227451, 1.0) # #ff2d3a
const COL_RES_GREEN := Color(0.615686, 1.0, 0.290196, 1.0) # #9dff4a

@export var comic_mode: ComicMode = ComicMode.HIGH:
	get:
		return _comic_mode
	set(value):
		_comic_mode = value
		if is_inside_tree():
			apply_comic_mode(value)

@onready var _world_env: WorldEnvironment = $WorldEnvironment

var _comic_mode: ComicMode = ComicMode.HIGH

var _comic_shader: Shader = null
var _stage_root: Node3D = null
var _comic_materials: Array[ShaderMaterial] = []
var _mesh_pairs: Array[Dictionary] = [] # { mesh: MeshInstance3D, comic: Material, pbr: Material }
var _compositor: Compositor = null


func _ready() -> void:
	_comic_shader = load(COMIC_SHADER_PATH) as Shader
	if _world_env != null and _world_env.compositor != null:
		_compositor = _world_env.compositor
	else:
		_compositor = load(COMPOSITOR_PATH) as Compositor
		if _world_env != null:
			_world_env.compositor = _compositor

	_build_stage()
	apply_comic_mode(comic_mode)


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_1:
			apply_comic_mode(ComicMode.HIGH)
		elif key_ev.keycode == KEY_2:
			apply_comic_mode(ComicMode.LOW)
		elif key_ev.keycode == KEY_3:
			apply_comic_mode(ComicMode.OFF)
		elif key_ev.keycode == KEY_T and _world_env != null and _world_env.environment != null:
			var env: Environment = _world_env.environment
			env.tonemap_mode = Environment.TONE_MAPPER_AGX if env.tonemap_mode == Environment.TONE_MAPPER_LINEAR else Environment.TONE_MAPPER_LINEAR


func apply_comic_mode(mode: ComicMode) -> void:
	_comic_mode = mode
	var use_comic_mat: bool = (mode != ComicMode.OFF)
	var use_halftone: bool = (mode == ComicMode.HIGH)

	for pair: Dictionary in _mesh_pairs:
		var mi: MeshInstance3D = pair["mesh"] as MeshInstance3D
		if is_instance_valid(mi):
			mi.material_override = pair["comic"] if use_comic_mat else pair["pbr"]

	for mat: ShaderMaterial in _comic_materials:
		if is_instance_valid(mat):
			mat.set_shader_parameter(&"halftone_enabled", use_halftone)

	if _world_env != null:
		if mode == ComicMode.OFF:
			_world_env.compositor = null
		else:
			_world_env.compositor = _compositor
			if _compositor != null:
				for fx: CompositorEffect in _compositor.compositor_effects:
					if is_instance_of(fx, OutlineEffectScript):
						fx.set(&"outline_enabled", true)
						fx.set(&"quality_preset", OutlineEffectScript.QualityPreset.HIGH_SOBEL if mode == ComicMode.HIGH else OutlineEffectScript.QualityPreset.LOW_ROBERTS_CROSS)
					elif is_instance_of(fx, GrainEffectScript):
						fx.set(&"grain_enabled", mode == ComicMode.HIGH)


func get_comic_materials() -> Array[ShaderMaterial]:
	return _comic_materials


func get_outline_effect() -> CompositorEffect:
	if _compositor == null:
		return null
	for fx: CompositorEffect in _compositor.compositor_effects:
		if is_instance_of(fx, OutlineEffectScript):
			return fx
	return null


func get_grain_effect() -> CompositorEffect:
	if _compositor == null:
		return null
	for fx: CompositorEffect in _compositor.compositor_effects:
		if is_instance_of(fx, GrainEffectScript):
			return fx
	return null


func set_tonemap_linear(use_linear: bool) -> void:
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.tonemap_mode = (
			Environment.TONE_MAPPER_LINEAR if use_linear else Environment.TONE_MAPPER_AGX
		)


func _build_stage() -> void:
	var existing: Node = get_node_or_null(^"GeneratedStage")
	if existing != null:
		remove_child(existing)
		existing.free()

	_comic_materials.clear()
	_mesh_pairs.clear()

	_stage_root = Node3D.new()
	_stage_root.name = "GeneratedStage"
	add_child(_stage_root)

	# Shared materials (all parameters explicitly configured from art bible swatches)
	var mat_floor := _make_mat_pair(COL_SAND, 0.92, 0.08)
	var mat_sphere := _make_mat_pair(COL_CREAM, 0.72, 0.65)
	var mat_tan := _make_mat_pair(COL_TAN, 0.85, 0.25)
	var mat_rust := _make_mat_pair(COL_RUST, 0.78, 0.40)
	var mat_charcoal := _make_mat_pair(COL_CHARCOAL, 0.80, 0.35)
	var mat_wreck := _make_mat_pair(COL_WRECK_DARK, 0.85, 0.20)
	var mat_jackal_armor := _make_mat_pair(COL_JACKAL_MAGENTA, 0.65, 0.55)
	var mat_jackal_teal := _make_mat_pair(COL_JACKAL_TEAL, 0.70, 0.50)

	var mat_em_amber := _make_mat_pair(COL_RES_AMBER, 0.4, 0.0, true, COL_RES_AMBER, 1.32)
	var mat_em_cyan := _make_mat_pair(COL_RES_CYAN, 0.4, 0.0, true, COL_RES_CYAN, 1.32)
	var mat_em_red := _make_mat_pair(COL_RES_RED, 0.4, 0.0, true, COL_RES_RED, 1.32)
	var mat_em_green := _make_mat_pair(COL_RES_GREEN, 0.4, 0.0, true, COL_RES_GREEN, 1.32)

	# 1. Vast Outskirts sand floor (tests grazing-angle bias & 40-180 m flat fog past horizon)
	var floor_mesh: PlaneMesh = PlaneMesh.new()
	floor_mesh.size = Vector2(460.0, 460.0)
	_add_mesh("OutskirtsFloor", floor_mesh, Vector3(0.0, 0.0, -120.0), Vector3.ZERO, mat_floor)

	# 2. Hero primitives around z = 0 (visible in both 5 m and 20 m shots)
	var sphere_mesh: SphereMesh = SphereMesh.new()
	sphere_mesh.radius = 0.92
	sphere_mesh.height = 1.84
	sphere_mesh.radial_segments = 48
	sphere_mesh.rings = 24
	_add_mesh("BandHalftoneSphere", sphere_mesh, Vector3(-2.1, 0.92, 0.15), Vector3.ZERO, mat_sphere)

	# Sunlit dark charcoal cylinder in direct sunlight (proves shadow-only halftone)
	var dark_cyl: CylinderMesh = CylinderMesh.new()
	dark_cyl.top_radius = 0.42
	dark_cyl.bottom_radius = 0.46
	dark_cyl.height = 1.15
	dark_cyl.radial_segments = 32
	_add_mesh("SunlitCharcoalCylinder", dark_cyl, Vector3(-1.35, 0.575, 1.45), Vector3.ZERO, mat_charcoal)

	# Stepped beveled scrap monolith (proves outer 2.5 px vs inner 1.25 px creases)
	_build_stepped_monolith(Vector3(2.15, 0.0, -0.15), mat_tan, mat_rust, mat_charcoal)

	# Tall scrap pillar casting a crisp shadow across the sand floor
	var pillar_mesh: BoxMesh = BoxMesh.new()
	pillar_mesh.size = Vector3(0.75, 4.2, 0.75)
	_add_mesh("ShadowCasterPillar", pillar_mesh, Vector3(-3.5, 2.1, -1.6), Vector3(0.0, 18.0, -3.0), mat_tan)

	# 3. Character-sized stand-in (~2.0 m tall, Jackal Claw palette & asymmetrical stance)
	_build_character_standin(Vector3(0.0, 0.0, 0.0), mat_jackal_armor, mat_jackal_teal, mat_tan, mat_charcoal, mat_em_amber)

	# 4. Mid-ground cluttered scrap backdrop (z = -5..-16) for 20 m silhouette & inner-crease fade check
	_build_scrap_backdrop(mat_tan, mat_rust, mat_charcoal)

	# 5. Shadowed multi-light alcove + 4 reserved emissive beacons
	_build_multilight_and_emissives(mat_tan, mat_charcoal, mat_em_amber, mat_em_cyan, mat_em_red, mat_em_green)

	# 6. Distant spider-machine landmark & towers (45..140 m) for flat depth fog & outline fade
	_build_distant_landmarks(mat_wreck, mat_rust, mat_charcoal)


func _build_stepped_monolith(origin: Vector3, mat_tan: Dictionary, mat_rust: Dictionary, mat_dark: Dictionary) -> void:
	var root: Node3D = Node3D.new()
	root.name = "BeveledMonolith"
	root.position = origin
	_stage_root.add_child(root)

	var base_box: BoxMesh = BoxMesh.new()
	base_box.size = Vector3(1.5, 1.05, 1.35)
	_add_mesh("BaseBlock", base_box, Vector3(0.0, 0.525, 0.0), Vector3(0.0, -18.0, 0.0), mat_tan, root)

	var mid_box: BoxMesh = BoxMesh.new()
	mid_box.size = Vector3(1.1, 0.72, 0.95)
	_add_mesh("MidBlock", mid_box, Vector3(-0.08, 1.41, -0.05), Vector3(0.0, -18.0, 0.0), mat_rust, root)

	var cap_box: BoxMesh = BoxMesh.new()
	cap_box.size = Vector3(0.72, 0.34, 0.65)
	_add_mesh("TopCap", cap_box, Vector3(0.08, 1.94, 0.04), Vector3(0.0, -8.0, 0.0), mat_dark, root)

	# Angled scrap rib (tests crisp interior normal creases & bevel lines)
	var rib_box: BoxMesh = BoxMesh.new()
	rib_box.size = Vector3(0.24, 1.55, 0.24)
	_add_mesh("ScrapRib", rib_box, Vector3(0.58, 0.76, 0.42), Vector3(12.0, -18.0, -14.0), mat_rust, root)

	var drum: CylinderMesh = CylinderMesh.new()
	drum.top_radius = 0.28
	drum.bottom_radius = 0.28
	drum.height = 0.9
	drum.radial_segments = 24
	_add_mesh("SidePipe", drum, Vector3(-0.68, 0.45, 0.52), Vector3(0.0, 0.0, 90.0), mat_dark, root)


func _build_character_standin(
	origin: Vector3,
	mat_armor: Dictionary,
	mat_teal: Dictionary,
	mat_tan: Dictionary,
	mat_dark: Dictionary,
	mat_weakpoint: Dictionary
) -> void:
	var root: Node3D = Node3D.new()
	root.name = "CharacterStandIn"
	root.position = origin
	_stage_root.add_child(root)

	# Wide combat stance legs (~0.92 m)
	var leg: CapsuleMesh = CapsuleMesh.new()
	leg.radius = 0.14
	leg.height = 0.92
	_add_mesh("LeftLeg", leg, Vector3(-0.24, 0.46, 0.06), Vector3(-6.0, 0.0, 7.0), mat_tan, root)
	_add_mesh("RightLeg", leg, Vector3(0.26, 0.46, -0.08), Vector3(8.0, 0.0, -7.0), mat_tan, root)

	var boot: BoxMesh = BoxMesh.new()
	boot.size = Vector3(0.26, 0.22, 0.42)
	_add_mesh("LeftBoot", boot, Vector3(-0.28, 0.11, 0.14), Vector3(0.0, 12.0, 0.0), mat_dark, root)
	_add_mesh("RightBoot", boot, Vector3(0.30, 0.11, -0.02), Vector3(0.0, -16.0, 0.0), mat_dark, root)

	# Chunky armoured torso (0.90..1.58 m)
	var pelvis: BoxMesh = BoxMesh.new()
	pelvis.size = Vector3(0.56, 0.28, 0.34)
	_add_mesh("Pelvis", pelvis, Vector3(0.0, 0.94, 0.0), Vector3(0.0, -8.0, 0.0), mat_dark, root)

	var chest: BoxMesh = BoxMesh.new()
	chest.size = Vector3(0.74, 0.56, 0.44)
	_add_mesh("ChestArmor", chest, Vector3(0.0, 1.32, 0.02), Vector3(5.0, -8.0, 0.0), mat_armor, root)

	# Asymmetrical shoulder pauldrons (chunky comic silhouette!)
	var pauldron_l: SphereMesh = SphereMesh.new()
	pauldron_l.radius = 0.25
	pauldron_l.height = 0.42
	_add_mesh("LeftPauldron", pauldron_l, Vector3(-0.48, 1.54, 0.04), Vector3(0.0, 0.0, 18.0), mat_armor, root)

	var pauldron_r: BoxMesh = BoxMesh.new()
	pauldron_r.size = Vector3(0.42, 0.32, 0.44)
	_add_mesh("RightPauldron", pauldron_r, Vector3(0.50, 1.56, -0.02), Vector3(0.0, -10.0, -14.0), mat_armor, root)

	# Head + teal jackal mask + ear/crest spikes (top ~2.05 m)
	var head: SphereMesh = SphereMesh.new()
	head.radius = 0.21
	head.height = 0.44
	_add_mesh("Head", head, Vector3(0.0, 1.80, 0.05), Vector3(0.0, -6.0, 0.0), mat_teal, root)

	var crest: PrismMesh = PrismMesh.new()
	crest.size = Vector3(0.16, 0.32, 0.30)
	_add_mesh("HeadCrest", crest, Vector3(0.0, 2.02, -0.02), Vector3(-18.0, -6.0, 0.0), mat_armor, root)

	# Arms + raised claw silhouette (reads cleanly at 20 m)
	var arm: CapsuleMesh = CapsuleMesh.new()
	arm.radius = 0.105
	arm.height = 0.66
	_add_mesh("LeftArm", arm, Vector3(-0.62, 1.24, 0.20), Vector3(-35.0, 0.0, 26.0), mat_tan, root)
	_add_mesh("RightArm", arm, Vector3(0.64, 1.44, 0.16), Vector3(-52.0, 0.0, -34.0), mat_tan, root)

	var claw: PrismMesh = PrismMesh.new()
	claw.size = Vector3(0.24, 0.44, 0.24)
	_add_mesh("LeftClaw", claw, Vector3(-0.76, 1.06, 0.42), Vector3(58.0, 18.0, 22.0), mat_teal, root)
	_add_mesh("RightClaw", claw, Vector3(0.82, 1.66, 0.34), Vector3(25.0, -22.0, -40.0), mat_teal, root)

	# Reserved amber weakpoint core on upper chest (un-halftoned, selective HDR glow)
	var wp_mesh: SphereMesh = SphereMesh.new()
	wp_mesh.radius = 0.13
	wp_mesh.height = 0.26
	_add_mesh("WeakpointCore", wp_mesh, Vector3(0.0, 1.38, 0.25), Vector3.ZERO, mat_weakpoint, root)


func _build_scrap_backdrop(mat_tan: Dictionary, mat_rust: Dictionary, mat_dark: Dictionary) -> void:
	var root: Node3D = Node3D.new()
	root.name = "ScrapBackdrop"
	_stage_root.add_child(root)

	# Waist-high cover (1.1 m) and full cover (2.2 m) per kb/art-bible.md
	var cover_low: BoxMesh = BoxMesh.new()
	cover_low.size = Vector3(2.8, 1.1, 0.65)
	_add_mesh("CoverWaistLeft", cover_low, Vector3(-4.2, 0.55, -5.5), Vector3(0.0, 14.0, 0.0), mat_tan, root)

	var cover_full: BoxMesh = BoxMesh.new()
	cover_full.size = Vector3(2.6, 2.2, 0.75)
	_add_mesh("CoverFullRight", cover_full, Vector3(4.6, 1.1, -6.2), Vector3(0.0, -22.0, 2.0), mat_rust, root)

	# Leaning shanty / scrap wall cluster behind the hero (tests 20 m figure-ground contrast)
	var wall_a: BoxMesh = BoxMesh.new()
	wall_a.size = Vector3(3.6, 3.4, 0.8)
	_add_mesh("ScrapWallLeft", wall_a, Vector3(-5.8, 1.7, -11.5), Vector3(0.0, 12.0, -4.0), mat_tan, root)

	var wall_b: BoxMesh = BoxMesh.new()
	wall_b.size = Vector3(4.2, 4.1, 0.9)
	_add_mesh("ScrapWallRight", wall_b, Vector3(6.2, 2.05, -13.0), Vector3(0.0, -16.0, 5.0), mat_rust, root)

	var girder: BoxMesh = BoxMesh.new()
	girder.size = Vector3(0.35, 6.2, 0.35)
	_add_mesh("ScrapGirder1", girder, Vector3(-4.2, 2.8, -9.8), Vector3(8.0, 0.0, 18.0), mat_dark, root)
	_add_mesh("ScrapGirder2", girder, Vector3(4.4, 3.0, -10.5), Vector3(-6.0, 10.0, -15.0), mat_dark, root)


func _build_multilight_and_emissives(
	mat_tan: Dictionary,
	mat_dark: Dictionary,
	mat_amber: Dictionary,
	mat_cyan: Dictionary,
	mat_red: Dictionary,
	mat_green: Dictionary
) -> void:
	var root: Node3D = Node3D.new()
	root.name = "MultiLightAndEmissives"
	_stage_root.add_child(root)

	# Shadowed alcove facing away from the sun (tests multi-light without shadow-tint washout)
	var wall_back: BoxMesh = BoxMesh.new()
	wall_back.size = Vector3(4.4, 2.8, 0.45)
	_add_mesh("AlcoveBackWall", wall_back, Vector3(5.6, 1.4, -3.6), Vector3(0.0, -32.0, 0.0), mat_tan, root)

	var wall_side: BoxMesh = BoxMesh.new()
	wall_side.size = Vector3(0.45, 2.8, 3.2)
	_add_mesh("AlcoveShadeWall", wall_side, Vector3(3.6, 1.4, -2.5), Vector3(0.0, -32.0, 0.0), mat_dark, root)

	var roof_slab: BoxMesh = BoxMesh.new()
	roof_slab.size = Vector3(4.6, 0.32, 3.6)
	_add_mesh("AlcoveRoof", roof_slab, Vector3(5.3, 2.88, -2.4), Vector3(0.0, -32.0, 0.0), mat_dark, root)

	var alcove_sphere: SphereMesh = SphereMesh.new()
	alcove_sphere.radius = 0.55
	alcove_sphere.height = 1.10
	_add_mesh("AlcoveShadowSphere", alcove_sphere, Vector3(5.2, 0.55, -2.2), Vector3.ZERO, mat_tan, root)

	# Two local OmniLight3Ds inside the shadowed zone
	var light_warm: OmniLight3D = OmniLight3D.new()
	light_warm.name = "LocalWarmLight"
	light_warm.position = Vector3(4.9, 1.35, -1.6)
	light_warm.light_color = Color(1.0, 0.72, 0.42, 1.0)
	light_warm.light_energy = 1.15
	light_warm.omni_range = 4.0
	light_warm.shadow_enabled = false
	root.add_child(light_warm)

	var light_cool: OmniLight3D = OmniLight3D.new()
	light_cool.name = "LocalCoolLight"
	light_cool.position = Vector3(6.5, 1.25, -2.5)
	light_cool.light_color = Color(0.55, 0.85, 1.0, 1.0)
	light_cool.light_energy = 1.05
	light_cool.omni_range = 3.8
	light_cool.shadow_enabled = false
	root.add_child(light_cool)

	# Four reserved gameplay-colour emissive beacons on low dark pedestals
	var ped_mesh: BoxMesh = BoxMesh.new()
	ped_mesh.size = Vector3(0.38, 0.34, 0.38)
	var orb_mesh: SphereMesh = SphereMesh.new()
	orb_mesh.radius = 0.17
	orb_mesh.height = 0.34

	var mats: Array[Dictionary] = [mat_amber, mat_cyan, mat_red, mat_green]
	var names: Array[String] = ["WeakpointAmber", "ParryCyan", "RageRed", "GrappleGreen"]
	for i: int in range(mats.size()):
		var x_pos: float = 2.45 + float(i) * 0.52
		var z_pos: float = 1.60 - float(i) * 0.14
		_add_mesh("Pedestal_%s" % names[i], ped_mesh, Vector3(x_pos, 0.17, z_pos), Vector3.ZERO, mat_dark, root)
		_add_mesh("Emissive_%s" % names[i], orb_mesh, Vector3(x_pos, 0.53, z_pos), Vector3.ZERO, mats[i], root)


func _build_distant_landmarks(mat_wreck: Dictionary, mat_rust: Dictionary, mat_dark: Dictionary) -> void:
	var root: Node3D = Node3D.new()
	root.name = "DistantLandmarks"
	_stage_root.add_child(root)

	# Mid-distant scrap tower at ~52 m (early fog fade)
	var tower_near: BoxMesh = BoxMesh.new()
	tower_near.size = Vector3(5.5, 16.0, 5.5)
	_add_mesh("Tower52m", tower_near, Vector3(-18.0, 8.0, -52.0), Vector3(0.0, 22.0, -3.5), mat_rust, root)

	# Colossal wrecked spider-machine silhouette at ~92 m (deep in 40..180 m flat fog)
	var hull: BoxMesh = BoxMesh.new()
	hull.size = Vector3(24.0, 14.0, 18.0)
	_add_mesh("WreckSpiderHull", hull, Vector3(4.0, 18.0, -92.0), Vector3(6.0, -14.0, -8.0), mat_wreck, root)

	var leg_mesh: BoxMesh = BoxMesh.new()
	leg_mesh.size = Vector3(3.4, 28.0, 3.4)
	_add_mesh("WreckLegL1", leg_mesh, Vector3(-11.0, 11.0, -88.0), Vector3(0.0, 0.0, 28.0), mat_wreck, root)
	_add_mesh("WreckLegL2", leg_mesh, Vector3(-17.0, 10.0, -96.0), Vector3(10.0, 0.0, 38.0), mat_wreck, root)
	_add_mesh("WreckLegR1", leg_mesh, Vector3(19.0, 12.0, -88.0), Vector3(0.0, 0.0, -26.0), mat_wreck, root)
	_add_mesh("WreckLegR2", leg_mesh, Vector3(25.0, 10.0, -96.0), Vector3(-8.0, 0.0, -36.0), mat_wreck, root)

	# Far horizon spire at ~142 m (almost merged into flat haze fog)
	var far_spire: BoxMesh = BoxMesh.new()
	far_spire.size = Vector3(10.0, 34.0, 10.0)
	_add_mesh("FarSpire142m", far_spire, Vector3(26.0, 17.0, -142.0), Vector3(0.0, -12.0, 4.0), mat_dark, root)


func _make_mat_pair(
	albedo: Color,
	roughness: float,
	spec_strength: float,
	emissive_on: bool = false,
	emissive_col: Color = Color.BLACK,
	emissive_en: float = 1.8
) -> Dictionary:
	var comic_mat: ShaderMaterial = ShaderMaterial.new()
	comic_mat.shader = _comic_shader
	comic_mat.set_shader_parameter(&"albedo_color", albedo)
	comic_mat.set_shader_parameter(&"roughness_value", roughness)
	comic_mat.set_shader_parameter(&"metallic_value", 0.0)
	comic_mat.set_shader_parameter(&"band_lit_threshold", 0.65)
	comic_mat.set_shader_parameter(&"band_mid_threshold", 0.30)
	comic_mat.set_shader_parameter(&"band_feather", 0.02)
	comic_mat.set_shader_parameter(&"band_lit_brightness", 1.0)
	comic_mat.set_shader_parameter(&"band_mid_brightness", 0.52)
	comic_mat.set_shader_parameter(&"band_shadow_brightness", 0.35)
	comic_mat.set_shader_parameter(&"shadow_tint", COL_SLATE_SHADOW)
	comic_mat.set_shader_parameter(&"shadow_tint_strength", 0.72)
	comic_mat.set_shader_parameter(&"shadow_albedo_retention", 0.45)
	comic_mat.set_shader_parameter(&"local_light_intensity", 1.0)
	comic_mat.set_shader_parameter(&"specular_threshold", 0.85)
	comic_mat.set_shader_parameter(&"specular_feather", 0.02)
	comic_mat.set_shader_parameter(&"specular_exponent", 6.0)
	comic_mat.set_shader_parameter(&"specular_strength", spec_strength)
	comic_mat.set_shader_parameter(&"specular_color", Color(1.0, 0.96, 0.88, 1.0))
	comic_mat.set_shader_parameter(&"halftone_enabled", true)
	comic_mat.set_shader_parameter(&"halftone_cell_px_1080p", 5.0)
	comic_mat.set_shader_parameter(&"halftone_reference_height", 1080.0)
	comic_mat.set_shader_parameter(&"halftone_angle_deg", 45.0)
	comic_mat.set_shader_parameter(&"halftone_min_radius", 0.14)
	comic_mat.set_shader_parameter(&"halftone_max_radius", 0.38)
	comic_mat.set_shader_parameter(&"halftone_dot_darkness", 0.52)
	comic_mat.set_shader_parameter(&"halftone_dot_color", COL_INK)
	comic_mat.set_shader_parameter(&"halftone_fade_start_m", 20.0)
	comic_mat.set_shader_parameter(&"halftone_fade_end_m", 35.0)
	comic_mat.set_shader_parameter(&"halftone_aa_scale", 1.0)
	comic_mat.set_shader_parameter(&"emissive_enabled", emissive_on)
	comic_mat.set_shader_parameter(&"emissive_color", emissive_col)
	comic_mat.set_shader_parameter(&"emissive_energy", emissive_en)
	comic_mat.set_shader_parameter(&"emissive_lighting_weight", 0.0)
	_comic_materials.append(comic_mat)

	var pbr_mat: StandardMaterial3D = StandardMaterial3D.new()
	pbr_mat.albedo_color = albedo
	pbr_mat.roughness = roughness
	pbr_mat.metallic = 0.0
	if emissive_on:
		pbr_mat.emission_enabled = true
		pbr_mat.emission = emissive_col
		pbr_mat.emission_energy_multiplier = emissive_en

	return { "comic": comic_mat, "pbr": pbr_mat }


func _add_mesh(
	node_name: String,
	mesh: Mesh,
	pos: Vector3,
	rot_deg: Vector3,
	mat_pair: Dictionary,
	parent: Node3D = null
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat_pair["comic"]
	var target_parent: Node3D = parent if parent != null else _stage_root
	target_parent.add_child(mi)
	_mesh_pairs.append({ "mesh": mi, "comic": mat_pair["comic"], "pbr": mat_pair["pbr"] })
	return mi
