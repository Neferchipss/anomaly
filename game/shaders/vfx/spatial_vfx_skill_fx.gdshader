shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// One comic shader for the four skill-tree effects (#526): ink-edged starburst, ring and lance.
// Few shapes, hard bands, 45-degree halftone dissolve. `t` (0..1) is driven by the effect script.
//   shape 0 = flat ring (lay the quad on the floor): `ring_count` ripples + dust spokes
//   shape 1 = starburst glint (camera-facing billboard)
//   shape 2 = lance (axis-aligned ribbon, local +Y runs tail -> tip; scale.y = length, scale.x = width)

group_uniforms look;
uniform int shape = 0;
uniform float t : hint_range(0.0, 1.0) = 0.0;
uniform vec3 main_color : source_color = vec3(1.0, 0.95, 0.80);
uniform vec3 core_color : source_color = vec3(1.0, 0.99, 0.94);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float boost : hint_range(1.0, 1.6) = 1.25;
uniform float seed = 0.0;
uniform int spikes = 8;
uniform int ring_count = 1;
uniform int spokes = 16;
uniform float halftone_cell_px : hint_range(3.0, 12.0) = 5.0;
uniform float erode_start : hint_range(0.3, 0.95) = 0.6;

void vertex() {
	if (shape == 1) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	} else if (shape == 0) {
		// POSITION is written in one branch, so every branch has to write it.
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0);
	} else {
		vec3 center = MODEL_MATRIX[3].xyz;
		vec3 axis = MODEL_MATRIX[1].xyz;
		vec3 to_cam = INV_VIEW_MATRIX[3].xyz - center;
		vec3 side = normalize(cross(axis, to_cam));
		vec3 world = center + axis * VERTEX.y + side * VERTEX.x * length(MODEL_MATRIX[0].xyz);
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	}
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
	float ease_out = 1.0 - pow(1.0 - tt, 3.0);
	vec3 col = main_color;
	float ink_here = 0.0;
	bool inside = false;

	if (shape == 0) {
		float outer = mix(0.20, 0.92, ease_out);
		float half_w = mix(0.085, 0.016, tt);
		float ink_w = mix(0.034, 0.014, tt);
		float jag = sin(ang * 11.0 + seed) * 0.012 * (1.0 - tt);
		for (int i = 0; i < 3; i++) {
			if (i >= ring_count) {
				break;
			}
			float lag = float(i) * 0.20;
			float local_t = tt * 1.25 - lag;
			if (local_t < 0.0) {
				continue;
			}
			float e = 1.0 - pow(1.0 - clamp(local_t, 0.0, 1.0), 3.0);
			float rr = mix(0.14, outer, e) + jag;
			float hw = half_w * (1.0 - float(i) * 0.30);
			float d = abs(r - rr);
			if (d <= hw + ink_w) {
				inside = true;
				ink_here = step(hw, d);
				col = mix(main_color, core_color, 1.0 - step(hw * 0.45, d));
			}
		}
		// radial speed ticks trailing the lead ring (ground-slam dust spokes)
		if (!inside && tt < 0.7 && spokes > 0) {
			float band = abs(r - (outer - half_w * 2.4));
			float sector = abs(sin(ang * float(spokes) * 0.5 + seed));
			if (band < 0.035 * (1.0 - tt) && sector > 0.86) {
				inside = true;
				ink_here = 1.0;
			}
		}
	} else if (shape == 1) {
		float k = abs(fract(ang / 6.2831853 * float(spikes) + seed) - 0.5) * 2.0;
		float reach = mix(0.30, 1.0, pow(1.0 - k, 1.4));
		float grow = mix(0.55, 1.0, ease_out) * mix(1.0, 0.55, tt * tt);
		float edge = reach * grow;
		if (r <= edge) {
			inside = true;
			ink_here = step(edge - mix(0.12, 0.07, tt), r);
			col = mix(main_color, core_color, 1.0 - step(0.42 * grow, r));
		}
	} else {
		// lance: UV.y tail(0) -> tip(1); frame 0 already spans the line, then thins and snaps out
		float head = clamp(mix(0.88, 1.02, tt * 1.8), 0.0, 1.0);
		float tail = clamp(mix(0.0, 0.8, tt * tt * 0.8 + tt * 0.2), 0.0, 0.97);
		float v = 1.0 - UV.y;
		if (v >= tail && v <= head) {
			float along = clamp((v - tail) / max(head - tail, 0.001), 0.0, 1.0);
			float taper = pow(max(sin(along * PI), 0.0), 0.5) * mix(1.0, 0.4, tt * tt);
			float d = abs(UV.x - 0.5) * 2.0;
			if (d <= taper) {
				inside = true;
				ink_here = step(taper * 0.62, d);
				col = mix(main_color, core_color, 1.0 - step(taper * 0.30, d));
			}
		}
	}

	if (!inside) {
		discard;
	}
	ALBEDO = mix(col * boost, ink_color, ink_here);
	ALPHA = 1.0;
}
