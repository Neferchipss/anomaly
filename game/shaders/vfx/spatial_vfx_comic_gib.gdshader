shader_type spatial;
render_mode ambient_light_disabled, cull_back;

// Chunky comic-book gib shader (3-band flat lighting + 45-deg shadow halftone + halftone fade dissolve).
// Pair with `spatial_vfx_comic_gib_outline.gdshader` in `next_pass` for bold #141012 ink silhouettes.
// Uses smooth vertex normals on the mesh for a crack-free outline hull and computes crisp
// faceted geometric face normals in fragment() for chunky cel planes.
// COLOR.rgb carries per-gib base albedo (crimson meat / bone / scrap / amber-seared).
// INSTANCE_CUSTOM:
//   x = fade opacity (1.0 = solid, drops 1 -> 0 over gore_gib_fade_s)
//   y = unused
//   z = per-gib seed
//   w = active flag (>0.5 visible)

group_uniforms comic_shading;
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform vec3 shadow_tint : source_color = vec3(0.31, 0.11, 0.16);
uniform float band_lit_edge : hint_range(0.3, 0.9) = 0.62;
uniform float band_mid_edge : hint_range(0.05, 0.6) = 0.28;
uniform float spec_threshold : hint_range(0.5, 0.99) = 0.85;
uniform float halftone_cell_px : hint_range(3.0, 12.0) = 5.0;

varying vec4 v_custom;
varying vec4 v_color;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_color = COLOR;
	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	// Comic 45-deg halftone dissolve when fading out near end of life.
	float fade = clamp(v_custom.x, 0.0, 1.0);
	if (fade < 0.999) {
		float scale = max(VIEWPORT_SIZE.y / 1080.0, 0.5);
		vec2 rot_p = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / (6.0 * scale));
		float d = length(fract(rot_p) - vec2(0.5));
		if (d > fade * 0.72) {
			discard;
		}
	}

	// Crisp geometric facet normal in view space so chunks read as bold comic blocks.
	vec3 face_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(face_n, NORMAL) < 0.0) {
		face_n = -face_n;
	}
	NORMAL = face_n;

	ALBEDO = v_color.rgb;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT) * ATTENUATION;
	float lit_band = smoothstep(band_lit_edge - 0.02, band_lit_edge + 0.02, ndotl);
	float mid_band = smoothstep(band_mid_edge - 0.02, band_mid_edge + 0.02, ndotl);
	float band_val = mix(0.36, mix(0.70, 1.0, lit_band), mid_band);

	if (LIGHT_IS_DIRECTIONAL) {
		// 45-deg screen-space halftone dots strictly in the shadow band.
		float shadow_mask = 1.0 - mid_band;
		float scale = max(VIEWPORT_SIZE.y / 1080.0, 0.5);
		vec2 rot_p = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / (halftone_cell_px * scale));
		float dot_d = length(fract(rot_p) - vec2(0.5));
		float dot_aa = fwidth(dot_d);
		float dot_mask = (1.0 - smoothstep(0.27 - dot_aa, 0.27 + dot_aa, dot_d)) * shadow_mask;

		vec3 light_col = LIGHT_COLOR / PI;
		vec3 lit_rgb = light_col * band_val;
		vec3 shd_rgb = mix(shadow_tint, ink_color, dot_mask * 0.55);
		DIFFUSE_LIGHT += mix(shd_rgb, lit_rgb, mid_band);
	} else {
		DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * (band_val * 0.65) * ATTENUATION;
	}

	// Sharp comic specular highlight fleck (wet gore sheen).
	vec3 half_v = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, half_v), 0.0), 28.0) * ATTENUATION;
	float hard_spec = smoothstep(spec_threshold - 0.02, spec_threshold + 0.02, spec);
	SPECULAR_LIGHT += (LIGHT_COLOR / PI) * hard_spec * 0.45;
}
