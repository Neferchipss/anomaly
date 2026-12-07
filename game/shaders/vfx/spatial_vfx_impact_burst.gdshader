shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Shared procedural comic impact & debris shader for MultiMeshInstance3D pools.
// COLOR.rgb carries the per-instance primary accent colour; COLOR.a carries core boost.
// INSTANCE_CUSTOM:
//   x = normalized lifetime progress (0..1)
//   y = shape id:
//       0.0 = world spark needle (velocity-aligned)
//       1.0 = angular comic dust/debris chip (billboarded)
//       2.0 = meaty damageable hit shard (velocity-aligned)
//       3.0 = bold damageable comic starburst (billboarded)
//       4.0 = expanding comic shock-ring (normal-aligned)
//   z = per-instance roll/seed angle (radians)
//   w = active flag (>0.5 visible)

group_uniforms colors;
uniform vec3 core_color : source_color = vec3(1.0, 0.97, 0.88);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float emission_boost : hint_range(1.0, 2.5) = 1.4;

varying vec4 v_custom;
varying vec4 v_color;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_color = COLOR;

	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	} else {
		float shape_id = INSTANCE_CUSTOM.y;
		// Billboard shapes 1 (dust chip) and 3 (comic starburst) toward the active camera.
		if ((shape_id > 0.5 && shape_id < 1.5) || (shape_id > 2.5 && shape_id < 3.5)) {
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
	float boost = mix(1.0, emission_boost, clamp(v_color.a, 0.0, 1.0));

	if (shape_id < 0.5) {
		// 0: World spark needle — bold golden ink-edged comic streak.
		float d = abs(p.x) * 1.45 + abs(p.y);
		float edge = mix(0.96, 0.30, t);
		if (d > edge) {
			discard;
		}
		float is_ink = step(edge * 0.74, d);
		float is_core = 1.0 - step(edge * 0.34, d);
		vec3 col = mix(accent * boost, core_color * boost, is_core);
		ALBEDO = mix(col, ink_color, is_ink);
	} else if (shape_id < 1.5) {
		// 1: Angular comic dust / debris chip — faceted polygon with 2-band cel fill + ink edge.
		float r = length(p);
		float ang = atan(p.y, p.x);
		float facets = 5.0;
		float poly = cos(PI / facets) / max(cos(mod(ang + seed, TAU / facets) - PI / facets), 0.35);
		float max_r = mix(0.86, 0.18, t * t) / poly;
		if (r > max_r) {
			discard;
		}
		float is_ink = step(max_r * 0.78, r);
		// Hard top-left comic shading band on the chip.
		float band = step(-0.1, p.y - p.x * 0.5);
		vec3 col = mix(accent * 0.62, accent, band);
		ALBEDO = mix(col, ink_color, is_ink);
	} else if (shape_id < 2.5) {
		// 2: Meaty damageable hit shard — bold triangular wedge with thick ink border.
		float y_norm = clamp(UV.y, 0.0, 1.0);
		float half_w = mix(0.82, 0.10, y_norm) * mix(1.0, 0.34, t * t);
		float dx = abs(p.x);
		if (dx > half_w || y_norm > mix(1.0, 0.45, t * t)) {
			discard;
		}
		float is_ink = max(step(half_w * 0.72, dx), step(0.86, y_norm));
		float is_core = 1.0 - step(half_w * 0.34, dx);
		vec3 col = mix(accent * boost, core_color * boost, is_core * (1.0 - t * 0.8));
		ALBEDO = mix(col, ink_color, is_ink);
	} else if (shape_id < 3.5) {
		// 3: Bold comic starburst (7-point jagged impact star), padded so ink never clips quad edges.
		float scale_life = mix(1.0, 0.38, t * t);
		vec2 sp = p * 1.14 / max(scale_life, 0.05);
		float r = length(sp);
		float ang = atan(sp.y, sp.x);
		float spikes = pow(abs(cos(ang * 3.5)), 2.0) * 0.50 + pow(abs(sin(ang * 7.0 + seed)), 3.0) * 0.15;
		float outer_r = min(0.32 + spikes, 0.90);
		if (r > outer_r + 0.11) {
			discard;
		}
		float is_ink = step(outer_r, r);
		float is_core = 1.0 - step(outer_r * mix(0.50, 0.25, t), r);
		vec3 col = mix(accent * boost, core_color * boost, is_core);
		ALBEDO = mix(col, ink_color, is_ink);
	} else {
		// 4: Expanding comic shock-ring (ink-outlined flat ring framing the outside of the starburst).
		float r = length(p);
		float ring_r = mix(0.46, 0.90, 1.0 - pow(1.0 - t, 2.0));
		float ring_half = mix(0.10, 0.035, t);
		float dist_ring = abs(r - ring_r);
		float ink_pad = mix(0.055, 0.030, t);
		if (dist_ring > ring_half + ink_pad) {
			discard;
		}
		float is_ink = step(ring_half, dist_ring);
		ALBEDO = mix(accent * boost, ink_color, is_ink);
	}

	ALPHA = 1.0;
}
