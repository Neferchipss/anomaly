shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

group_uniforms state;
uniform float highlighted : hint_range(0.0, 1.0) = 0.0;
uniform float queued : hint_range(0.0, 1.0) = 0.0; // thin brackets: next hook held for after this pull
uniform float pulse_time = 0.0;

group_uniforms colours;
uniform vec4 ink_color : source_color = vec4(0.0784, 0.0627, 0.0706, 1.0); // #141012 art bible ink
uniform vec4 idle_ring_color : source_color = vec4(0.9333, 0.9098, 0.8471, 1.0); // #eee8d8 warm chalk
uniform vec4 highlight_color : source_color = vec4(0.6157, 1.0, 0.2902, 1.0); // #9dff4a reserved acid green
uniform float highlight_boost : hint_range(1.0, 3.0) = 1.35;

group_uniforms layout;
uniform float view_z_offset : hint_range(0.0, 1.0) = 0.44;


float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}


void vertex() {
	vec3 world_center = MODEL_MATRIX[3].xyz;
	vec3 view_center = (VIEW_MATRIX * vec4(world_center, 1.0)).xyz;
	float scale_xy = length(MODEL_MATRIX[0].xyz);
	float dist = length(view_center);
	float safe_offset = min(view_z_offset, max(0.0, dist - 0.25));
	// Shift along the camera ray and scale proportionally so the billboard stays
	// dead-center over the 3D anchor with zero off-axis parallax at any FOV.
	float shrink = (dist > 0.001) ? ((dist - safe_offset) / dist) : 1.0;
	vec3 shifted_center = view_center * shrink;
	VERTEX = shifted_center + vec3(VERTEX.xy * scale_xy * shrink, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}


void fragment() {
	// Normalized [-1, 1] space across the 1.95 m billboard quad (1.0 = 0.975 m world radius).
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);

	// 1. Primary signifier ring (always shown when enabled) + 4 crisp cardinal ticks.
	float inner_radius = mix(0.41, 0.42, highlighted);
	float inner_half_w = mix(0.046, 0.054, highlighted);
	float d_ring = abs(r - inner_radius) - inner_half_w;

	vec2 q = abs(p);
	float tick_center = inner_radius + inner_half_w + 0.025;
	float d_tick_x = sd_box(q - vec2(tick_center, 0.0), vec2(0.045, 0.032));
	float d_tick_y = sd_box(q - vec2(0.0, tick_center), vec2(0.032, 0.045));
	float d_base_fill = min(d_ring, min(d_tick_x, d_tick_y));

	// 2. Highlight-only lock-on layer: rotating segmented outer ring + 4 diagonal corner brackets,
	// spaced cleanly beyond the inner ticks so each graphic tier has an unbroken ink border.
	float d_lock_fill = 10.0;
	if (highlighted > 0.01) {
		float pulse = 1.0 + 0.03 * sin(pulse_time * 5.0);
		float corner = (0.74 + 0.04 * (1.0 - highlighted)) * pulse;
		float arm_len = 0.24;
		float arm_half_t = 0.038;
		float arm_center = corner - (arm_len - arm_half_t) * 0.5;
		float arm_half_len = (arm_len + arm_half_t) * 0.5;
		float d_bh = sd_box(q - vec2(arm_center, corner), vec2(arm_half_len, arm_half_t));
		float d_bv = sd_box(q - vec2(corner, arm_center), vec2(arm_half_t, arm_half_len));
		float d_brackets = min(d_bh, d_bv);

		// Slowly rotating 4-segment arc ring centered cleanly between inner ticks (0.52) and brackets (0.74).
		float ang = pulse_time * 1.1;
		float ca = cos(ang);
		float sa = sin(ang);
		vec2 pr = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
		float theta = atan(pr.y, pr.x);
		float sector = abs(mod(theta + 0.785398, 1.570796) - 0.785398);
		float d_arc_band = abs(r - 0.65) - 0.028;
		float d_arc_cut = (sector - 0.34) * max(r, 0.2);
		float d_arcs = max(d_arc_band, d_arc_cut);

		d_lock_fill = min(d_brackets, d_arcs);
	}

	// Queued: four thin corner brackets only (thinner than the lock-on brackets), acid green.
	if (queued > 0.01 && highlighted < 0.5) {
		float qc = 0.74;
		float q_len = 0.22;
		float q_t = 0.016;
		float q_center = qc - (q_len - q_t) * 0.5;
		float q_half = (q_len + q_t) * 0.5;
		float d_qh = sd_box(q - vec2(q_center, qc), vec2(q_half, q_t));
		float d_qv = sd_box(q - vec2(qc, q_center), vec2(q_t, q_half));
		d_lock_fill = min(d_lock_fill, min(d_qh, d_qv));
	}

	float d_fill = min(d_base_fill, d_lock_fill);
	float ink_width = mix(0.034, 0.036, highlighted);
	float d_ink = d_fill - ink_width;

	float aa = max(fwidth(d_ink), 0.004);
	float ink_mask = smoothstep(aa, -aa, d_ink);
	if (ink_mask < 0.01) {
		discard;
	}
	float fill_mask = smoothstep(aa, -aa, d_fill);

	vec3 active_fill = mix(idle_ring_color.rgb, highlight_color.rgb * highlight_boost, highlighted);
	if (queued > 0.01 && highlighted < 0.5) {
		float on_bracket = step(0.0, d_base_fill - 0.02); // away from the base ring: bracket pixels
		active_fill = mix(active_fill, highlight_color.rgb, on_bracket * queued);
	}
	ALBEDO = mix(ink_color.rgb, active_fill, fill_mask);
	ALPHA = ink_mask;
}
