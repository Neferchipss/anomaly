shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

// Veins drawn over the arm (opening panel 5): polylines in the arm's own x/z plane, on its upper side.
// Each segment end carries its path length from the needle; a segment is filled up to `front`.

uniform vec4 seg_a[64];
uniform vec4 seg_b[64];
uniform int seg_count = 0;
uniform float front = 0.0;
uniform float beat = 0.0;
uniform vec3 amber : source_color = vec3(1.0, 0.698, 0.122);
uniform vec3 red : source_color = vec3(1.0, 0.12, 0.08);
uniform vec3 cold : source_color = vec3(0.16, 0.12, 0.17);

varying vec3 op;
varying vec3 on;

// amber stays amber: pushed hard it clips to yellow, red can take more
float seg_boost(vec3 tint) {
	return tint == amber ? 0.0 : 0.7;
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

void fragment() {
	float wobble = sin(op.x * 190.0) * 0.0018 + sin(op.x * 71.0 + op.z * 110.0) * 0.002;
	vec2 p = op.xz + vec2(0.0, wobble);
	float core = 0.0;
	float halo = 0.0;
	float quiet = 0.0;
	vec3 tint = red;
	for (int i = 0; i < seg_count; i++) {
		vec2 a = seg_a[i].xy;
		vec2 ab = seg_b[i].xy - a;
		float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
		float d = length(p - a - ab * h);
		float s = mix(seg_a[i].z, seg_b[i].z, h);
		float w = seg_b[i].w * (1.0 + beat * 0.5);
		float line = 1.0 - smoothstep(w * 0.7, w, d);
		quiet = max(quiet, line);
		if (s <= front) {
			float tip = 1.0 + 0.8 * (1.0 - smoothstep(0.0, 0.035, front - s));
			float lit = 1.0 - smoothstep(w * 0.8, w * 1.2 * tip, d);
			if (lit > core) {
				core = lit;
				tint = seg_a[i].w > 0.5 ? red : amber;
			}
			halo = max(halo, (1.0 - smoothstep(w, w * 3.5, d)) * 0.45);
		}
	}
	float upper = smoothstep(-0.25, 0.25, on.y);
	vec3 col = mix(cold, tint, max(core, halo));
	float push = seg_boost(tint);
	ALBEDO = col * (1.0 + core * (push + beat * push * 2.0));
	ALPHA = max(max(core, halo), quiet * 0.35) * upper;
}
