shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Frame-0 jagged 11-point comic starburst flash ("BOOM!" impact panel).
// Camera-facing billboard quad scaled by blast `radius`, popping on frame 0 and snapping out cleanly.
//
// INSTANCE_CUSTOM:
//   x = normalized lifetime t (0..1)
//   y = unused
//   z = per-blast roll angle (radians)
//   w = active flag (>0.5 visible)

group_uniforms star_colors;
uniform vec3 core_color : source_color = vec3(1.0, 0.98, 0.90);     // #fff9e5 blinding cream-white
uniform vec3 rim_color : source_color = vec3(1.0, 0.61, 0.13);     // #ff9c21 comic sunset orange
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071); // #141012 art-bible ink
uniform float core_boost : hint_range(1.0, 1.8) = 1.38;
uniform float rim_boost : hint_range(1.0, 1.6) = 1.22;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	} else {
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

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	float t = clamp(v_custom.x, 0.0, 1.0);
	float seed = v_custom.z;

	// Quick comic pop-in on frame 0, then punchy snap-collapse.
	float scale_life = mix(1.0, 0.42, t * t);
	vec2 p = ((UV - vec2(0.5)) * 2.0) * 1.12 / max(scale_life, 0.1);
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Jagged asymmetric 11-spike comic panel starburst.
	float spikes = pow(abs(cos(ang * 5.5)), 2.2) * 0.48
			+ pow(abs(sin(ang * 11.0 + seed * 1.7)), 3.0) * 0.18
			+ sin(ang * 3.0 - seed) * 0.06;
	float outer_r = clamp(0.32 + spikes, 0.25, 0.90);
	float ink_w = mix(0.095, 0.060, t);

	if (r > outer_r + ink_w) {
		discard;
	}
	// Hollow out the very centre near end of life so the fireball punches through cleanly.
	if (t > 0.55 && r < (t - 0.55) * 1.15) {
		discard;
	}

	float is_ink = step(outer_r, r);
	float is_core = 1.0 - step(outer_r * mix(0.64, 0.28, t), r);
	vec3 col = mix(rim_color * rim_boost, core_color * core_boost, is_core);
	ALBEDO = mix(col, ink_color, is_ink);
	ALPHA = 1.0;
}
