@tool
class_name CompositorComicGrain
extends CompositorEffect
## Subtle tactile comic-book paper grain pass (<= 3% amplitude per kb/art-bible.md).
## Runs at EFFECT_CALLBACK_TYPE_POST_TRANSPARENT. Disabled in Low quality preset.

const SHADER_PATH := "res://shaders/comic/compositor_comic_grain.glsl"

@export var grain_enabled: bool = true
@export_range(0.0, 0.03, 0.001) var grain_amplitude: float = 0.018
@export_range(1.0, 6.0, 0.5) var grain_cell_px: float = 1.5
@export_range(480.0, 2160.0, 1.0) var reference_height: float = 1080.0
@export_range(0.0, 1.0, 0.05) var warm_tint_strength: float = 0.0

var _rd: RenderingDevice = null
var _init_attempted: bool = false
var _shader: RID = RID()
var _pipeline: RID = RID()


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true


## A dying resource can no longer call its own script methods, so the RIDs are freed right here (#1822).
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _rd == null:
		return
	# pipeline before shader: freeing the shader first would take the pipeline with it
	if _pipeline.is_valid():
		_rd.free_rid(_pipeline)
	if _shader.is_valid():
		_rd.free_rid(_shader)


func _initialize_compute() -> void:
	_init_attempted = true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return

	var source_text: String = FileAccess.get_file_as_string(SHADER_PATH)
	if source_text.is_empty():
		push_error("CompositorComicGrain: failed to read %s" % SHADER_PATH)
		return

	var shader_source: RDShaderSource = RDShaderSource.new()
	shader_source.source_compute = source_text.replace("#[compute]\n", "").replace("#[compute]\r\n", "")
	var spirv: RDShaderSPIRV = _rd.shader_compile_spirv_from_source(shader_source)
	if spirv == null or not spirv.compile_error_compute.is_empty():
		push_error("CompositorComicGrain: SPIR-V error: %s" % (spirv.compile_error_compute if spirv else "null"))
		return

	_shader = _rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():
		return

	_pipeline = _rd.compute_pipeline_create(_shader)


func _render_callback(p_effect_callback_type: int, p_render_data: RenderData) -> void:
	if not grain_enabled or grain_amplitude <= 0.0001:
		return
	if p_effect_callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT:
		return
	if not _init_attempted:
		_initialize_compute()
	if _rd == null or not _pipeline.is_valid():
		return

	var render_scene_buffers: RenderSceneBuffersRD = p_render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if render_scene_buffers == null:
		return

	var size: Vector2i = render_scene_buffers.get_internal_size()
	if size.x <= 0 or size.y <= 0:
		return

	var x_groups: int = int((size.x - 1) / 8) + 1
	var y_groups: int = int((size.y - 1) / 8) + 1

	var push_const: PackedFloat32Array = PackedFloat32Array([
		float(size.x),
		float(size.y),
		grain_amplitude,
		grain_cell_px,
		reference_height,
		warm_tint_strength,
		1.0 if grain_enabled else 0.0,
		0.0,
	])
	var push_bytes: PackedByteArray = push_const.to_byte_array()

	var view_count: int = render_scene_buffers.get_view_count()
	for view: int in range(view_count):
		var color_image: RID = render_scene_buffers.get_color_layer(view)
		if not color_image.is_valid():
			continue

		var u_color: RDUniform = RDUniform.new()
		u_color.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u_color.binding = 0
		u_color.add_id(color_image)

		var uniform_set: RID = UniformSetCacheRD.get_cache(_shader, 0, [u_color])
		if not uniform_set.is_valid():
			continue

		var compute_list: int = _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(compute_list, _pipeline)
		_rd.compute_list_bind_uniform_set(compute_list, uniform_set, 0)
		_rd.compute_list_set_push_constant(compute_list, push_bytes, push_bytes.size())
		_rd.compute_list_dispatch(compute_list, x_groups, y_groups, 1)
		_rd.compute_list_end()
