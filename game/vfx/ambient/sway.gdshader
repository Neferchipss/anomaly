shader_type spatial;
// Pinned at UV.y = 0, loose at UV.y = 1 (#2079): rags, laundry, awnings, chains and loose cable ends.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/comic/world_mute.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.48, 0.23, 0.2, 1.0);
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float wind_travel = 0.0;
uniform float gust = 0.0;
uniform float amount_m = 0.35;
uniform float lift_m = 0.0;
uniform float flutter = 3.0;
/** 1: draws chain links instead of a sheet */
uniform float links = 0.0;

void vertex() {
	mat3 to_local = inverse(mat3(MODEL_MATRIX));
	vec3 wind = normalize(to_local * vec3(wind_dir.x, 0.0, wind_dir.y));
	float seed = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 2.3;
	float loose = UV.y * UV.y;
	float wave = sin(wind_travel * flutter - UV.y * 4.0 + UV.x * 1.5 + seed);
	VERTEX += wind * amount_m * loose * (0.35 + 0.65 * gust + 0.3 * wave);
	VERTEX.y += lift_m * loose * (wave * 0.6 + gust * 0.4);
}

void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	ALBEDO = tint.rgb;
	if (links > 0.5) {
		float link = fract(UV.y * links);
		float side = abs(UV.x - 0.5);
		bool ring = link < 0.6 ? side > 0.22 || link < 0.1 || link > 0.5 : side < 0.14;
		if (!ring) {
			discard;
		}
	} else {
		// hard two-tone folds and an ink edge
		if (fract(UV.x * 3.0 + UV.y) > 0.6) {
			ALBEDO *= 0.72;
		}
		if (min(e.x, e.y) < 0.035) {
			ALBEDO = vec3(0.04, 0.02, 0.025);
		}
	}
	ALBEDO = world_mute(ALBEDO);
}
