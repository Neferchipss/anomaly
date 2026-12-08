shader_type canvas_item;
render_mode unshaded, blend_mix;

// Comic-book grapple speed-lines screen overlay (#243).
// Layers (zero blur, zero chromatic aberration per kb/art-bible.md; straight-alpha Porter-Duff):
//   1. Subtle outer-corner 45-deg acid-green (#9dff4a) Ben-Day halftone kinetic flash on launch burst
//   2. Bold #141012 comic ink radial wedges ("shuchusen") + thin secondary ink needles
//   3. Reserved grapple acid-green (#9dff4a) kinetic velocity streaks dashing outward
//   4. High-speed warm comic chalk (#f4efe2) wind-shear highlight needles
// Center-screen aim inside `safe_radius` around (0.5, 0.5) is mathematically guaranteed 0.0 alpha.

group_uniforms grapple_state;
uniform float active_amount : hint_range(0.0, 2.5) = 0.0;
uniform float burst_amount : hint_range(0.0, 2.5) = 0.0;
uniform float sim_time = 0.0;
uniform float scroll_phase = 0.0;
uniform vec2 focus_uv = vec2(0.5, 0.5);

group_uniforms grapple_tuning;
uniform float safe_radius : hint_range(0.45, 0.90) = 0.62;
uniform float cadence_hz : hint_range(1.0, 60.0) = 18.0;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.90;
uniform float accent_strength : hint_range(0.0, 1.0) = 0.88;

group_uniforms comic_palette;
uniform vec3 ink_color : source_color = vec3(0.078431, 0.062745, 0.070588);
uniform vec3 grapple_color : source_color = vec3(0.615686, 1.0, 0.290196);
uniform vec3 wind_color : source_color = vec3(0.957, 0.937, 0.886);

const float TAU_VAL = 6.28318530718;
const float PI_VAL = 3.14159265359;
const float INV_SQRT2 = 0.70710678118;

float hash11(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Straight-alpha Porter-Duff "src over dst" keeps #141012 ink crisp over #9dff4a and chalk.
vec4 blend_over(vec4 src, vec4 dst) {
	float out_a = src.a + dst.a * (1.0 - src.a);
	vec3 out_rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(out_a, 0.0001);
	return vec4(out_rgb, out_a);
}

// 45-degree screen-space SDF Ben-Day halftone dots scaled to viewport height.
float halftone_dots(vec2 frag_xy, float viewport_h, float cell_at_1080, float density) {
	if (density <= 0.02) {
		return 0.0;
	}
	float cell_px = max(4.5, cell_at_1080 * (viewport_h / 1080.0));
	vec2 rot_xy = vec2(
		frag_xy.x * INV_SQRT2 - frag_xy.y * INV_SQRT2,
		frag_xy.x * INV_SQRT2 + frag_xy.y * INV_SQRT2
	);
	vec2 cell_uv = fract(rot_xy / cell_px) - vec2(0.5);
	float dist = length(cell_uv);
	float radius = clamp(density, 0.0, 1.0) * 0.50;
	float aa = max(fwidth(dist), 0.04);
	return smoothstep(radius + aa, radius - aa, dist);
}

// Procedural tapered polar comic speed lines with outward velocity dashing and clean retreat.
float speed_line_pass(
	float angle,
	float r_ellip,
	float sectors,
	float step_id,
	float seed,
	float min_tip,
	float max_tip,
	float base_half_width,
	float density_threshold,
	float tip_shift,
	float dash_amount,
	float dash_scroll
) {
	float norm_a = (angle + PI_VAL) / TAU_VAL;
	float scaled = norm_a * sectors;
	float sector_id = floor(scaled);
	float local_x = fract(scaled) - 0.5;

	float h_static = hash11(sector_id + seed * 23.1);
	float h_step = hash21(vec2(sector_id + seed * 9.7, step_id + seed * 17.3));
	float h_len = mix(h_static, h_step, 0.48);
	float h_on = mix(hash11(sector_id * 1.9 + seed * 43.0), h_step, 0.45);
	float h_w = hash11(sector_id * 2.7 + seed * 61.0);
	float h_phase = hash11(sector_id * 3.1 + seed * 11.9);

	float tip = mix(min_tip, max_tip, h_len) + tip_shift;
	tip = max(tip, safe_radius + 0.015);

	float span = max(1.44 - tip, 0.08);
	float prog = clamp((r_ellip - tip) / span, 0.0, 1.0);
	float half_w = base_half_width * mix(0.55, 1.35, h_w) * pow(prog, 1.18);

	float aa = max(fwidth(local_x), 0.010);
	float wedge = smoothstep(half_w + aa, half_w - aa, abs(local_x));
	float active_line = step(density_threshold, h_on);
	float tip_sharp = smoothstep(0.0, 0.04, prog);

	// Outward racing radial dash modulation so streaks visibly rush past the camera.
	float dash_wave = fract(r_ellip * 1.9 - dash_scroll * mix(0.85, 1.30, h_w) + h_phase);
	float dash_mask = mix(1.0, smoothstep(0.14, 0.24, dash_wave) * smoothstep(0.96, 0.84, dash_wave), dash_amount);

	return wedge * active_line * tip_sharp * dash_mask;
}

void fragment() {
	float total_signal = active_amount + burst_amount;
	if (total_signal <= 0.0005) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r_ellip = length(p);
		float r_box = max(abs(p.x), abs(p.y));
		float r_frame = mix(r_ellip, r_box, 0.22);

		// Strict center-aim protection around crosshair (0.0 alpha everywhere inside safe_radius).
		float center_clear = smoothstep(safe_radius, safe_radius + 0.025, r_ellip);
		if (center_clear <= 0.0005) {
			COLOR = vec4(0.0);
		} else {
			float vh = 1.0 / max(SCREEN_PIXEL_SIZE.y, 0.0001);
			float vw = 1.0 / max(SCREEN_PIXEL_SIZE.x, 0.0001);
			float aspect = vw / max(vh, 1.0);

			vec2 p_focus = (UV - focus_uv) * 2.0;
			vec2 p_aspect = vec2(p_focus.x * aspect, p_focus.y);
			float angle = atan(p_aspect.y, p_aspect.x);

			float act01 = clamp(active_amount, 0.0, 1.0);
			float brst01 = clamp(burst_amount, 0.0, 1.0);
			float envelope = clamp(max(act01, brst01 * 0.85), 0.0, 1.0);
			float intensity_boost = clamp(total_signal, 0.0, 1.6);

			// Stepped Spider-Verse comic cadence + smooth outward whip retreat on fade-out.
			float step_id = floor(sim_time * max(cadence_hz, 1.0));
			float retreat_shift = (1.0 - envelope) * 0.42 - brst01 * 0.055;

			vec4 out_col = vec4(0.0);

			// 1. Subtle outer-corner acid-green (#9dff4a) Ben-Day halftone kinetic flash on launch.
			if (brst01 > 0.01 || act01 > 0.25) {
				float corner_drive = clamp(brst01 * 0.90 + act01 * 0.28, 0.0, 1.0);
				float ht_density = smoothstep(1.04 - 0.06 * brst01, 1.30, r_frame) * corner_drive * 0.82;
				float ht_dots = halftone_dots(FRAGCOORD.xy, vh, 10.0, ht_density);
				float ht_a = clamp(ht_dots * 0.65 * accent_strength * envelope, 0.0, 0.72);
				out_col = blend_over(vec4(grapple_color, ht_a), out_col);
			}

			// 2. Bold #141012 comic ink hero speed wedges + fine ink needles.
			float sl_ink_hero = speed_line_pass(
				angle, r_ellip, 44.0, step_id, 1.0,
				0.68, 0.96, 0.20, 0.44 - 0.12 * brst01, retreat_shift, 0.35, scroll_phase
			);
			float sl_ink_fine = speed_line_pass(
				angle, r_ellip, 92.0, step_id, 4.0,
				0.72, 1.02, 0.13, 0.52 - 0.10 * brst01, retreat_shift, 0.55, scroll_phase * 1.25
			);
			float ink_a = clamp(
				max(sl_ink_hero * 0.94, sl_ink_fine * 0.86) * ink_strength * clamp(intensity_boost, 0.0, 1.0) * envelope,
				0.0,
				0.95
			);
			out_col = blend_over(vec4(ink_color, ink_a), out_col);

			// 3. Acid-green (#9dff4a) kinetic velocity streaks racing outward.
			float sl_green = speed_line_pass(
				angle, r_ellip, 64.0, step_id, 2.0,
				0.65, 0.92, 0.17, 0.48 - 0.14 * brst01, retreat_shift, 0.65, scroll_phase * 1.15
			);
			float green_a = clamp(
				sl_green * accent_strength * clamp(intensity_boost, 0.0, 1.15) * envelope * 0.92,
				0.0,
				0.94
			);
			out_col = blend_over(vec4(grapple_color, green_a), out_col);

			// 4. High-speed warm comic chalk (#f4efe2) wind-shear highlight needles.
			float sl_wind = speed_line_pass(
				angle, r_ellip, 108.0, step_id, 7.0,
				0.66, 0.96, 0.11, 0.58 - 0.18 * brst01, retreat_shift, 0.72, scroll_phase * 1.45
			);
			float wind_a = clamp(
				sl_wind * (0.58 + 0.38 * brst01) * clamp(intensity_boost, 0.0, 1.1) * envelope,
				0.0,
				0.92
			);
			out_col = blend_over(vec4(wind_color, wind_a), out_col);

			// Thin crisp acid-green outer corner accent trim during active flight / burst.
			float rim_trim = smoothstep(0.972, 0.994, r_box) * smoothstep(1.06, 1.24, r_ellip);
			float rim_a = clamp(rim_trim * (0.35 + 0.45 * brst01) * accent_strength * envelope, 0.0, 0.75);
			out_col = blend_over(vec4(grapple_color, rim_a), out_col);

			// Final strict center-aim clear mask.
			out_col.a = clamp(out_col.a * center_clear, 0.0, 0.96);
			COLOR = out_col;
		}
	}
}
