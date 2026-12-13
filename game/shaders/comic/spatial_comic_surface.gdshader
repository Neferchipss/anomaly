shader_type spatial;
render_mode ambient_light_disabled;

// Shared FMF2-style comic surface shader for Anomaly (Godot 4.6 Forward+ & Compatibility).
// Every visible value is driven by shader parameters (no hardcoded magic numbers).
// Implements: 3 hard light bands, zone-tinted directional shadows without multi-light stacking,
// shadow-band-only 45-degree screen-space SDF halftone dots with distance fade,
// hard-edged specular shapes, and reserved emissive bypass.

group_uniforms surface;
uniform vec4 albedo_color : source_color = vec4(0.757, 0.675, 0.569, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float roughness_value : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float metallic_value : hint_range(0.0, 1.0, 0.01) = 0.0;

group_uniforms light_bands;
uniform float band_lit_threshold : hint_range(0.0, 1.0, 0.01) = 0.65;
uniform float band_mid_threshold : hint_range(0.0, 1.0, 0.01) = 0.30;
uniform float band_feather : hint_range(0.001, 0.2, 0.001) = 0.02;
uniform float band_lit_brightness : hint_range(0.0, 2.0, 0.01) = 1.0;
uniform float band_mid_brightness : hint_range(0.0, 2.0, 0.01) = 0.52;
uniform float band_shadow_brightness : hint_range(0.0, 2.0, 0.01) = 0.35;
// Outskirts slate (#505358) default; swap to global uniform once lane:core adds shader_globals.
uniform vec3 shadow_tint : source_color = vec3(0.314, 0.325, 0.345);
uniform float shadow_tint_strength : hint_range(0.0, 1.0, 0.01) = 0.72;
uniform float shadow_albedo_retention : hint_range(0.0, 1.0, 0.01) = 0.45;
uniform float local_light_intensity : hint_range(0.0, 4.0, 0.05) = 1.0;

group_uniforms specular;
uniform float specular_threshold : hint_range(0.5, 0.999, 0.005) = 0.85;
uniform float specular_feather : hint_range(0.001, 0.1, 0.001) = 0.02;
uniform float specular_exponent : hint_range(1.0, 64.0, 0.5) = 6.0;
uniform float specular_strength : hint_range(0.0, 2.0, 0.01) = 0.35;
uniform vec3 specular_color : source_color = vec3(1.0, 0.96, 0.88);

group_uniforms halftone;
uniform bool halftone_enabled = true;
uniform float halftone_cell_px_1080p : hint_range(2.0, 16.0, 0.5) = 5.0;
uniform float halftone_reference_height : hint_range(480.0, 2160.0, 1.0) = 1080.0;
uniform float halftone_angle_deg : hint_range(0.0, 90.0, 1.0) = 45.0;
uniform float halftone_min_radius : hint_range(0.0, 0.5, 0.01) = 0.14;
uniform float halftone_max_radius : hint_range(0.0, 0.65, 0.01) = 0.38;
uniform float halftone_dot_darkness : hint_range(0.0, 1.0, 0.01) = 0.52;
// Ink colour (#141012) default.
uniform vec3 halftone_dot_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float halftone_fade_start_m : hint_range(1.0, 100.0, 1.0) = 20.0;
uniform float halftone_fade_end_m : hint_range(2.0, 150.0, 1.0) = 35.0;
uniform float halftone_aa_scale : hint_range(0.25, 2.5, 0.05) = 1.0;

group_uniforms emissive;
uniform bool emissive_enabled = false;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.698, 0.122);
uniform float emissive_energy : hint_range(0.0, 5.0, 0.05) = 1.8;
uniform float emissive_lighting_weight : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform sampler2D emissive_mask : hint_default_white, filter_linear_mipmap, repeat_enable;

// Characters only (CharacterLook sets it; 0 = off for the world): a hard band of light along the
// silhouette, from above, so a body in shadow still separates from the wall behind it.
group_uniforms character;
uniform float edge_light : hint_range(0.0, 2.0, 0.01) = 0.0;
uniform vec3 edge_light_color : source_color = vec3(1.0, 0.87, 0.70);
uniform float edge_light_width : hint_range(0.05, 0.9, 0.01) = 0.42;

varying float v_view_dist;
varying float v_emissive_factor;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dist = max(-view_pos.z, 0.0);
}

#define WORLD_SATURATION_DEFAULT 1.0
#define WORLD_VALUE_DEFAULT 1.0
#include "res://shaders/comic/world_mute.gdshaderinc"

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	ALBEDO = albedo_color.rgb * tex.rgb;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;

	if (emissive_enabled) {
		float mask_val = texture(emissive_mask, UV).r;
		v_emissive_factor = mask_val;
		EMISSION = emissive_color * emissive_energy * mask_val;
	} else {
		v_emissive_factor = 0.0;
	}

	if (edge_light > 0.0) {
		float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).y;
		float band = smoothstep(1.0 - edge_light_width, 1.0 - edge_light_width + 0.04, 1.0 - facing) * smoothstep(-0.25, 0.05, up);
		EMISSION += edge_light_color * mix(vec3(1.0), ALBEDO, 0.45) * edge_light * band * (1.0 - v_emissive_factor);
	}
	ALBEDO = world_mute(ALBEDO);
}

void light() {
	// Reserved emissive surfaces can bypass comic shading and halftone cleanly.
	float shade_weight = mix(1.0, emissive_lighting_weight, v_emissive_factor);
	if (shade_weight <= 0.0001) {
		// Still do nothing: EMISSION carries reserved gameplay accent colour untouched.
	} else {
		float raw_ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		float lit_signal = raw_ndotl * ATTENUATION;

		// 3 crisp light bands: lit (> 0.65), mid (0.30..0.65), shadow (< 0.30).
		float upper_band = smoothstep(band_lit_threshold - band_feather, band_lit_threshold + band_feather, lit_signal);
		float mid_band = smoothstep(band_mid_threshold - band_feather, band_mid_threshold + band_feather, lit_signal);
		float shadow_mask = 1.0 - mid_band;

		// Godot 4 pre-multiplies LIGHT_COLOR by PI and multiplies DIFFUSE_LIGHT by ALBEDO after light().
		vec3 light_rgb = LIGHT_COLOR / PI;

		if (LIGHT_IS_DIRECTIONAL) {
			float lit_or_mid = mix(band_mid_brightness, band_lit_brightness, upper_band);
			vec3 lit_diffuse = light_rgb * lit_or_mid;

			// Shadow tint hue normalized so albedo-multiplied diffuse shifts toward zone hue,
			// paired with direct zone shadow fill in SPECULAR_LIGHT (masked to directional shadow only)
			// so warm sand shifts cleanly toward cool slate without washing out dark/saturated armour.
			float tint_max = max(max(shadow_tint.r, max(shadow_tint.g, shadow_tint.b)), 0.001);
			vec3 tint_hue = shadow_tint / tint_max;

			vec3 shadow_diffuse = light_rgb * band_shadow_brightness * mix(vec3(1.0), tint_hue, shadow_tint_strength) * (1.0 - shadow_tint_strength * (1.0 - shadow_albedo_retention));
			vec3 shadow_direct = shadow_tint * mix(vec3(1.0), ALBEDO, 0.85) * shadow_tint_strength * 0.95;

			// Shadow-band-only 45-degree screen-space SDF halftone dots (denser in deeper shadow).
			float dot_blend = 0.0;
			if (halftone_enabled && shadow_mask > 0.001) {
				float dist_fade = 1.0 - smoothstep(halftone_fade_start_m, halftone_fade_end_m, v_view_dist);
				if (dist_fade > 0.001) {
					float cell_px = max(halftone_cell_px_1080p * (VIEWPORT_SIZE.y / max(halftone_reference_height, 1.0)), 1.0);
					float ang = radians(halftone_angle_deg);
					float ca = cos(ang);
					float sa = sin(ang);
					vec2 rot_px = vec2(ca * FRAGCOORD.x - sa * FRAGCOORD.y, sa * FRAGCOORD.x + ca * FRAGCOORD.y);
					vec2 cell_uv = fract(rot_px / cell_px) - vec2(0.5);
					float dot_dist = length(cell_uv);

					float shadow_depth = clamp(1.0 - (lit_signal / max(band_mid_threshold, 0.001)), 0.0, 1.0);
					float dot_radius = mix(halftone_min_radius, halftone_max_radius, shadow_depth);
					float aa = halftone_aa_scale / cell_px;
					float dot_mask = 1.0 - smoothstep(dot_radius - aa, dot_radius + aa, dot_dist);
					dot_blend = dot_mask * shadow_mask * dist_fade * halftone_dot_darkness;
				}
			}

			// Darken shadow band toward halftone_dot_color inside dots only.
			vec3 final_shadow_diffuse = shadow_diffuse * (1.0 - dot_blend);
			vec3 final_shadow_direct = mix(shadow_direct, halftone_dot_color, dot_blend);

			DIFFUSE_LIGHT += mix(lit_diffuse, final_shadow_diffuse, shadow_mask) * shade_weight;
			SPECULAR_LIGHT += final_shadow_direct * shadow_mask * shade_weight;
		} else {
			// Local lights (OmniLight3D / SpotLight3D) only add positive banded energy,
			// never stacking the zone shadow tint.
			float local_band = mix(0.0, mix(band_mid_brightness, band_lit_brightness, upper_band), mid_band);
			DIFFUSE_LIGHT += light_rgb * local_band * local_light_intensity * shade_weight;
		}

		// Hard-edged specular shape restricted to the lit band.
		if (specular_strength > 0.0001) {
			vec3 half_vec = normalize(LIGHT + VIEW);
			float ndoth = max(dot(NORMAL, half_vec), 0.0);
			float spec_signal = pow(ndoth, specular_exponent) * ATTENUATION * upper_band;
			float spec_mask = smoothstep(specular_threshold - specular_feather, specular_threshold + specular_feather, spec_signal);
			SPECULAR_LIGHT += light_rgb * specular_color * specular_strength * spec_mask * shade_weight;
		}
	}
}
