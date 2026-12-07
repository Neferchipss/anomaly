shader_type canvas_item;
render_mode unshaded, blend_mix;

// Comic-book Rage power-spike screen overlay.
// Layers (zero blur, zero chromatic aberration per kb/art-bible.md):
//   1. Signal-red (#ff2d3a) perimeter rim & 45-deg halftone stipple (subtle pulse when approaching 100%, bold when active)
//   2. Spider-Verse procedural polar speed lines (tapered signal-red streaks + bold #141012 ink wedges, stepped cadence)
//   3. Hand-inked outer comic frame (#141012) with 45-deg SDF halftone dot transition
//   4. Activation surge burst highlight along outer speed needles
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
uniform vec3 burst_highlight_color : source_color = vec3(1.0, 0.72, 0.74);

const float TAU_VAL = 6.28318530718;
const float PI_VAL = 3.14159265359;
const float INV_SQRT2 = 0.70710678118;

float hash11(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// 45-degree screen-space SDF halftone dot mask scaled to viewport height.
float halftone_dots(vec2 frag_xy, float viewport_h, float cell_at_1080, float density) {
	float cell_px = max(3.5, cell_at_1080 * (viewport_h / 1080.0));
	vec2 rot_xy = vec2(
		frag_xy.x * INV_SQRT2 - frag_xy.y * INV_SQRT2,
		frag_xy.x * INV_SQRT2 + frag_xy.y * INV_SQRT2
	);
	vec2 cell_uv = fract(rot_xy / cell_px) - vec2(0.5);
	float dist = length(cell_uv);
	float radius = clamp(density, 0.0, 1.0) * 0.56;
	float aa = max(fwidth(dist), 0.035);
	return smoothstep(radius + aa, radius - aa, dist);
}

// Procedural tapered polar comic speed lines ("shuchusen") anchored to the outer frame.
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

	// Blend persistent anchor hash with stepped-cadence hash so lines crackle rather than teleport randomly.
	float h_static = hash11(sector_id + seed * 19.3);
	float h_step = hash21(vec2(sector_id + seed * 7.1, step_id + seed * 13.7));
	float h_len = mix(h_static, h_step, 0.55);
	float h_on = mix(hash11(sector_id * 1.7 + seed * 41.0), h_step, 0.45);
	float h_w = hash11(sector_id * 2.3 + seed * 59.0);

	float tip = mix(min_tip, max_tip, h_len) - burst_reach;
	tip = max(tip, safe_radius);

	float span = max(1.42 - tip, 0.06);
	float prog = clamp((r_ellip - tip) / span, 0.0, 1.0);
	float half_w = base_half_width * mix(0.65, 1.35, h_w) * pow(prog, 1.35);

	float aa = max(fwidth(local_x), 0.012);
	float wedge = smoothstep(half_w + aa, half_w - aa, abs(local_x));
	float active_line = step(density_threshold, h_on);
	float tip_fade = smoothstep(0.0, 0.06, prog);
	return wedge * active_line * tip_fade;
}

void fragment() {
	float total_signal = ready_amount + active_amount + burst_amount;
	if (total_signal <= 0.0005) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r_ellip = length(p);
		float r_box = max(abs(p.x), abs(p.y));
		float r_frame = mix(r_ellip, r_box, 0.28);

		// Strict center-aim protection: 0.0 alpha everywhere inside `safe_radius`.
		float center_clear = smoothstep(safe_radius, safe_radius + 0.035, r_ellip);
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

			// Hand-inked organic angular contour wobble for comic border edges.
			float ink_wobble = 0.024 * sin(angle * 7.0 + 1.1)
				+ 0.014 * sin(angle * 13.0 - 0.8)
				+ 0.008 * cos(angle * 23.0 + 2.4);
			float r_inked = r_frame + ink_wobble;

			// --- LAYER 1: Pre-ready subtle signal-red perimeter pulse (approaching 100%) ---
			float ready_rim_ramp = smoothstep(0.84 - 0.07 * rdy, 1.18, r_inked);
			float ready_dots = halftone_dots(FRAGCOORD.xy, vh, 8.0, ready_rim_ramp * 0.92);
			float ready_solid = smoothstep(0.97 - 0.04 * rdy, 1.06, r_inked);
			float ready_red_mask = max(ready_solid * 0.72, ready_dots * ready_rim_ramp * 0.85)
				* clamp(rdy * 1.9, 0.0, 0.78) * (1.0 - act01 * 0.85);
			float ready_ink_corner = smoothstep(1.06, 1.24, r_inked)
				* clamp(rdy * 1.15, 0.0, 0.55) * (1.0 - act01);

			// --- LAYER 2: Active Rage signal-red comic energy border & halftone band ---
			float active_red_outer = smoothstep(0.84 - 0.06 * act01 - 0.03 * brst, 1.01, r_inked);
			float active_red_ht_ramp = smoothstep(0.68 - 0.04 * brst, 0.96, r_inked);
			float active_red_dots = halftone_dots(FRAGCOORD.xy, vh, 7.0, active_red_ht_ramp * 0.95);
			float active_red_band = max(active_red_outer * 0.88, active_red_dots * active_red_ht_ramp * 0.78)
				* act01 * red_strength;

			// Sharp bright red comic outline kissing the inside edge of the solid ink border.
			float ink_edge_pos = 1.03 - 0.07 * act01 - 0.025 * brst;
			float inner_red_flash = smoothstep(ink_edge_pos - 0.065, ink_edge_pos - 0.012, r_inked)
				* (1.0 - smoothstep(ink_edge_pos + 0.005, ink_edge_pos + 0.045, r_inked))
				* act01 * (0.75 + 0.45 * brst);

			// --- LAYER 3: Spider-Verse radial speed lines (stepped comic cadence) ---
			float step_id = floor(sim_time * max(speedline_cadence_hz, 1.0));
			float burst_reach = brst * 0.055;
			float sl_drive = clamp(act01 * speedline_intensity + brst * 0.45, 0.0, 1.5);

			// Subtle short edge-ticks in ready state to telegraph incoming power spike.
			float ready_ticks = speed_line_pass(
				angle, r_ellip, 52.0, floor(sim_time * 8.0), 3.0,
				0.92, 1.08, 0.14, 0.62, 0.0
			) * clamp(rdy * 1.25, 0.0, 0.50) * (1.0 - act01);

			// Coarse hero ink wedges (#141012) punching inward from the corners & frame.
			float sl_ink_hero = speed_line_pass(
				angle, r_ellip, 36.0, step_id, 1.0,
				0.73, 0.98, 0.24, 0.46 - 0.10 * brst, burst_reach
			) * clamp(sl_drive, 0.0, 1.0);

			// Medium vivid signal-red speed wedges (#ff2d3a).
			float sl_red_med = speed_line_pass(
				angle, r_ellip, 68.0, step_id, 2.0,
				0.66, 0.94, 0.19, 0.44 - 0.12 * brst, burst_reach
			) * clamp(sl_drive, 0.0, 1.0);

			// Fine electric red / hot coral highlight needles.
			float sl_red_fine = speed_line_pass(
				angle, r_ellip, 118.0, step_id, 4.0,
				0.64, 0.91, 0.13, 0.56 - 0.16 * brst, burst_reach
			) * clamp(sl_drive, 0.0, 1.0);

			// --- LAYER 4: Heavy outer comic ink vignette (#141012) + 45-deg ink halftones ---
			float ink_solid = smoothstep(ink_edge_pos - 0.018, ink_edge_pos + 0.018, r_inked);
			float ink_ht_ramp = smoothstep(0.84 - 0.04 * act01, ink_edge_pos + 0.04, r_inked);
			float ink_dots = halftone_dots(FRAGCOORD.xy, vh, 6.5, ink_ht_ramp * 0.88);
			float active_ink_mask = max(ink_solid, ink_dots * ink_ht_ramp * 0.82) * act01 * ink_strength;

			// --- COMPOSITE (sharp comic layering: red energy + red streaks under bold dark ink wedges) ---
			vec3 col = rage_color;
			float alpha = 0.0;

			// 1. Signal-red base rim & halftone stipple (ready + active).
			float red_base_a = clamp(max(ready_red_mask, active_red_band), 0.0, 0.92);
			alpha = red_base_a;

			// 2. Signal-red & electric burst speed lines.
			float red_streaks_a = clamp(
				max(ready_ticks, max(sl_red_med * 0.92, sl_red_fine * 0.85)) * red_strength,
				0.0,
				0.96
			);
			vec3 streak_col = mix(
				rage_color,
				burst_highlight_color,
				clamp(sl_red_fine * (0.28 + 0.55 * brst) + inner_red_flash * 0.35, 0.0, 0.85)
			);
			col = mix(col, streak_col, clamp(red_streaks_a + inner_red_flash * 0.65, 0.0, 1.0));
			alpha = max(alpha, max(red_streaks_a, inner_red_flash * 0.90));

			// 3. Bold comic ink frame, ink halftones & hero ink speed wedges (#141012).
			float ink_total_a = clamp(
				max(ready_ink_corner, max(active_ink_mask, sl_ink_hero * ink_strength * 0.92)),
				0.0,
				0.96
			);
			// Keep a sharp red rim visible around hero ink spikes so they read comic-electric.
			col = mix(col, ink_color, clamp(ink_total_a * 0.95, 0.0, 0.96));
			alpha = max(alpha, ink_total_a);

			// 4. Top-pass electric signal-red inner glint during activation spike (cuts across outer ink).
			float surge_spark_a = sl_red_fine * (0.35 + 0.55 * brst) * act01 * red_strength;
			vec3 spark_col = mix(rage_color, burst_highlight_color, 0.45 * brst);
			col = mix(col, spark_col, clamp(surge_spark_a, 0.0, 0.9));
			alpha = max(alpha, surge_spark_a);

			// Apply strict center-screen safe zone clamp.
			alpha = clamp(alpha * center_clear, 0.0, 0.98);
			COLOR = vec4(col, alpha);
		}
	}
}
