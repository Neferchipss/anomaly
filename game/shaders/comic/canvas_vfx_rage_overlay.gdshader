shader_type canvas_item;
render_mode unshaded, blend_mix;

// Comic-book Rage power-spike screen overlay.
// Layers (zero blur, zero chromatic aberration per kb/art-bible.md; true Porter-Duff compositing):
//   1. Signal-red (#ff2d3a) perimeter rim & crisp 45-deg Ben-Day halftone dot band (dot-size gradient, not blurry fog)
//   2. Spider-Verse radial speed lines (#ff2d3a energy streaks + bold #141012 hero ink wedges, stepped 15 Hz cadence)
//   3. Corner-weighted #141012 comic ink vignette + 45-deg ink halftone transition
//   4. Top-pass electric signal-red / hot-coral burst needles cutting across the outer ink corners
// Center-screen aim inside `safe_radius` is mathematically guaranteed 0.0 alpha.

group_uniforms rage_state;
uniform float ready_amount : hint_range(0.0, 1.0) = 0.0;
uniform float active_amount : hint_range(0.0, 1.5) = 0.0;
uniform float burst_amount : hint_range(0.0, 1.0) = 0.0;
uniform float sim_time = 0.0;
uniform float pulse_phase_ready = 0.0;
uniform float pulse_phase_active = 0.0;

group_uniforms rage_tuning;
uniform float safe_radius : hint_range(0.35, 0.90) = 0.62;
uniform float ready_pulse_amp : hint_range(0.0, 1.0) = 0.30;
uniform float active_pulse_amp : hint_range(0.0, 1.0) = 0.14;
uniform float speedline_intensity : hint_range(0.0, 1.5) = 0.95;
uniform float speedline_cadence_hz : hint_range(1.0, 60.0) = 15.0;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.88;
uniform float red_strength : hint_range(0.0, 1.0) = 0.95;

group_uniforms comic_palette;
uniform vec3 ink_color : source_color = vec3(0.078431, 0.062745, 0.070588);
uniform vec3 rage_color : source_color = vec3(1.0, 0.176471, 0.227451);
uniform vec3 burst_highlight_color : source_color = vec3(1.0, 0.80, 0.82);

const float TAU_VAL = 6.28318530718;
const float PI_VAL = 3.14159265359;
const float INV_SQRT2 = 0.70710678118;

float hash11(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Straight-alpha Porter-Duff "src over dst" keeps #141012 ink crisp and #ff2d3a vivid (zero muddy blending).
vec4 blend_over(vec4 src, vec4 dst) {
	float out_a = src.a + dst.a * (1.0 - src.a);
	vec3 out_rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(out_a, 0.0001);
	return vec4(out_rgb, out_a);
}

// 45-degree screen-space SDF Ben-Day halftone dot mask scaled to viewport height.
// Dots graduate strictly in radius (crisp binary-like circles, not blurry airbrush).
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
	float radius = clamp(density, 0.0, 1.0) * 0.54;
	float aa = max(fwidth(dist), 0.04);
	return smoothstep(radius + aa, radius - aa, dist);
}

// Procedural tapered polar comic speed lines ("shuchusen") anchored to the outer border.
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
	float burst_reach
) {
	float norm_a = (angle + PI_VAL) / TAU_VAL;
	float scaled = norm_a * sectors;
	float sector_id = floor(scaled);
	float local_x = fract(scaled) - 0.5;

	// Blend persistent anchor hash with stepped-cadence hash so lines crackle in place.
	float h_static = hash11(sector_id + seed * 19.3);
	float h_step = hash21(vec2(sector_id + seed * 7.1, step_id + seed * 13.7));
	float h_len = mix(h_static, h_step, 0.50);
	float h_on = mix(hash11(sector_id * 1.7 + seed * 41.0), h_step, 0.40);
	float h_w = hash11(sector_id * 2.3 + seed * 59.0);

	float tip = mix(min_tip, max_tip, h_len) - burst_reach;
	tip = max(tip, safe_radius + 0.01);

	float span = max(1.42 - tip, 0.08);
	float prog = clamp((r_ellip - tip) / span, 0.0, 1.0);
	// Crisp tapered needle widening toward the screen edge.
	float half_w = base_half_width * mix(0.60, 1.40, h_w) * pow(prog, 1.25);

	float aa = max(fwidth(local_x), 0.010);
	float wedge = smoothstep(half_w + aa, half_w - aa, abs(local_x));
	float active_line = step(density_threshold, h_on);
	float tip_sharp = smoothstep(0.0, 0.035, prog);
	return wedge * active_line * tip_sharp;
}

void fragment() {
	float total_signal = ready_amount + active_amount + burst_amount;
	if (total_signal <= 0.0005) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r_ellip = length(p);
		float r_box = max(abs(p.x), abs(p.y));
		// Corner-weighted metric: stays tight on left/right aim band, bold in the 4 corners.
		float r_frame = mix(r_ellip, r_box, 0.20);

		// Strict center-aim protection: 0.0 alpha everywhere inside `safe_radius`.
		float center_clear = smoothstep(safe_radius, safe_radius + 0.025, r_ellip);
		if (center_clear <= 0.0005) {
			COLOR = vec4(0.0);
		} else {
			float vh = 1.0 / max(SCREEN_PIXEL_SIZE.y, 0.0001);
			float vw = 1.0 / max(SCREEN_PIXEL_SIZE.x, 0.0001);
			float aspect = vw / max(vh, 1.0);

			vec2 p_aspect = vec2(p.x * aspect, p.y);
			float angle = atan(p_aspect.y, p_aspect.x);

			// Heartbeat pulses (continuous smooth modulation).
			float ready_wave = 1.0 - ready_pulse_amp * (0.5 - 0.5 * sin(pulse_phase_ready));
			float active_wave = 1.0 + active_pulse_amp * sin(pulse_phase_active);

			float rdy = clamp(ready_amount * ready_wave, 0.0, 1.0);
			float act = clamp(active_amount * active_wave, 0.0, 1.5);
			float act01 = clamp(act, 0.0, 1.0);
			float brst = clamp(burst_amount, 0.0, 1.0);

			// Subtle hand-inked micro-tooth (no puffy sinusoidal blob wobble).
			float ink_tooth = 0.006 * sin(angle * 19.0 + 1.3)
				+ 0.004 * cos(angle * 37.0 - 0.7);
			float r_inked = r_frame + ink_tooth;

			float step_id = floor(sim_time * max(speedline_cadence_hz, 1.0));
			float burst_reach = brst * 0.06;
			float sl_drive = clamp(act01 * speedline_intensity + brst * 0.45, 0.0, 1.35);

			vec4 out_col = vec4(0.0);

			// =====================================================================
			// PASS 1: PRE-READY SUBTLE EDGE PULSE (approaching 100% Rage)
			// Graphic comic halftone dots + crisp edge ticks (never blurry red fog).
			// =====================================================================
			float ready_vis = clamp(rdy * 2.2, 0.0, 0.92) * (1.0 - act01);
			if (ready_vis > 0.001) {
				// Crisp 45-deg red halftone dot fringe anchored in corners & outer rim.
				float ready_dot_density = smoothstep(0.90 - 0.05 * rdy, 1.24, r_inked) * (0.45 + 0.50 * ready_vis);
				float ready_dots = halftone_dots(FRAGCOORD.xy, vh, 10.5, ready_dot_density);
				// Thin crisp signal-red comic edge trim on the outermost screen border.
				float ready_trim = smoothstep(0.955, 0.985, r_box) * 0.85;
				float ready_red_a = clamp(max(ready_dots * 0.82, ready_trim) * ready_vis * red_strength, 0.0, 0.82);
				out_col = blend_over(vec4(rage_color, ready_red_a), out_col);

				// Short pulsing comic ticks around the outer border telegraphing incoming power spike.
				float ready_red_ticks = speed_line_pass(
					angle, r_ellip, 56.0, floor(sim_time * 9.0), 3.0,
					0.92, 1.12, 0.16, 0.58, 0.0
				) * ready_vis * red_strength * 0.88;
				out_col = blend_over(vec4(rage_color, ready_red_ticks), out_col);

				// Tight comic-ink corner accent ticks so it reads comic-book even at 90%.
				float ready_ink_ticks = speed_line_pass(
					angle, r_ellip, 38.0, floor(sim_time * 6.0), 5.0,
					0.98, 1.16, 0.17, 0.60, 0.0
				) * ready_vis * ink_strength * 0.85;
				float ready_ink_corner = smoothstep(1.16, 1.32, r_inked) * ready_vis * ink_strength * 0.72;
				out_col = blend_over(vec4(ink_color, max(ready_ink_ticks, ready_ink_corner)), out_col);
			}

			// =====================================================================
			// PASS 2: ACTIVE RAGE POWER SPIKE (comic red border + ink + speed lines)
			// =====================================================================
			if (act01 > 0.001 || brst > 0.001) {
				float act_e = max(act01, brst * 0.65);

				// 2a. Signal-red Ben-Day halftone dot band (crisp graphic dot ramp, zero muddy fog).
				float red_ht_density = smoothstep(0.78 - 0.04 * brst, 1.06, r_inked);
				float red_dots = halftone_dots(FRAGCOORD.xy, vh, 9.5, red_ht_density * 0.96);
				// Solid vivid #ff2d3a signal-red frame strip along the outer perimeter.
				float red_solid_rim = smoothstep(0.95 - 0.03 * brst, 1.01, r_inked);
				float red_band_a = clamp(max(red_solid_rim * 0.94, red_dots * 0.88) * act_e * red_strength, 0.0, 0.96);
				out_col = blend_over(vec4(rage_color, red_band_a), out_col);

				// 2b. Medium vivid signal-red speed wedges shooting inward toward the safe ring.
				float sl_red_med = speed_line_pass(
					angle, r_ellip, 64.0, step_id, 2.0,
					0.68, 0.94, 0.21, 0.42 - 0.12 * brst, burst_reach
				) * clamp(sl_drive, 0.0, 1.0) * red_strength;
				out_col = blend_over(vec4(rage_color, clamp(sl_red_med * 0.95, 0.0, 0.96)), out_col);

				// 2c. Crisp corner-weighted #141012 comic ink frame + ink halftone transition.
				// Kept tight to the outer corners/edges so the horizontal aim band stays wide open.
				float ink_edge = 1.11 - 0.04 * act01 - 0.02 * brst;
				float ink_solid = smoothstep(ink_edge - 0.015, ink_edge + 0.015, r_inked);
				float ink_ht_density = smoothstep(ink_edge - 0.16, ink_edge + 0.03, r_inked);
				float ink_dots = halftone_dots(FRAGCOORD.xy, vh, 7.5, ink_ht_density * 0.92);
				float ink_frame_a = clamp(max(ink_solid, ink_dots * 0.90) * act_e * ink_strength, 0.0, 0.96);
				out_col = blend_over(vec4(ink_color, ink_frame_a), out_col);

				// 2d. Bold hero #141012 comic ink speed-line wedges (Spider-Verse shuchusen).
				// Sharp dark ink spikes punching inward over the red halftone band for punchy graphic contrast.
				float sl_ink_hero = speed_line_pass(
					angle, r_ellip, 38.0, step_id, 1.0,
					0.70, 0.96, 0.23, 0.44 - 0.10 * brst, burst_reach
				) * clamp(sl_drive, 0.0, 1.0) * ink_strength;
				// Secondary sharper thin ink needles between hero wedges.
				float sl_ink_thin = speed_line_pass(
					angle, r_ellip, 86.0, step_id, 7.0,
					0.74, 1.00, 0.14, 0.56 - 0.10 * brst, burst_reach * 0.7
				) * clamp(sl_drive, 0.0, 1.0) * ink_strength;
				float ink_spikes_a = clamp(max(sl_ink_hero * 0.96, sl_ink_thin * 0.90), 0.0, 0.96);
				out_col = blend_over(vec4(ink_color, ink_spikes_a), out_col);

				// 2e. Top-pass electric signal-red & hot-coral burst needles cutting over the outer ink!
				// Keeps corners crackling with Rage red (#ff2d3a) instead of flat black.
				float sl_red_electric = speed_line_pass(
					angle, r_ellip, 96.0, step_id, 4.0,
					0.66, 0.94, 0.14, 0.54 - 0.16 * brst, burst_reach
				) * clamp(sl_drive, 0.0, 1.0) * red_strength;
				vec3 electric_col = mix(rage_color, burst_highlight_color, clamp(0.18 + 0.55 * brst, 0.0, 0.78));
				out_col = blend_over(vec4(electric_col, clamp(sl_red_electric * 0.92, 0.0, 0.95)), out_col);

				// Thin crisp signal-red inner comic-panel outline right along the outermost border rim.
				float rim_electric = smoothstep(0.965, 0.988, r_box) * act_e * (0.55 + 0.45 * brst) * red_strength;
				out_col = blend_over(vec4(rage_color, clamp(rim_electric, 0.0, 0.85)), out_col);
			}

			// Enforce strict center-screen safe zone (0.0 alpha inside `safe_radius`).
			out_col.a = clamp(out_col.a * center_clear, 0.0, 0.98);
			COLOR = out_col;
		}
	}
}
