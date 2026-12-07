shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Ink-edged comic bullet tracer rendered via MultiMeshInstance3D (1 draw call).
// INSTANCE_CUSTOM:
//   x = normalized lifetime progress (0..1)
//   y = mode style (0.0 = pistol, 0.5 = rifle, 1.0 = volley)
//   z = head-lead fraction (visible streak travels from tail toward hit point)
//   w = active flag (>0.5 visible)

group_uniforms colors;
uniform vec3 core_color : source_color = vec3(1.0, 0.98, 0.86);
uniform vec3 pistol_color : source_color = vec3(1.0, 0.76, 0.24);
uniform vec3 rifle_color : source_color = vec3(1.0, 0.62, 0.16);
uniform vec3 volley_color : source_color = vec3(0.96, 0.36, 0.14);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float emission_boost : hint_range(1.0, 2.5) = 1.45;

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
	float mode_id = v_custom.y;

	// UV.y runs 0 (muzzle tail) -> 1 (hit tip). Streak slides rapidly toward tip and thins out.
	float head = clamp(mix(0.35, 1.08, t * 1.45), 0.0, 1.05);
	float streak_len = mix(0.68, 0.28, t);
	float tail = head - streak_len;

	if (UV.y < tail || UV.y > head) {
		discard;
	}

	float along = clamp((UV.y - tail) / max(head - tail, 0.001), 0.0, 1.0);
	// Tapered lance profile: needle tail, bold forward belly, sharp tip.
	float taper = sin(along * PI);
	taper = pow(max(taper, 0.0), 0.55) * mix(1.0, 0.35, t * t);

	float dist_from_center = abs(UV.x - 0.5) * 2.0;
	float outer_edge = taper;
	float ink_edge = max(outer_edge - 0.28, 0.0);
	float core_edge = max(ink_edge * 0.58, 0.0);

	if (dist_from_center > outer_edge) {
		discard;
	}

	// Pick mode band colour cleanly with step/mix.
	vec3 mode_col = mix(pistol_color, rifle_color, step(0.25, mode_id));
	mode_col = mix(mode_col, volley_color, step(0.75, mode_id));

	float is_core = 1.0 - step(core_edge, dist_from_center);
	float is_ink = step(ink_edge, dist_from_center);

	vec3 col = mix(mode_col, core_color * emission_boost, is_core);
	ALBEDO = mix(col, ink_color, is_ink);
	ALPHA = 1.0;
}
