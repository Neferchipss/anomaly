shader_type spatial;
// Kit palette variant (#794): the comic surface shader with a nearest-filtered, non-repeating palette
// as albedo. Meshes UV into one swatch of a small palette texture, so a whole kit is one surface.
// Two layouts:
//  * default (Level 3, #794): UV picks the swatch, UV2 is the face in metres for the painted trim bands.
//  * swatch_detail (Level 1, #795): the swatch is read from UV2, UV is the face in metres,
//    and each swatch keeps its own trim-sheet band and specular.
// Keep the lighting, band, halftone and specular code identical to res://shaders/comic/spatial_comic_surface.gdshader.
render_mode ambient_light_disabled;

// Shared FMF2-style comic surface shader for Anomaly (Godot 4.6 Forward+ & Compatibility).
// Every visible value is driven by shader parameters (no hardcoded magic numbers).
// Implements: 3 hard light bands, zone-tinted directional shadows without multi-light stacking,
// shadow-band-only 45-degree screen-space SDF halftone dots with distance fade,
// hard-edged specular shapes, and reserved emissive bypass.

group_uniforms surface;
uniform vec4 albedo_color : source_color = vec4(0.757, 0.675, 0.569, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_nearest, repeat_disable;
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

varying flat int v_swatch;

// Painted trim bands (#1057), picked per swatch so one surface keeps them all. Same maths as the uv mode of
// res://art/env/level1/l1_detail.gdshaderinc, reading the metric UVs from UV2.
group_uniforms kit_detail;
uniform sampler2D sheet_0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sheet_1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sheet_2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int kit_sheet[16]; // 0..2, or -1 for flat paint
uniform vec4 kit_band[16]; // top px, bottom px, px per metre, strength
uniform vec4 kit_mean[16]; // linear mean rgb, mirror v
uniform float kit_hue : hint_range(0.0, 1.0) = 0.45;

vec3 kit_detail(vec3 col, int i, vec2 uv) {
	int sheet = kit_sheet[i];
	if (sheet < 0) {
		return col;
	}
	vec4 b = kit_band[i];
	vec4 mc = kit_mean[i];
	vec2 m = vec2(uv.x, 1.0 - uv.y);
	float band_m = max(b.y - b.x, 1.0) / b.z;
	vec2 t = vec2(m.x * b.z / 1024.0, m.y / band_m);
	float f = mc.a > 0.5 ? 1.0 - abs(fract(t.y * 0.5) * 2.0 - 1.0) : fract(t.y);
	float v = mix(b.y, b.x, f) / 1024.0;
	float vs = (b.y - b.x) / 1024.0;
	vec2 gx = vec2(dFdx(t.x), dFdx(t.y) * vs);
	vec2 gy = vec2(dFdy(t.x), dFdy(t.y) * vs);
	vec3 d;
	if (sheet == 0) {
		d = textureGrad(sheet_0, vec2(t.x, v), gx, gy).rgb;
	} else if (sheet == 1) {
		d = textureGrad(sheet_1, vec2(t.x, v), gx, gy).rgb;
	} else {
		d = textureGrad(sheet_2, vec2(t.x, v), gx, gy).rgb;
	}
	const vec3 LW = vec3(0.2126, 0.7152, 0.0722);
	float l = dot(d, LW) / max(dot(mc.rgb, LW), 1e-4);
	vec3 rgb = d / max(mc.rgb, vec3(1e-4));
	return col * mix(vec3(1.0), min(mix(vec3(l), rgb, kit_hue), vec3(1.6)), b.w);
}

#include "res://art/env/level1/l1_detail.gdshaderinc"

group_uniforms swatch;
uniform bool swatch_detail = false;
uniform sampler2D swatch_metal_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D swatch_wood_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Per swatch: band (top px, bottom px, px per metre, sheet: 0 masonry, 1 metal, 2 wood, 3 ground),
uniform vec4 swatch_band[8];
// linear mean of the band and detail strength,
uniform vec4 swatch_mean[8];
// mirror v, up-facing faces only, specular strength.
uniform vec4 swatch_opts[8];

varying vec3 v_world_normal;
varying float v_specular;
varying float v_view_dist;
varying float v_emissive_factor;

void vertex() {
	v_swatch = clamp(int(UV.x * 16.0), 0, 15);
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dist = max(-view_pos.z, 0.0);
}

// Same maths as the uv mode of l1_detail(), with the band picked by swatch.
vec3 swatch_albedo(vec3 col, int i, vec2 uv, vec2 duv_x, vec2 duv_y, bool up) {
	vec4 band = swatch_band[i];
	vec4 mean_s = swatch_mean[i];
	vec4 opts = swatch_opts[i];
	if (mean_s.w <= 0.0 || (opts.y > 0.5 && !up)) {
		return col;
	}
	float band_m = max(band.y - band.x, 1.0) / band.z;
	vec2 t = vec2(uv.x * band.z / 1024.0, (1.0 - uv.y) / band_m);
	float f = opts.x > 0.5 ? 1.0 - abs(fract(t.y * 0.5) * 2.0 - 1.0) : fract(t.y);
	vec2 st = vec2(t.x, mix(band.y, band.x, f) / 1024.0);
	float vs = (band.y - band.x) / 1024.0;
	vec2 gx = vec2(duv_x.x * band.z / 1024.0, -duv_x.y / band_m * vs);
	vec2 gy = vec2(duv_y.x * band.z / 1024.0, -duv_y.y / band_m * vs);
	vec3 s;
	if (band.w < 0.5) {
		s = textureGrad(detail_tex, st, gx, gy).rgb;
	} else if (band.w < 1.5) {
		s = textureGrad(swatch_metal_tex, st, gx, gy).rgb;
	} else if (band.w < 2.5) {
		s = textureGrad(swatch_wood_tex, st, gx, gy).rgb;
	} else {
		s = textureGrad(detail_floor_tex, st, gx, gy).rgb;
	}
	return col * mix(vec3(1.0), l1_detail_rgb(s, mean_s.xyz), mean_s.w);
}

#include "res://shaders/comic/world_mute.gdshaderinc"

void fragment() {
	vec4 tex = texture(albedo_texture, swatch_detail ? UV2 : UV);
	ALBEDO = albedo_color.rgb * tex.rgb;
	v_specular = specular_strength;
	vec2 duv_x = dFdx(UV);
	vec2 duv_y = dFdy(UV);
	if (swatch_detail) {
		int i = clamp(int(UV2.x * 16.0), 0, 7);
		v_specular = swatch_opts[i].z;
		ALBEDO = swatch_albedo(ALBEDO, i, UV, duv_x, duv_y, normalize(v_world_normal).y > 0.7);
	} else {
		ALBEDO = kit_detail(ALBEDO, v_swatch, UV2);
	}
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
		if (v_specular > 0.0001) {
			vec3 half_vec = normalize(LIGHT + VIEW);
			float ndoth = max(dot(NORMAL, half_vec), 0.0);
			float spec_signal = pow(ndoth, specular_exponent) * ATTENUATION * upper_band;
			float spec_mask = smoothstep(specular_threshold - specular_feather, specular_threshold + specular_feather, spec_signal);
			SPECULAR_LIGHT += light_rgb * specular_color * v_specular * spec_mask * shade_weight;
		}
	}
}
