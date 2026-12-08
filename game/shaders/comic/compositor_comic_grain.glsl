#[compute]
#version 450

// Subtle comic-book paper grain post-process for Godot 4.6 Forward+.
// Runs at EFFECT_CALLBACK_TYPE_POST_TRANSPARENT. Amplitude capped per art bible (<= 3%).
// Zero texture fetches; every visual value comes from push constants.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;

layout(push_constant, std430) uniform Params {
	vec2 screen_size;
	float grain_amplitude;
	float grain_cell_px;
	float reference_height;
	float warm_tint_strength;
	float enabled;
	float _pad0;
} params;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(params.screen_size);
	if (px.x >= size.x || px.y >= size.y || params.enabled < 0.5 || params.grain_amplitude <= 0.0001) {
		return;
	}

	float res_scale = float(size.y) / max(params.reference_height, 1.0);
	float cell = max(params.grain_cell_px * res_scale, 1.0);
	vec2 cell_coord = floor(vec2(px) / cell);

	// Dual-axis subtle fibrous paper texture (static in screen space, never flickering).
	float n_fine = hash12(cell_coord) - 0.5;
	float n_fiber = hash12(vec2(cell_coord.x * 0.25, cell_coord.y)) - 0.5;
	float grain = (n_fine * 0.65 + n_fiber * 0.35) * 2.0;

	vec4 src = imageLoad(color_image, px);
	// Scale modulation gently by luminance so pitch-dark ink outlines stay deep ink.
	float luma = dot(src.rgb, vec3(0.2126, 0.7152, 0.0722));
	float factor = 1.0 + grain * params.grain_amplitude * smoothstep(0.01, 0.15, luma);
	vec3 tint = mix(vec3(1.0), vec3(1.02, 1.0, 0.96), params.warm_tint_strength);
	src.rgb = max(src.rgb * factor * tint, vec3(0.0));
	imageStore(color_image, px, src);
}
