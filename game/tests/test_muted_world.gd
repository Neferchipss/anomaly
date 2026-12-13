extends SceneTree
## #2015: all 15 world shaders carry shadow option A and the two muted-world controls; the shader enemies wear and
## the hazard chevrons stay full colour, and CharacterLook never turns the controls down.
## godot --headless --path game -s res://tests/test_muted_world.gd

const SHADOW_LINE := "vec3 shadow_direct = shadow_tint * mix(vec3(1.0), ALBEDO, 0.85) * shadow_tint_strength * 0.95;"

const MUTED := [
	"res://art/env/kit_base08/b08_trim.gdshader",
	"res://art/env/kit_palette.gdshader",
	"res://art/env/level1/cistern_surface.gdshader",
	"res://art/env/level1/windmill_surface.gdshader",
	"res://art/env/level2/crusher_surface.gdshader",
	"res://art/env/level2/derrick_surface.gdshader",
	"res://art/env/level3/bazaar_surface.gdshader",
	"res://art/env/level4/l4_b08_detail.gdshader",
	"res://art/env/level4/l4_comic_detail.gdshader",
	"res://art/env/level5/l5_hall.gdshader",
	"res://art/env/level5/l5_trim.gdshader",
	"res://art/env/level5/wreck_surface.gdshader",
	"res://levels/props/spatial_prop_painted_metal.gdshader",
]
const FULL_COLOUR := [
	"res://shaders/comic/spatial_comic_surface.gdshader",
	"res://levels/props/spatial_prop_hazard_chevron.gdshader",
]

var _failures: int = 0


func _init() -> void:
	for path: String in MUTED:
		_check(path, "0.82", "0.92")
	for path: String in FULL_COLOUR:
		_check(path, "1.0", "1.0")

	# Where shadow_tint is a near-white multiplier, the shared line is scaled down so shadows do not lift.
	for path: String in ["res://art/env/level5/l5_hall.gdshader",
			"res://levels/props/spatial_prop_painted_metal.gdshader"]:
		_expect((load(path) as Shader).code.contains("shadow_direct *= shadow_fill;"), "%s scales its floor" % path)

	var look: String =FileAccess.get_file_as_string("res://enemies/base/character_look.gd")
	_expect(not look.is_empty() and not look.contains("world_saturation") and not look.contains("world_value"),
			"CharacterLook leaves the muted-world controls alone")

	print("test_muted_world: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(path: String, saturation: String, value: String) -> void:
	var shader := load(path) as Shader
	var code: String = shader.code
	_expect(code.contains(SHADOW_LINE), "%s has the shadow line" % path)
	_expect(code.contains("ALBEDO = world_mute(ALBEDO);"), "%s mutes its final albedo" % path)
	var full: bool = saturation == "1.0"
	_expect(code.contains("#define WORLD_SATURATION_DEFAULT 1.0") == full
			and code.contains("#define WORLD_VALUE_DEFAULT 1.0") == full,
			"%s defaults are %s / %s" % [path, saturation, value])
	# The controls are real uniforms of the compiled shader, so a material can set them.
	var names: Array = shader.get_shader_uniform_list().map(func(u: Dictionary) -> String: return u.name)
	_expect(names.has("world_saturation") and names.has("world_value"), "%s exposes both controls" % path)
	var inc: String = FileAccess.get_file_as_string("res://shaders/comic/world_mute.gdshaderinc")
	_expect(inc.contains("#define WORLD_SATURATION_DEFAULT 0.82") and inc.contains("#define WORLD_VALUE_DEFAULT 0.92"),
			"shared include defaults 0.82 / 0.92")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", what)
