shader_type spatial;
render_mode ambient_light_disabled;

// Matte black and bone-white 45-degree hazard chevrons for BlastShutter (D-003 §4.3).
// Respects reserved gameplay colours (strictly charcoal-black + bone-white + ink border;
// zero amber, cyan, red or acid green) with hard 3-band comic shading and 45-degree halftone shadow.

group_uniforms chevrons;
uniform vec4 dark_color : source_color = vec4(0.094, 0.082, 0.094, 1.0); // #181518 matte black
uniform vec4 bone_color : source_color = vec4(0.918, 0.890, 0.812, 1.0); // #eae3cf bone-white
uniform vec4 ink_color : source_color = vec4(0.078, 0.063, 0.071, 1.0);  // #141012 art-bible ink
uniform float stripe_period_m : hint_range(0.1, 1.5, 0.01) = 0.36;
uniform float band_half_height_m : hint_range(0.05, 1.5, 0.01) = 0.31;
uniform float border_width_m : hint_range(0.0, 0.1, 0.005) = 0.028;
uniform float chevron_direction : hint_range(-1.0, 1.0, 2.0) = 1.0;

group_uniforms comic_shading;
uniform float band_lit_threshold : hint_range(0.0, 1.0, 0.01) = 0.65;
uniform float band_mid_threshold : hint_range(0.0, 1.0, 0.01) = 0.30;
uniform float band_feather : hint_range(0.001, 0.1, 0.001) = 0.02;
uniform float band_lit_brightness : hint_range(0.0, 2.0, 0.01) = 1.0;
uniform float band_mid_brightness : hint_range(0.0, 2.0, 0.01) = 0.56;
uniform float band_shadow_brightness : hint_range(0.0, 2.0, 0.01) = 0.36;
uniform vec3 shadow_tint : source_color = vec3(0.314, 0.325, 0.345);
uniform float shadow_tint_strength : hint_range(0.0, 1.0, 0.01) = 0.62;
uniform float halftone_cell_px_1080p : hint_range(2.0, 16.0, 0.5) = 5.0;
uniform float halftone_dot_darkness : hint_range(0.0, 1.0, 0.01) = 0.45;

// The level's metal trim band under the stripes (#1949): only its light and dark, so the chevrons stay black
// and bone. painted_metal.gd sets these per level.
group_uniforms paint;
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 band_uv = vec2(0.0, 1.0);
uniform float sheet_width_m = 5.0;
uniform float band_height_m = 1.0;
uniform vec3 paint_mean = vec3(1.0);
uniform float paint_strength : hint_range(0.0, 1.0) = 0.6;

varying vec3 v_local_pos;
varying float v_view_dist;

void vertex() {
	v_local_pos = VERTEX;
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dist = max(-view_pos.z, 0.0);
}

#define WORLD_SATURATION_DEFAULT 1.0
#define WORLD_VALUE_DEFAULT 1.0
#include "res://shaders/comic/world_mute.gdshaderinc"

void fragment() {
	// Object-space symmetric 45-degree V-chevrons across the shutter width.
	float coord = (abs(v_local_pos.x) + chevron_direction * v_local_pos.y) / max(stripe_period_m, 0.05);
	float stripe_phase = fract(coord);
	float aa = clamp(fwidth(coord) * 0.75, 0.002, 0.2);
	float is_bone = smoothstep(0.5 - aa, 0.5 + aa, stripe_phase)
			* (1.0 - smoothstep(1.0 - aa, 1.0, stripe_phase));

	// Crisp comic ink trim along top and bottom borders of the hazard fascia.
	float edge_dist = band_half_height_m - abs(v_local_pos.y);
	float is_border = 1.0 - smoothstep(border_width_m - 0.004, border_width_m + 0.004, edge_dist);

	// Subtle ink seam between alternating chevron stripes for comic crispness.
	float seam_dist = min(abs(stripe_phase - 0.5), min(stripe_phase, 1.0 - stripe_phase));
	float is_seam = 1.0 - smoothstep(0.025, 0.045, seam_dist);

	vec3 base_col = mix(dark_color.rgb, bone_color.rgb, is_bone);
	vec2 t = vec2(v_local_pos.x / sheet_width_m, v_local_pos.y / band_height_m);
	float f = 1.0 - abs(fract(t.y * 0.5) * 2.0 - 1.0);
	float vs = band_uv.y - band_uv.x;
	vec3 paint = textureGrad(albedo_texture, vec2(t.x, mix(band_uv.y, band_uv.x, f)),
			vec2(dFdx(t.x), dFdx(t.y) * vs), vec2(dFdy(t.x), dFdy(t.y) * vs)).rgb;
	const vec3 LW = vec3(0.2126, 0.7152, 0.0722);
	base_col *= mix(1.0, min(dot(paint, LW) / max(dot(paint_mean, LW), 1e-4), 1.3), paint_strength);
	base_col = mix(base_col, ink_color.rgb, max(is_border, is_seam * 0.75));

	ALBEDO = base_col;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	ALBEDO = world_mute(ALBEDO);
}

void light() {
	float lit_signal = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float upper_band = smoothstep(band_lit_threshold - band_feather, band_lit_threshold + band_feather, lit_signal);
	float mid_band = smoothstep(band_mid_threshold - band_feather, band_mid_threshold + band_feather, lit_signal);
	float shadow_mask = 1.0 - mid_band;
	vec3 light_rgb = LIGHT_COLOR / PI;

	if (LIGHT_IS_DIRECTIONAL) {
		float lit_or_mid = mix(band_mid_brightness, band_lit_brightness, upper_band);
		vec3 lit_diffuse = light_rgb * lit_or_mid;

		float tint_max = max(max(shadow_tint.r, max(shadow_tint.g, shadow_tint.b)), 0.001);
		vec3 tint_hue = shadow_tint / tint_max;
		vec3 shadow_diffuse = light_rgb * band_shadow_brightness * mix(vec3(1.0), tint_hue, shadow_tint_strength);
		vec3 shadow_direct = shadow_tint * mix(vec3(1.0), ALBEDO, 0.85) * shadow_tint_strength * 0.95;

		float dot_blend = 0.0;
		if (shadow_mask > 0.001) {
			float dist_fade = 1.0 - smoothstep(20.0, 35.0, v_view_dist);
			if (dist_fade > 0.001) {
				float cell_px = max(halftone_cell_px_1080p * (VIEWPORT_SIZE.y / 1080.0), 1.0);
				vec2 rot_px = vec2(0.7071 * FRAGCOORD.x - 0.7071 * FRAGCOORD.y, 0.7071 * FRAGCOORD.x + 0.7071 * FRAGCOORD.y);
				vec2 cell_uv = fract(rot_px / cell_px) - vec2(0.5);
				float dot_mask = 1.0 - smoothstep(0.24 - 1.0 / cell_px, 0.24 + 1.0 / cell_px, length(cell_uv));
				dot_blend = dot_mask * shadow_mask * dist_fade * halftone_dot_darkness;
			}
		}

		DIFFUSE_LIGHT += mix(lit_diffuse, shadow_diffuse * (1.0 - dot_blend), shadow_mask);
		SPECULAR_LIGHT += mix(shadow_direct, ink_color.rgb, dot_blend) * shadow_mask;
	} else {
		float local_band = mix(0.0, mix(band_mid_brightness, band_lit_brightness, upper_band), mid_band);
		DIFFUSE_LIGHT += light_rgb * local_band;
	}
}
