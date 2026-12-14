shader_type spatial;
render_mode ambient_light_disabled;

// Painted, inked metal for arena doors and spawn chutes (#1949): spatial_comic_surface.gdshader (same light())
// with a level's metal trim band as the albedo. albedo_texture is the painted sheet, box-projected in the part's
// own space in metres, so it rides with a sliding slab or a swinging flap and never stretches on a scaled prop.
// albedo_color / palette_tex (the part's old flat colour) only set how light or dark the paint sits.

group_uniforms surface;
uniform vec4 albedo_color : source_color = vec4(0.757, 0.675, 0.569, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D palette_tex : source_color, hint_default_white, filter_nearest;
// (top, bottom) of the band as a fraction of the sheet, and metres of sheet width / band height.
uniform vec2 band_uv = vec2(0.0, 1.0);
uniform float sheet_width_m = 5.0;
uniform float band_height_m = 1.0;
uniform float paint_gain = 1.0;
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
// #2015: here shadow_tint multiplies the paint (near white), so the shared floor line would lift these shadows.
uniform float shadow_fill : hint_range(0.0, 1.0, 0.01) = 0.5;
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
uniform sampler2D emissive_mask : hint_default_white, filter_nearest;

// #2271: flat boxes painted by hand (exit frames, the gap's tally board). Up to three boxes in the mesh's own
// metres, turned `box_yaw` round `box_origin`; an inked edge is drawn round each, and box A may carry one thin
// warm lamp strip (the exit's beacon) or chalk tally strokes. Zero half sizes switch a box off.
group_uniforms boxes;
uniform bool boxes_enabled = false;
uniform vec3 box_origin = vec3(0.0);
uniform float box_yaw = 0.0;
uniform vec3 box_a_center = vec3(0.0);
uniform vec3 box_a_half = vec3(0.0);
uniform vec3 box_b_center = vec3(0.0);
uniform vec3 box_b_half = vec3(0.0);
uniform vec3 box_c_center = vec3(0.0);
uniform vec3 box_c_half = vec3(0.0);
uniform float ink_width_m = 0.035;
uniform float lamp_half_length = 0.0;
uniform float lamp_half_height = 0.035;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.957, 0.878);
uniform float lamp_energy = 1.6;
uniform bool tally_marks = false;

varying float v_view_dist;
varying float v_emissive_factor;
varying vec3 v_part_pos;
varying vec3 v_part_normal;

vec3 to_box_space(vec3 p) {
	float c = cos(box_yaw);
	float s = sin(box_yaw);
	vec3 q = p - box_origin;
	return vec3(c * q.x + s * q.z, q.y, -s * q.x + c * q.z);
}

// x: how far the point is from this box's surface; y: how far from the nearest edge of the face it is on.
vec2 box_probe(vec3 p, vec3 center, vec3 half_size) {
	if (half_size.x <= 0.0) {
		return vec2(1000.0, 1000.0);
	}
	vec3 q = half_size - abs(p - center);
	float off = length(min(q, vec3(0.0))) + abs(min(q.x, min(q.y, q.z)));
	float lo = min(q.x, min(q.y, q.z));
	float hi = max(q.x, max(q.y, q.z));
	return vec2(off, q.x + q.y + q.z - lo - hi);
}

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_part_pos = VERTEX * scale;
	v_part_normal = NORMAL;
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dist = max(-view_pos.z, 0.0);
}

#include "res://shaders/comic/world_mute.gdshaderinc"

void fragment() {
	vec3 n = abs(v_part_normal);
	vec2 m = n.z >= max(n.x, n.y) ? v_part_pos.xy : (n.x >= n.y ? v_part_pos.zy : v_part_pos.xz);
	vec2 t = vec2(m.x / sheet_width_m, m.y / band_height_m);
	// Mirrored in v, so a band that does not tile vertically still has no seam.
	float f = 1.0 - abs(fract(t.y * 0.5) * 2.0 - 1.0);
	float vs = band_uv.y - band_uv.x;
	vec2 gx = vec2(dFdx(t.x), dFdx(t.y) * vs);
	vec2 gy = vec2(dFdy(t.x), dFdy(t.y) * vs);
	vec3 paint = textureGrad(albedo_texture, vec2(t.x, mix(band_uv.y, band_uv.x, f)), gx, gy).rgb;

	// The old flat colour keeps the parts apart: a dark casing stays darker than its hood.
	vec3 part = albedo_color.rgb * texture(palette_tex, UV).rgb;
	float value = clamp(dot(part, vec3(0.2126, 0.7152, 0.0722)) / 0.1, 0.35, 1.5);
	ALBEDO = paint * value * paint_gain;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;

	if (emissive_enabled) {
		float mask_val = texture(emissive_mask, UV).r;
		v_emissive_factor = mask_val;
		EMISSION = emissive_color * emissive_energy * mask_val;
	} else {
		v_emissive_factor = 0.0;
	}
	if (boxes_enabled) {
		vec3 p = to_box_space(v_part_pos);
		vec2 a = box_probe(p, box_a_center, box_a_half);
		vec2 b = box_probe(p, box_b_center, box_b_half);
		vec2 c = box_probe(p, box_c_center, box_c_half);
		vec2 near = a.x <= min(b.x, c.x) ? a : (b.x <= c.x ? b : c);
		vec3 rel = p - box_a_center;
		float lit_y = abs(rel.y);
		float side = abs(v_part_normal.y);
		if (tally_marks && abs(v_part_normal.x) > 0.5) {
			// Chalk strokes in bunches of four with a fifth struck through, two rows.
			vec2 m = vec2(rel.z + box_a_half.z - 0.35, rel.y + 0.75);
			float cell = mod(m.x, 1.15);
			float row = mod(m.y, 0.8);
			if (m.x > 0.0 && m.x < box_a_half.z * 2.0 - 0.9 && m.y > 0.0 && m.y < 1.5 && row < 0.5 && cell < 0.82) {
				float stroke = step(abs(mod(cell, 0.2) - 0.1 - (row - 0.25) * 0.08), 0.018);
				float strike = step(abs(row - 0.08 - cell * 0.42), 0.022);
				ALBEDO = mix(ALBEDO, vec3(0.3, 0.28, 0.23), max(stroke, strike));
			}
		}
		if (near.y < ink_width_m) {
			ALBEDO = halftone_dot_color * 0.4;
		}
		if (lamp_half_length > 0.0 && side < 0.5 && a.x < 0.02 && lit_y < lamp_half_height
				&& abs(rel.x) < lamp_half_length) {
			v_emissive_factor = 1.0;
			EMISSION = lamp_color * lamp_energy;
			ALBEDO = lamp_color * 0.3;
		}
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
