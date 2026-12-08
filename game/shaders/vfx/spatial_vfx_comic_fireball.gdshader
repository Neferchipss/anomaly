shader_type spatial;
render_mode unshaded, cull_back;

// Multi-lobe 3D comic fireball shader (Hi-Fi RUSH / Borderlands 3 / FMF2 style).
// Pair with `spatial_vfx_comic_fireball_outline.gdshader` in `next_pass` for matching
// vertex-displaced #141012 ink outlines.
//
// INSTANCE_CUSTOM:
//   x = normalized lifetime t (0..1)
//   y = heat bias (0.0 = outer puff cools faster, 1.0 = hot core)
//   z = per-lobe seed angle (radians)
//   w = active flag (>0.5 visible)

group_uniforms comic_palette;
uniform vec3 core_color : source_color = vec3(1.0, 0.960, 0.800);      // #fff5cc incandescent cream-yellow
uniform vec3 mid_color : source_color = vec3(1.0, 0.520, 0.080);       // #ff8514 vivid comic solar orange
uniform vec3 deep_color : source_color = vec3(0.840, 0.160, 0.095);    // #d62918 fiery vermilion-crimson
uniform vec3 smoke_lit_color : source_color = vec3(0.245, 0.195, 0.215); // warm charcoal comic smoke
uniform vec3 smoke_dark_color : source_color = vec3(0.118, 0.092, 0.105); // deep soot shadow
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);     // #141012 art-bible ink

group_uniforms comic_shape;
uniform float displace_amp : hint_range(0.0, 0.45) = 0.22;
uniform float halftone_cell_px : hint_range(3.0, 12.0) = 5.5;
uniform float core_boost : hint_range(1.0, 1.8) = 1.32;
uniform float mid_boost : hint_range(1.0, 1.6) = 1.16;

varying vec4 v_custom;
varying vec3 v_local_pos;
varying float v_lobe_height;

float billow_noise(vec3 p, float seed, float t) {
	float a = sin(p.x * 3.1 + seed) * cos(p.y * 2.9 - seed * 0.7 + t * 2.4) * sin(p.z * 3.3 + seed * 1.3);
	float b = sin(p.x * 6.2 - seed * 1.1 + t * 3.1) * sin(p.y * 5.7 + seed * 0.5) * cos(p.z * 5.9 - seed * 0.9);
	return a * 0.72 + b * 0.28;
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_local_pos = VERTEX;
	v_lobe_height = 0.0;

	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	} else {
		float t = clamp(INSTANCE_CUSTOM.x, 0.0, 1.0);
		float seed = INSTANCE_CUSTOM.z;
		float n = billow_noise(normalize(VERTEX + vec3(0.0001)), seed, t);
		v_lobe_height = n;
		float amp = displace_amp * mix(0.84, 1.24, t);
		VERTEX += normalize(NORMAL) * (n * amp);
	}
}

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	float t = clamp(v_custom.x, 0.0, 1.0);
	float heat_bias = clamp(v_custom.y, 0.0, 1.0);
	float seed = v_custom.z;

	// 45-degree screen-space Ben-Day halftone dot erosion in the second half of life.
	float dissolve_start = mix(0.42, 0.54, heat_bias);
	float scale_px = max(VIEWPORT_SIZE.y / 1080.0, 0.5);
	vec2 rot_p = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / (halftone_cell_px * scale_px));
	float dot_d = length(fract(rot_p) - vec2(0.5));

	if (t > dissolve_start) {
		float erode = clamp((t - dissolve_start) / max(1.0 - dissolve_start, 0.05), 0.0, 1.0);
		float keep_radius = (1.0 - erode) * 0.78 + v_lobe_height * 0.14;
		if (dot_d > keep_radius) {
			discard;
		}
	}

	// Crisp directional comic lighting + Fresnel edge falloff.
	vec3 n_view = normalize(NORMAL);
	vec3 v_dir = normalize(VIEW);
	float fresnel = clamp(1.0 - abs(dot(n_view, v_dir)), 0.0, 1.0);
	vec3 key_dir = normalize(vec3(0.32, 0.84, 0.44));
	float lit = dot(n_view, key_dir) * 0.5 + 0.5;

	float surface_n = billow_noise(normalize(v_local_pos + vec3(0.0001)) * 1.45, seed + 1.9, t);
	float cool_t = clamp(t * mix(1.42, 1.02, heat_bias), 0.0, 1.0);
	float base_heat = mix(0.84, 0.04, cool_t);
	float shade_shift = (lit - 0.48) * 0.34 + (0.45 - fresnel) * 0.30 + surface_n * 0.24;
	float heat = clamp(base_heat + shade_shift, 0.0, 1.0);

	// Hard stepped 4-band comic colour ramp with 45-deg halftone texture in the soot/shadow band.
	float dot_aa = fwidth(dot_d);
	vec3 col;
	if (heat > 0.77) {
		col = core_color * core_boost;
	} else if (heat > 0.52) {
		col = mid_color * mid_boost;
	} else if (heat > 0.30) {
		// Subtle 45-deg halftone transition dots along the lower edge of the vermilion fire band.
		float ht_zone = smoothstep(0.38, 0.30, heat);
		float red_dots = (1.0 - smoothstep(0.24 - dot_aa, 0.24 + dot_aa, dot_d)) * ht_zone;
		col = mix(deep_color * 1.05, smoke_dark_color, red_dots * 0.65);
	} else {
		float smoke_lit = step(0.46, lit + surface_n * 0.20);
		float shadow_dots = (1.0 - smoothstep(0.28 - dot_aa, 0.28 + dot_aa, dot_d)) * (1.0 - smoke_lit);
		vec3 shd = mix(smoke_dark_color, ink_color, shadow_dots * 0.72);
		col = mix(shd, smoke_lit_color, smoke_lit);
	}

	// Graphic ink crease pockets in deep billow valleys + crisp silhouette rim reinforcement.
	float valley_ink = (1.0 - smoothstep(-0.50, -0.42, v_lobe_height + surface_n * 0.32)) * step(0.16, t);
	float rim_ink = smoothstep(0.75, 0.83, fresnel);
	float ink_mask = clamp(max(valley_ink * 0.88, rim_ink), 0.0, 1.0);

	ALBEDO = mix(col, ink_color, ink_mask);
	ALPHA = 1.0;
}
