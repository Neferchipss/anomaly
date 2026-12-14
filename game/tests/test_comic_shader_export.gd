extends RefCounted
## The comic compute shaders must come from something an export contains (#2112): a .glsl is packed as
## its imported RDShaderFile only, so reading the source text leaves the exported game without ink and grain.

const EFFECTS: Array[String] = [
	"res://shaders/comic/compositor_comic_outline.gd",
	"res://shaders/comic/compositor_comic_grain.gd",
]

var _failed: Array[String] = []


func test_effects_do_not_read_the_glsl_source() -> void:
	for path: String in EFFECTS:
		var script: GDScript = load(path) as GDScript
		if script.source_code.contains("FileAccess"):
			_failed.append("%s still reads its shader with FileAccess, which an export cannot" % path)


func test_effects_use_the_spirv_of_the_imported_resource() -> void:
	for path: String in EFFECTS:
		var effect: CompositorEffect = (load(path) as GDScript).new()
		var shader_path: String = effect.get(&"SHADER_PATH")
		if shader_path == null or shader_path.is_empty():
			shader_path = path.replace(".gd", ".glsl")
		var imported: RDShaderFile = load(shader_path) as RDShaderFile
		if imported == null:
			_failed.append("%s is not imported as an RDShaderFile" % shader_path)
			continue
		if not effect.has_method(&"_load_spirv"):
			_failed.append("%s has no _load_spirv()" % path)
			continue
		var spirv: RDShaderSPIRV = effect.call(&"_load_spirv")
		if spirv == null or spirv.bytecode_compute.is_empty() or not spirv.compile_error_compute.is_empty():
			_failed.append("%s: no usable SPIR-V from the imported resource" % path)
		elif spirv.bytecode_compute != imported.get_spirv().bytecode_compute:
			_failed.append("%s: SPIR-V differs from the imported resource" % path)


## Needs a RenderingDevice, so headless (and CI) cannot run it; a windowed run does.
func test_effect_pipelines_build() -> void:
	if RenderingServer.get_rendering_device() == null:
		return
	for path: String in EFFECTS:
		var effect: CompositorEffect = (load(path) as GDScript).new()
		effect.call(&"_initialize_compute")
		var pipeline: RID = effect.get(&"_pipeline")
		if not pipeline.is_valid():
			_failed.append("%s: pipeline did not build" % path)
