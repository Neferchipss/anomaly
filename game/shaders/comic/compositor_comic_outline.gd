@tool
class_name CompositorComicOutline
extends CompositorEffect
## Screen-space two-tier Depth + Normal ink outline pass for Godot 4.6 Forward+.
## Runs at EFFECT_CALLBACK_TYPE_POST_OPAQUE before transparent VFX and pre-tonemap glow.

enum QualityPreset {
	LOW_ROBERTS_CROSS = 0,
	HIGH_SOBEL = 1,
}

const SHADER_PATH := "res://shaders/comic/compositor_comic_outline.glsl"
const PARAMS_FLOAT_COUNT := 40

@export_group("Ink & Fog")
@export var outline_enabled: bool = true
@export var ink_color: Color = Color(0.0784314, 0.0627451, 0.0705882, 1.0) # #141012
@export_range(0.0, 1.0, 0.01) var ink_opacity: float = 1.0
@export var fog_color: Color = Color(0.435294, 0.45098, 0.462745, 1.0) # #6f7376 Outskirts haze
@export_range(480.0, 2160.0, 1.0) var reference_height: float = 1080.0

@export_group("Line Width & Thresholds")
@export var quality_preset: QualityPreset = QualityPreset.HIGH_SOBEL
@export_range(0.5, 8.0, 0.25) var outer_width_px: float = 2.5
@export_range(0.5, 6.0, 0.25) var inner_width_px: float = 1.25
@export_range(0.01, 2.0, 0.01) var depth_threshold: float = 0.15
@export_range(0.05, 2.0, 0.01) var normal_threshold: float = 0.45
@export_range(0.1, 4.0, 0.05) var depth_distance_scale: float = 1.0
@export_range(0.01, 0.5, 0.01) var edge_feather: float = 0.15

@export_group("Grazing Bias & Distance Fades")
@export_range(0.0, 0.95, 0.01) var grazing_threshold: float = 0.5
@export_range(0.0, 20.0, 0.25) var grazing_boost: float = 7.0
@export_range(1.0, 100.0, 1.0) var inner_fade_start_m: float = 15.0
@export_range(2.0, 150.0, 1.0) var inner_fade_end_m: float = 35.0
@export_range(5.0, 200.0, 1.0) var fog_fade_start_m: float = 40.0
@export_range(10.0, 400.0, 1.0) var fog_fade_end_m: float = 160.0

var _rd: RenderingDevice = null
var _init_attempted: bool = false
var _shader: RID = RID()
var _pipeline: RID = RID()
var _sampler: RID = RID()
var _params_buffer: RID = RID()


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_OPAQUE
	needs_normal_roughness = true
	access_resolved_color = true
	access_resolved_depth = true


## A dying resource can no longer call its own script methods, so the RIDs are freed right here (#1822).
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _rd == null:
		return
	# pipeline before shader: freeing the shader first would take the pipeline with it
	if _pipeline.is_valid():
		_rd.free_rid(_pipeline)
	if _shader.is_valid():
		_rd.free_rid(_shader)
	if _sampler.is_valid():
		_rd.free_rid(_sampler)
	if _params_buffer.is_valid():
		_rd.free_rid(_params_buffer)


func _initialize_compute() -> void:
	_init_attempted = true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return

	var source_text: String = FileAccess.get_file_as_string(SHADER_PATH)
	if source_text.is_empty():
		push_error("CompositorComicOutline: failed to read %s" % SHADER_PATH)
		return

	var shader_source: RDShaderSource = RDShaderSource.new()
	shader_source.source_compute = source_text.replace("#[compute]\n", "").replace("#[compute]\r\n", "")
	var spirv: RDShaderSPIRV = _rd.shader_compile_spirv_from_source(shader_source)
	if spirv == null or not spirv.compile_error_compute.is_empty():
		push_error("CompositorComicOutline: SPIR-V error: %s" % (spirv.compile_error_compute if spirv else "null"))
		return

	_shader = _rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():
		push_error("CompositorComicOutline: shader_create_from_spirv failed")
		return

	_pipeline = _rd.compute_pipeline_create(_shader)

	var sampler_state: RDSamplerState = RDSamplerState.new()
	sampler_state.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	sampler_state.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	sampler_state.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	sampler_state.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = _rd.sampler_create(sampler_state)

	var init_bytes: PackedByteArray = PackedFloat32Array().to_byte_array()
	init_bytes.resize(PARAMS_FLOAT_COUNT * 4)
	_params_buffer = _rd.uniform_buffer_create(init_bytes.size(), init_bytes)


func _render_callback(p_effect_callback_type: int, p_render_data: RenderData) -> void:
	if not outline_enabled:
		return
	if p_effect_callback_type != EFFECT_CALLBACK_TYPE_POST_OPAQUE:
		return
	if not _init_attempted:
		_initialize_compute()
	if _rd == null or not _pipeline.is_valid() or not _params_buffer.is_valid():
		return

	var render_scene_buffers: RenderSceneBuffersRD = p_render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var render_scene_data: RenderSceneDataRD = p_render_data.get_render_scene_data() as RenderSceneDataRD
	if render_scene_buffers == null or render_scene_data == null:
		return

	var size: Vector2i = render_scene_buffers.get_internal_size()
	if size.x <= 0 or size.y <= 0:
		return

	if not render_scene_buffers.has_texture(&"forward_clustered", &"normal_roughness"):
		return

	var x_groups: int = int((size.x - 1) / 8) + 1
	var y_groups: int = int((size.y - 1) / 8) + 1

	var ink_lin: Color = ink_color.srgb_to_linear()
	var fog_lin: Color = fog_color.srgb_to_linear()

	var view_count: int = render_scene_buffers.get_view_count()
	for view: int in range(view_count):
		var color_image: RID = render_scene_buffers.get_color_layer(view)
		var depth_image: RID = render_scene_buffers.get_depth_layer(view)
		var normal_image: RID = render_scene_buffers.get_texture_slice(&"forward_clustered", &"normal_roughness", view, 0, 1, 1)
		if not color_image.is_valid() or not depth_image.is_valid() or not normal_image.is_valid():
			continue

		var inv_proj: Projection = render_scene_data.get_view_projection(view).inverse()
		var params_data: PackedFloat32Array = _pack_params(inv_proj, ink_lin, fog_lin, size)
		var params_bytes: PackedByteArray = params_data.to_byte_array()
		_rd.buffer_update(_params_buffer, 0, params_bytes.size(), params_bytes)

		var u_color: RDUniform = RDUniform.new()
		u_color.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u_color.binding = 0
		u_color.add_id(color_image)

		var u_depth: RDUniform = RDUniform.new()
		u_depth.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u_depth.binding = 1
		u_depth.add_id(_sampler)
		u_depth.add_id(depth_image)

		var u_normal: RDUniform = RDUniform.new()
		u_normal.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u_normal.binding = 2
		u_normal.add_id(_sampler)
		u_normal.add_id(normal_image)

		var u_params: RDUniform = RDUniform.new()
		u_params.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
		u_params.binding = 3
		u_params.add_id(_params_buffer)

		var uniform_set: RID = UniformSetCacheRD.get_cache(_shader, 0, [u_color, u_depth, u_normal, u_params])
		if not uniform_set.is_valid():
			continue

		var compute_list: int = _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(compute_list, _pipeline)
		_rd.compute_list_bind_uniform_set(compute_list, uniform_set, 0)
		_rd.compute_list_dispatch(compute_list, x_groups, y_groups, 1)
		_rd.compute_list_end()


func _pack_params(inv_proj: Projection, ink_lin: Color, fog_lin: Color, size: Vector2i) -> PackedFloat32Array:
	var arr: PackedFloat32Array = PackedFloat32Array()
	arr.resize(PARAMS_FLOAT_COUNT)
	# Column-major mat4 (std140)
	arr[0] = inv_proj.x.x; arr[1] = inv_proj.x.y; arr[2] = inv_proj.x.z; arr[3] = inv_proj.x.w
	arr[4] = inv_proj.y.x; arr[5] = inv_proj.y.y; arr[6] = inv_proj.y.z; arr[7] = inv_proj.y.w
	arr[8] = inv_proj.z.x; arr[9] = inv_proj.z.y; arr[10] = inv_proj.z.z; arr[11] = inv_proj.z.w
	arr[12] = inv_proj.w.x; arr[13] = inv_proj.w.y; arr[14] = inv_proj.w.z; arr[15] = inv_proj.w.w
	# ink_color_opacity
	arr[16] = ink_lin.r; arr[17] = ink_lin.g; arr[18] = ink_lin.b; arr[19] = ink_opacity
	# fog_color_ref_h
	arr[20] = fog_lin.r; arr[21] = fog_lin.g; arr[22] = fog_lin.b; arr[23] = reference_height
	# widths_thresholds
	arr[24] = outer_width_px; arr[25] = inner_width_px; arr[26] = depth_threshold; arr[27] = normal_threshold
	# grazing_inner_fade
	arr[28] = grazing_threshold; arr[29] = grazing_boost; arr[30] = inner_fade_start_m; arr[31] = inner_fade_end_m
	# fog_fade_misc
	arr[32] = fog_fade_start_m; arr[33] = fog_fade_end_m; arr[34] = edge_feather
	arr[35] = 1.0 if quality_preset == QualityPreset.HIGH_SOBEL else 0.0
	# depth_scale_screen
	arr[36] = float(size.x); arr[37] = float(size.y); arr[38] = depth_distance_scale
	arr[39] = 1.0 if outline_enabled else 0.0
	return arr
