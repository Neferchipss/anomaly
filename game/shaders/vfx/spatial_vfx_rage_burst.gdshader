shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Rage Burst ground shockwave (#1150): an inked ring with a dust skirt behind it, and ink-splat floor cracks.
// Lay the quad flat on the floor; its half-width is `radius / 0.92`, so the ring ends exactly on the real radius.
// Hard cel bands, #141012 ink edges, 45-degree halftone dissolve. `t` (0..1) is driven by the effect script.
//   shape 0 = ring + dust skirt     shape 1 = floor cracks (grow fast, linger, erode late)

group_uniforms look;
uniform int shape = 0;
uniform float t : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ring_color : source_color = vec3(1.0, 0.176, 0.227);   // Rage red #ff2d3a
uniform vec3 core_color : source_color = vec3(1.0, 0.957, 0.831);   // hot cream #fff4d4
uniform vec3 dust_lit : source_color = vec3(0.949, 0.835, 0.604);   // pale sand #f2d59a
uniform vec3 dust_shade : source_color = vec3(0.827, 0.667, 0.416); // sand shadow #d3aa6a
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);  // #141012
uniform float seed = 0.0;
uniform int crack_count : hint_range(6, 16) = 12;
uniform float halftone_cell_px : hint_range(3.0, 12.0) = 5.0;
uniform float erode_start : hint_range(0.3, 0.95) = 0.6;

float hash11(float x) {
	return fract(sin(x * 127.1 + seed * 31.7) * 43758.5453);
}

float halftone_erode(vec2 frag, float view_h, float amount) {
	float scale_px = max(view_h / 1080.0, 0.5);
	vec2 rot = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (frag / (halftone_cell_px * scale_px));
	return length(fract(rot) - vec2(0.5)) - (1.0 - amount) * 0.74;
}

void fragment() {
	float tt = clamp(t, 0.0, 1.0);
	if (tt > erode_start) {
		float amt = clamp((tt - erode_start) / (1.0 - erode_start), 0.0, 1.0);
		if (halftone_erode(FRAGCOORD.xy, VIEWPORT_SIZE.y, amt) > 0.0) {
			discard;
		}
	}
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	vec3 col = ink_color;
	bool inside = false;

	if (shape == 0) {
		float ease_out = 1.0 - pow(1.0 - tt, 3.0);
		float ring_r = mix(0.10, 0.92, ease_out) + sin(ang * 11.0 + seed) * 0.010 * (1.0 - tt);
		float half_w = mix(0.075, 0.016, tt);
		float ink_w = mix(0.030, 0.013, tt);
		float d = abs(r - ring_r);
		// dust skirt: scalloped puffs trailing behind the ring, two flat bands, inked edge
		float skirt_len = mix(0.10, 0.34, ease_out) * (1.0 - tt * 0.55);
		float scallop = 0.5 + 0.5 * sin(ang * 14.0 + seed * 2.0) * sin(ang * 5.0 - seed);
		float behind = ring_r - r;
		float skirt_edge = skirt_len * mix(0.55, 1.0, scallop);
		if (d <= half_w + ink_w) {
			inside = true;
			if (d <= half_w) {
				col = d <= half_w * 0.42 ? core_color : ring_color;
			}
		} else if (behind > 0.0 && behind <= skirt_edge) {
			inside = true;
			if (behind < skirt_edge - 0.022) {
				col = behind < skirt_edge * 0.45 ? dust_lit : dust_shade;
			}
		}
	} else {
		// cracks: jagged tapering lines from the centre; the inked splat blob sits where they meet
		float grow = 1.0 - pow(1.0 - clamp(tt * 5.0, 0.0, 1.0), 2.0);
		if (r < 0.10 * grow + 0.012 * sin(ang * 7.0 + seed)) {
			inside = true;
		}
		for (int i = 0; i < 16; i++) {
			if (i >= crack_count) {
				break;
			}
			float fi = float(i);
			float a = (fi + hash11(fi) * 0.7) / float(crack_count) * 6.2831853;
			float len = mix(0.45, 0.88, hash11(fi + 9.0)) * grow;
			if (r > len || r < 0.04) {
				continue;
			}
			float da = ang - a;
			da = atan(sin(da), cos(da));
			// angular zig-zag (triangle wave) so the cracks read as splintered stone, not roots
			float wob = (abs(fract(r * 7.0 + hash11(fi + 3.0)) - 0.5) - 0.25) * 0.07;
			float dist = abs(da * r + wob);
			float width = mix(0.034, 0.004, r / max(len, 0.01));
			if (dist < width) {
				inside = true;
				col = dist < width * 0.42 ? ring_color : ink_color;
			}
		}
	}

	if (!inside) {
		discard;
	}
	ALBEDO = col;
	ALPHA = 1.0;
}
