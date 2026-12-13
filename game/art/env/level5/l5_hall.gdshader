shader_type spatial;
render_mode ambient_light_disabled;

// Level 5 boss hall surfaces (#1930): spatial_comic_surface.gdshader (same uniforms and light()) with
// the Level 5 hand-painted sheets over albedo_color, sampled by world position (the baked hall has no
// metric UVs). Up faces below ground_below_y wear the ground, other up faces the deck (upper) band;
// side faces wear the lower band under split_y and the upper band above it.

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
// The hall's own shadow fill: it follows the albedo (retention 1) in a warm red-brown, so the paint
// still shows where the sun does not reach. The shared default is a flat slate that hides it.
uniform vec3 shadow_tint : source_color = vec3(1.0, 0.66, 0.6);
uniform float shadow_tint_strength : hint_range(0.0, 1.0, 0.01) = 0.7;
uniform float shadow_albedo_retention : hint_range(0.0, 1.0, 0.01) = 1.0;
// #2015: here shadow_tint multiplies the paint (near white), so the shared floor line would lift these shadows.
uniform float shadow_fill : hint_range(0.0, 1.0, 0.01) = 0.15;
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

#include "res://art/env/level1/l1_detail.gdshaderinc"

group_uniforms hall;
uniform sampler2D upper_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 upper_band_px = vec2(3.0, 253.0);
uniform float upper_ppm = 100.0;
uniform vec3 upper_mean = vec3(0.5);
uniform sampler2D lower_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 lower_band_px = vec2(3.0, 253.0);
uniform float lower_ppm = 150.0;
uniform vec3 lower_mean = vec3(0.5);
uniform vec3 lower_color : source_color = vec3(0.3, 0.155, 0.105);
uniform float split_y = -1000.0;
uniform sampler2D ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 ground_mean = vec3(0.5);
uniform vec3 ground_color : source_color = vec3(0.17, 0.115, 0.095);
uniform float ground_below_y = -1000.0;
uniform float ground_tile_m = 5.0;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.85;
uniform float ground_strength : hint_range(0.0, 1.0) = 0.55;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

// One horizontal band of a trim sheet: u along the surface, v_m metres across it, mirrored so it never seams.
vec3 hall_band(sampler2D tex, vec2 band_px, float ppm, vec3 mean_c, float u_m, float v_m) {
	vec2 t = vec2(u_m * ppm / 1024.0, v_m * ppm / max(band_px.y - band_px.x, 1.0));
	float f = 1.0 - abs(fract(t.y * 0.5) * 2.0 - 1.0);
	float vs = (band_px.y - band_px.x) / 1024.0;
	vec2 gx = vec2(dFdx(t.x), dFdx(t.y) * vs);
	vec2 gy = vec2(dFdy(t.x), dFdy(t.y) * vs);
	return l1_detail_rgb(textureGrad(tex, vec2(t.x, mix(band_px.y, band_px.x, f) / 1024.0), gx, gy).rgb, mean_c);
}

varying float v_view_dist;
varying float v_emissive_factor;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dist = max(-view_pos.z, 0.0);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

#include "res://shaders/comic/world_mute.gdshaderinc"

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 wp = v_world_pos;
	vec3 wn = normalize(v_world_normal);
	bool flat_face = abs(wn.y) > 0.7;
	float along = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	float u_m = flat_face ? wp.x : along;
	float v_m = flat_face ? wp.z : wp.y;
	// every sheet is sampled and then picked, so the screen derivatives never break at a boundary
	vec3 upper = albedo_color.rgb * mix(vec3(1.0), hall_band(upper_tex, upper_band_px, upper_ppm, upper_mean, u_m, v_m), paint_strength);
	vec3 lower = lower_color * mix(vec3(1.0), hall_band(lower_tex, lower_band_px, lower_ppm, lower_mean, u_m, v_m), paint_strength);
	vec3 ground = ground_color * mix(vec3(1.0), l1_detail_rgb(texture(ground_tex, wp.xz / ground_tile_m).rgb, ground_mean), ground_strength);
	vec3 paint = (!flat_face && wp.y < split_y) ? lower : upper;
	if (wn.y > 0.7 && wp.y < ground_below_y) {
		paint = ground;
	}
	ALBEDO = paint * tex.rgb;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;

	if (emissive_enabled) {
		float mask_val = texture(emissive_mask, UV).r;
		v_emissive_factor = mask_val;
		EMISSION = emissive_color * emissive_energy * mask_val;
	} else {
		v_emissive_factor = 0.0;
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
			shadow_direct *= shadow_fill;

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
