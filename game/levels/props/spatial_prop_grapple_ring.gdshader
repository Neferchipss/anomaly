shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

group_uniforms state;
uniform float highlighted : hint_range(0.0, 1.0) = 0.0;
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
	float safe_offset = min(view_z_offset, max(0.0, -view_center.z - 0.15));
	VERTEX = view_center + vec3(VERTEX.xy * scale_xy, safe_offset);
	NORMAL = vec3(0.0, 0.0, 1.0);
}


void fragment() {
	// Normalized [-1, 1] space across the 1.8 m billboard quad (1.0 = 0.9 m world radius).
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);

	// 1. Primary signifier ring (always shown when enabled) + 4 cardinal mechanical ticks.
	float inner_radius = mix(0.45, 0.47, highlighted);
	float inner_half_w = mix(0.052, 0.065, highlighted);
	float d_ring = abs(r - inner_radius) - inner_half_w;

	vec2 q = abs(p);
	// Symmetric cardinal teeth on the outer edge of the primary ring (0, 90, 180, 270 deg).
	float d_tick_x = sd_box(q - vec2(inner_radius + inner_half_w + 0.04, 0.0), vec2(0.055, 0.038));
	float d_tick_y = sd_box(q - vec2(0.0, inner_radius + inner_half_w + 0.04), vec2(0.038, 0.055));
	float d_base_fill = min(d_ring, min(d_tick_x, d_tick_y));

	// 2. Highlight-only lock-on layer: rotating segmented outer ring + 4 diagonal corner brackets.
	float d_lock_fill = 10.0;
	if (highlighted > 0.01) {
		float pulse = 1.0 + 0.035 * sin(pulse_time * 5.0);
		float corner = (0.68 + 0.04 * (1.0 - highlighted)) * pulse;
		float arm_len = 0.25;
		float arm_half_t = 0.042;
		float d_bh = sd_box(q - vec2(corner - arm_len * 0.5, corner), vec2(arm_len * 0.5, arm_half_t));
		float d_bv = sd_box(q - vec2(corner, corner - arm_len * 0.5), vec2(arm_half_t, arm_len * 0.5));
		float d_brackets = min(d_bh, d_bv);

		// Slowly rotating 4-segment arc ring between inner ring and corner brackets.
		float ang = pulse_time * 1.1;
		float ca = cos(ang);
		float sa = sin(ang);
		vec2 pr = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
		float theta = atan(pr.y, pr.x);
		// 4 symmetric sectors (mod PI/2), leave clear gaps so rotation reads clearly.
		float sector = abs(mod(theta + 0.785398, 1.570796) - 0.785398);
		float d_arc_band = abs(r - 0.64) - 0.034;
		float d_arc_cut = (sector - 0.36) * max(r, 0.2);
		float d_arcs = max(d_arc_band, d_arc_cut);

		d_lock_fill = min(d_brackets, d_arcs);
	}

	float d_fill = min(d_base_fill, d_lock_fill);
	float ink_width = mix(0.038, 0.042, highlighted);
	float d_ink = d_fill - ink_width;

	float aa = max(fwidth(d_ink), 0.004);
	float ink_mask = smoothstep(aa, -aa, d_ink);
	if (ink_mask < 0.01) {
		discard;
	}
	float fill_mask = smoothstep(aa, -aa, d_fill);

	vec3 active_fill = mix(idle_ring_color.rgb, highlight_color.rgb * highlight_boost, highlighted);
	ALBEDO = mix(ink_color.rgb, active_fill, fill_mask);
	ALPHA = ink_mask;
}
