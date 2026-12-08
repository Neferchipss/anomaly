shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Expanding comic shockwave ring for explosions (Hi-Fi RUSH / Borderlands 3 style).
// Sized by blast `radius` so the expanding outer ink ring telegraphs the exact blast reach.
//
// INSTANCE_CUSTOM:
//   x = normalized lifetime t (0..1)
//   y = ring kind (0.0 = ground radius ring with radial ticks, 1.0 = angled kinetic ring)
//   z = per-ring rotation seed (radians)
//   w = active flag (>0.5 visible)

group_uniforms shockring_colors;
uniform vec3 core_color : source_color = vec3(1.0, 0.960, 0.820);  // #fff5d1 hot cream core
uniform vec3 rim_color : source_color = vec3(1.0, 0.500, 0.110);   // #ff801c vivid comic orange
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071); // #141012 art-bible ink
uniform float core_boost : hint_range(1.0, 1.8) = 1.32;
uniform float rim_boost : hint_range(1.0, 1.6) = 1.15;
uniform float halftone_cell_px : hint_range(3.0, 12.0) = 5.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	float t = clamp(v_custom.x, 0.0, 1.0);
	float kind = v_custom.y;
	float seed = v_custom.z;

	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Fast cubic ease-out radial expansion right to the edge of the blast radius quad.
	float ease_out = 1.0 - pow(1.0 - t, 3.0);
	float jagged = sin(ang * 12.0 + seed) * 0.015 + sin(ang * 23.0 - seed * 1.4) * 0.008;
	float ring_r = mix(0.16, 0.88, ease_out) + jagged * (1.0 - t * 0.5);

	// Bold graphic ring that tapers crisply as it hits full blast radius.
	float half_w = mix(0.095, 0.010, t) * mix(1.0, 0.70, kind);
	float ink_pad = mix(0.036, 0.014, t);
	float dist_ring = abs(r - ring_r);

	// Clean 45-degree Ben-Day halftone dissolve in the final 28% of life (no floating stripe fragments).
	if (t > 0.72) {
		float scale_px = max(VIEWPORT_SIZE.y / 1080.0, 0.5);
		vec2 rot_p = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / (halftone_cell_px * scale_px));
		float dot_d = length(fract(rot_p) - vec2(0.5));
		float erode = clamp((t - 0.72) / 0.28, 0.0, 1.0);
		if (dot_d > (1.0 - erode) * 0.74) {
			discard;
		}
	}

	// Inner radial comic speed ticks trailing slightly behind the primary ground shock ring.
	bool in_ring = dist_ring <= half_w + ink_pad;
	bool in_tick = false;
	if (!in_ring && kind < 0.5 && t < 0.65) {
		float tick_band = abs(r - (ring_r - half_w * 2.15));
		float tick_sector = abs(sin(ang * 18.0 + seed * 2.0));
		if (tick_band < 0.030 * (1.0 - t) && tick_sector > 0.88) {
			in_tick = true;
		}
	}

	if (!in_ring && !in_tick) {
		discard;
	}

	if (in_tick) {
		ALBEDO = ink_color;
	} else {
		float is_ink = step(half_w, dist_ring);
		float is_core = 1.0 - step(half_w * mix(0.48, 0.20, t), dist_ring);
		vec3 fill = mix(rim_color * rim_boost, core_color * core_boost, is_core);
		ALBEDO = mix(fill, ink_color, is_ink);
	}
	ALPHA = 1.0;
}
