shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Procedural comic ink-splat hit burst & ballistic ink droplets (MultiMeshInstance3D).
// Art-bible palette: bold #141012 ink outline, hard flat colour bands, 45-deg halftone fringe.
// COLOR.rgb carries primary blood/accent colour (crimson body, #ffb21f weakpoint amber, #ff2d3a Rage).
// COLOR.a carries core highlight mix (higher on weakpoint/Rage hits).
// INSTANCE_CUSTOM:
//   x = normalized lifetime progress (0..1)
//   y = shape id:
//       0.0 = central ink-splat burst (camera billboarded)
//       1.0 = ballistic ink teardrop droplet (velocity-aligned)
//   z = per-instance seed / roll angle (radians)
//   w = active flag (>0.5 visible)

group_uniforms colors;
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform vec3 shadow_tint : source_color = vec3(0.38, 0.05, 0.10);
uniform vec3 highlight_color : source_color = vec3(1.0, 0.94, 0.80);

varying vec4 v_custom;
varying vec4 v_color;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_color = COLOR;

	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	} else {
		float shape_id = INSTANCE_CUSTOM.y;
		// Billboard shape 0 (central comic ink-splat card) toward the camera with per-hit roll.
		if (shape_id < 0.5) {
			float sx = length(MODEL_MATRIX[0].xyz);
			float sy = length(MODEL_MATRIX[1].xyz);
			float sz = length(MODEL_MATRIX[2].xyz);
			float rot = INSTANCE_CUSTOM.z;
			float c = cos(rot);
			float s = sin(rot);
			mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
			mv[0] = vec4(c * sx, s * sx, 0.0, 0.0);
			mv[1] = vec4(-s * sy, c * sy, 0.0, 0.0);
			mv[2] = vec4(0.0, 0.0, sz, 0.0);
			MODELVIEW_MATRIX = mv;
		}
	}
}

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	float t = clamp(v_custom.x, 0.0, 1.0);
	float shape_id = v_custom.y;
	float seed = v_custom.z;
	vec2 p = (UV - vec2(0.5)) * 2.0;

	vec3 accent = v_color.rgb;
	float core_boost = clamp(v_color.a, 0.0, 1.0);
	vec3 dark_band = mix(accent * 0.36, shadow_tint, 0.55);
	vec3 spec_band = mix(accent * 1.45, highlight_color, 0.12 + core_boost * 0.62);

	if (shape_id < 0.5) {
		// 0: Asymmetric multi-lobed comic ink-splat burst with outer satellite ink flecks.
		// Snappy comic pop-in (0..0.22) then crisp shrink/collapse on exit.
		float life_scale = mix(0.68, 1.08, clamp(t / 0.22, 0.0, 1.0));
		life_scale *= mix(1.0, 0.32, smoothstep(0.55, 1.0, t));
		vec2 sp = p * 1.12 / max(life_scale, 0.08);
		float r = length(sp);
		float ang = atan(sp.y, sp.x);

		// 6-7 bold organic comic ink lobes + sharp splatter fingers.
		float lobe_a = 0.18 * sin(ang * 5.0 + seed * 1.7);
		float lobe_b = 0.13 * cos(ang * 7.0 - seed * 2.3);
		float lobe_c = 0.07 * sin(ang * 11.0 + seed * 3.1);
		float spike = pow(max(sin(ang * 3.0 + seed * 0.9), 0.0), 4.0) * 0.22;
		float blob_r = clamp(0.49 + lobe_a + lobe_b + lobe_c + spike, 0.24, 0.86);

		// 5 detached satellite ink droplets around the splash.
		float sat_field = 10.0;
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float a = seed + fi * 1.2566 + 0.35 * sin(seed * 2.0 + fi);
			float dist = 0.68 + 0.18 * fract(sin(fi * 17.3 + seed) * 43.1) + t * 0.16;
			float drop_r = mix(0.095, 0.055, fract(fi * 0.37 + seed * 0.13));
			vec2 center = vec2(cos(a), sin(a)) * dist;
			sat_field = min(sat_field, length(sp - center) - drop_r);
		}

		float main_sdf = r - blob_r;
		float sdf = min(main_sdf, sat_field);
		float ink_width = 0.095;
		if (sdf > ink_width) {
			discard;
		}

		// Comic halftone dissolve during final 35% of life.
		if (t > 0.65) {
			float dissolve = (t - 0.65) / 0.35;
			vec2 rot_fc = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / 6.0);
			float dot_d = length(fract(rot_fc) - vec2(0.5));
			if (dot_d < dissolve * 0.78 && sdf > -0.10) {
				discard;
			}
		}

		float is_ink = step(0.0, sdf);
		// Hard 2-band cel shading + directional highlight fleck.
		float inner_mask = 1.0 - step(-0.14, main_sdf);
		float hi_mask = (1.0 - step(-0.24, main_sdf)) * step(0.15, sp.y - sp.x * 0.55);
		vec3 col = mix(dark_band, accent, inner_mask);
		col = mix(col, spec_band, hi_mask * (0.55 + core_boost * 0.45));

		// Subtle 45-deg halftone dots in the outer crimson shadow band.
		vec2 ht = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / 5.5);
		float ht_dot = 1.0 - step(0.24, length(fract(ht) - vec2(0.5)));
		if (inner_mask < 0.5 && main_sdf < 0.0) {
			col = mix(col, ink_color, ht_dot * 0.55);
		}

		ALBEDO = mix(col, ink_color, is_ink);
	} else {
		// 1: Velocity-aligned comic ink droplet teardrop with bold #141012 outline.
		float y_norm = clamp(UV.y, 0.0, 1.0);
		float shrink = mix(1.0, 0.22, t * t);
		// Bulbous head near y=0.72, tapered tail toward y=0.05.
		float head_w = sin(pow(y_norm, 0.65) * PI) * 0.88 * shrink;
		float dx = abs(p.x);
		if (dx > head_w || y_norm < 0.04 || y_norm > 0.96) {
			discard;
		}
		float is_ink = max(step(head_w * 0.66, dx), max(step(y_norm, 0.14), step(0.88, y_norm)));
		float is_hi = (1.0 - step(head_w * 0.30, dx)) * step(0.55, y_norm) * (1.0 - step(0.80, y_norm));
		vec3 col = mix(accent, spec_band, is_hi * (0.45 + core_boost * 0.45));
		ALBEDO = mix(col, ink_color, is_ink);
	}

	ALPHA = 1.0;
}
