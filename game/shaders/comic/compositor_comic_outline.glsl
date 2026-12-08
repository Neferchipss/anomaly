#[compute]
#version 450

// Screen-space two-tier Depth + Normal ink outline pass for Godot 4.6 Forward+.
// Runs at EFFECT_CALLBACK_TYPE_POST_OPAQUE before transparent VFX and pre-tonemap glow.
// All tunable values come from the Params uniform buffer (zero hardcoded visual constants).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(set = 0, binding = 1) uniform sampler2D depth_texture;
layout(set = 0, binding = 2) uniform sampler2D normal_roughness_texture;

layout(set = 0, binding = 3, std140) uniform Params {
	mat4 inv_projection;          // inverse camera projection (handles Reverse-Z natively)
	vec4 ink_color_opacity;       // rgb = linear ink colour, a = opacity
	vec4 fog_color_ref_h;         // rgb = linear fog colour, a = reference height (1080)
	vec4 widths_thresholds;       // x = outer_width_px, y = inner_width_px, z = depth_threshold, w = normal_threshold
	vec4 grazing_inner_fade;      // x = grazing_threshold, y = grazing_boost, z = inner_fade_start_m, w = inner_fade_end_m
	vec4 fog_fade_misc;           // x = fog_fade_start_m, y = fog_fade_end_m, z = edge_feather, w = quality_mode (1=Sobel, 0=Roberts)
	vec4 depth_scale_screen;      // x = screen_w, y = screen_h, z = depth_distance_scale, w = enabled
} params;

const float SKY_DEPTH_EPSILON = 0.000001;
const float FAR_SKY_METERS = 10000.0;

float sample_raw_depth(vec2 uv) {
	return textureLod(depth_texture, clamp(uv, vec2(0.0), vec2(1.0)), 0.0).r;
}

float linearize_depth(vec2 uv, float raw_d) {
	if (raw_d <= SKY_DEPTH_EPSILON) {
		return FAR_SKY_METERS;
	}
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_d);
	vec4 view_pos = params.inv_projection * vec4(ndc, 1.0);
	return max(-view_pos.z / view_pos.w, 0.001);
}

vec3 reconstruct_view_dir(vec2 uv, float raw_d) {
	vec3 ndc = vec3(uv * 2.0 - 1.0, max(raw_d, SKY_DEPTH_EPSILON));
	vec4 view_pos = params.inv_projection * vec4(ndc, 1.0);
	vec3 vp = view_pos.xyz / view_pos.w;
	return normalize(-vp);
}

vec3 sample_view_normal(vec2 uv, out bool is_sky) {
	float rd = sample_raw_depth(uv);
	if (rd <= SKY_DEPTH_EPSILON) {
		is_sky = true;
		return vec3(0.0, 0.0, 1.0);
	}
	is_sky = false;
	vec4 raw_nr = textureLod(normal_roughness_texture, clamp(uv, vec2(0.0), vec2(1.0)), 0.0);
	vec3 n = raw_nr.xyz * 2.0 - 1.0;
	float len_sq = dot(n, n);
	return (len_sq > 0.0001) ? (n * inversesqrt(len_sq)) : vec3(0.0, 0.0, 1.0);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 screen_size = ivec2(params.depth_scale_screen.xy);
	if (px.x >= screen_size.x || px.y >= screen_size.y) {
		return;
	}
	if (params.depth_scale_screen.w < 0.5) {
		return;
	}

	vec2 texel = 1.0 / vec2(screen_size);
	vec2 uv = (vec2(px) + vec2(0.5)) * texel;
	float res_scale = float(screen_size.y) / max(params.fog_color_ref_h.a, 1.0);

	float center_raw_d = sample_raw_depth(uv);
	bool center_is_sky = (center_raw_d <= SKY_DEPTH_EPSILON);
	float center_d = linearize_depth(uv, center_raw_d);

	bool dummy_sky = false;
	vec3 center_n = sample_view_normal(uv, dummy_sky);
	vec3 view_dir = reconstruct_view_dir(uv, center_raw_d);

	// Outer silhouette radius: symmetric sampling at half the desired pixel width gives ~outer_width_px stroke.
	vec2 outer_step = texel * max(params.widths_thresholds.x * 0.5 * res_scale, 0.5);
	// Inner crease radius: forward Roberts Cross step gives crisp ~inner_width_px hairline.
	vec2 inner_step = texel * max(params.widths_thresholds.y * res_scale, 0.5);

	float depth_grad = 0.0;
	float min_d = center_d;
	float normal_grad = 0.0;
	bool any_inner_sky = center_is_sky;

	if (params.fog_fade_misc.w >= 0.5) {
		// HIGH quality: 3x3 Sobel on depth for crisp constant-width outer silhouettes.
		vec2 o_tl = uv + vec2(-outer_step.x, -outer_step.y);
		vec2 o_t  = uv + vec2(0.0,           -outer_step.y);
		vec2 o_tr = uv + vec2( outer_step.x, -outer_step.y);
		vec2 o_l  = uv + vec2(-outer_step.x,  0.0);
		vec2 o_r  = uv + vec2( outer_step.x,  0.0);
		vec2 o_bl = uv + vec2(-outer_step.x,  outer_step.y);
		vec2 o_b  = uv + vec2(0.0,            outer_step.y);
		vec2 o_br = uv + vec2( outer_step.x,  outer_step.y);

		float d_tl = linearize_depth(o_tl, sample_raw_depth(o_tl));
		float d_t  = linearize_depth(o_t,  sample_raw_depth(o_t));
		float d_tr = linearize_depth(o_tr, sample_raw_depth(o_tr));
		float d_l  = linearize_depth(o_l,  sample_raw_depth(o_l));
		float d_r  = linearize_depth(o_r,  sample_raw_depth(o_r));
		float d_bl = linearize_depth(o_bl, sample_raw_depth(o_bl));
		float d_b  = linearize_depth(o_b,  sample_raw_depth(o_b));
		float d_br = linearize_depth(o_br, sample_raw_depth(o_br));

		min_d = min(min_d, min(min(min(d_tl, d_t), min(d_tr, d_l)), min(min(d_r, d_bl), min(d_b, d_br))));

		// Clamp depth values relative to min_d so sky jumps remain bounded and clean.
		float cap = min_d + max(min_d * 4.0, 10.0);
		d_tl = min(d_tl, cap); d_t = min(d_t, cap); d_tr = min(d_tr, cap);
		d_l  = min(d_l,  cap);                      d_r  = min(d_r,  cap);
		d_bl = min(d_bl, cap); d_b = min(d_b, cap); d_br = min(d_br, cap);

		float gx = (-d_tl - 2.0 * d_l - d_bl) + (d_tr + 2.0 * d_r + d_br);
		float gy = (-d_tl - 2.0 * d_t - d_tr) + (d_bl + 2.0 * d_b + d_br);
		depth_grad = sqrt(gx * gx + gy * gy) * 0.25;

		// Inner normal creases: crisp 4-tap forward Roberts Cross at inner_step (produces ~1.25 px crease).
		if (!center_is_sky) {
			bool s1 = false; bool s2 = false; bool s3 = false;
			vec3 n00 = center_n;
			vec3 n10 = sample_view_normal(uv + vec2(inner_step.x, 0.0), s1);
			vec3 n01 = sample_view_normal(uv + vec2(0.0, inner_step.y), s2);
			vec3 n11 = sample_view_normal(uv + vec2(inner_step.x, inner_step.y), s3);
			any_inner_sky = s1 || s2 || s3;
			if (!any_inner_sky) {
				vec3 nd1 = n11 - n00;
				vec3 nd2 = n10 - n01;
				normal_grad = sqrt(dot(nd1, nd1) + dot(nd2, nd2));
			}
		}
	} else {
		// LOW quality fallback (Quadro T2000 <= 1.0 ms): 4-tap Roberts Cross for depth & normal.
		vec2 o_00 = uv - outer_step * 0.5;
		vec2 o_10 = o_00 + vec2(outer_step.x, 0.0);
		vec2 o_01 = o_00 + vec2(0.0, outer_step.y);
		vec2 o_11 = o_00 + outer_step;

		float d00 = linearize_depth(o_00, sample_raw_depth(o_00));
		float d10 = linearize_depth(o_10, sample_raw_depth(o_10));
		float d01 = linearize_depth(o_01, sample_raw_depth(o_01));
		float d11 = linearize_depth(o_11, sample_raw_depth(o_11));

		min_d = min(min_d, min(min(d00, d10), min(d01, d11)));
		float cap = min_d + max(min_d * 4.0, 10.0);
		d00 = min(d00, cap); d10 = min(d10, cap); d01 = min(d01, cap); d11 = min(d11, cap);

		float dd1 = d11 - d00;
		float dd2 = d10 - d01;
		depth_grad = sqrt(dd1 * dd1 + dd2 * dd2);

		if (!center_is_sky) {
			bool s1 = false; bool s2 = false; bool s3 = false;
			vec3 n00 = center_n;
			vec3 n10 = sample_view_normal(uv + vec2(inner_step.x, 0.0), s1);
			vec3 n01 = sample_view_normal(uv + vec2(0.0, inner_step.y), s2);
			vec3 n11 = sample_view_normal(uv + vec2(inner_step.x, inner_step.y), s3);
			any_inner_sky = s1 || s2 || s3;
			if (!any_inner_sky) {
				vec3 nd1 = n11 - n00;
				vec3 nd2 = n10 - n01;
				normal_grad = sqrt(dot(nd1, nd1) + dot(nd2, nd2));
			}
		}
	}

	// If every sampled pixel is sky, nothing to outline.
	if (min_d >= FAR_SKY_METERS * 0.5) {
		return;
	}

	// Roystan grazing-angle (1 - N.V) depth threshold bias suppresses floor/ramp false positives.
	float grazing_scale = 1.0;
	if (!center_is_sky) {
		float fresnel = 1.0 - clamp(dot(center_n, view_dir), 0.0, 1.0);
		float g_thresh = params.grazing_inner_fade.x;
		float g_t = clamp((fresnel - g_thresh) / max(1.0 - g_thresh, 0.001), 0.0, 1.0);
		grazing_scale = 1.0 + g_t * params.grazing_inner_fade.y;
	}

	float depth_norm = depth_grad / max(min_d * params.depth_scale_screen.z, 0.05);
	float depth_thresh = params.widths_thresholds.z * grazing_scale;
	float feather = max(params.fog_fade_misc.z, 0.001);
	float outer_edge = smoothstep(depth_thresh - feather * depth_thresh, depth_thresh + feather * depth_thresh, depth_norm);

	// Inner normal creases fade out over inner_fade_start_m..inner_fade_end_m (15..35 m) for 20 m silhouette clarity.
	float inner_dist_fade = 1.0 - smoothstep(params.grazing_inner_fade.z, params.grazing_inner_fade.w, center_d);
	float normal_thresh = params.widths_thresholds.w;
	float inner_edge = 0.0;
	if (!any_inner_sky && inner_dist_fade > 0.001) {
		inner_edge = smoothstep(normal_thresh - feather * normal_thresh, normal_thresh + feather * normal_thresh, normal_grad) * inner_dist_fade;
	}

	float edge = max(outer_edge, inner_edge);
	if (edge <= 0.001) {
		return;
	}

	// Blend ink colour smoothly into flat sky fog over fog_fade_start_m..fog_fade_end_m (40..160 m).
	float fog_t = smoothstep(params.fog_fade_misc.x, params.fog_fade_misc.y, min_d);
	vec3 ink_rgb = mix(params.ink_color_opacity.rgb, params.fog_color_ref_h.rgb, fog_t);
	float alpha = edge * params.ink_color_opacity.a * (1.0 - fog_t);

	vec4 src = imageLoad(color_image, px);
	src.rgb = mix(src.rgb, ink_rgb, alpha);
	imageStore(color_image, px, src);
}
