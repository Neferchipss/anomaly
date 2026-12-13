shader_type spatial;
// Things the wind carries along the ground (#2079): sand streaks (flat, along the wind), scraps and paper (hop and
// tumble). Instances wrap inside a box; INSTANCE_CUSTOM holds four random numbers.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/comic/world_mute.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.79, 0.64, 0.48, 1.0);
uniform vec3 box_min;
uniform vec3 box_size = vec3(10.0, 0.5, 10.0);
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float wind_travel = 0.0;
uniform float gust = 0.0;
uniform float speed = 2.0;
uniform float hop = 0.3;
uniform float tumble = 1.0;
uniform float ink = 1.0;
uniform float streak = 0.0;

varying float fade;

void vertex() {
	vec4 rnd = INSTANCE_CUSTOM;
	mat3 to_local = inverse(mat3(MODEL_MATRIX));
	vec3 wind = to_local * vec3(wind_dir.x, 0.0, wind_dir.y);
	float travel = wind_travel * speed * (0.7 + 0.6 * rnd.w);
	vec2 at = rnd.xz * box_size.xz + wind.xz * travel;
	at = mod(at, box_size.xz);
	// fades in and out near the box edges, so nothing pops
	vec2 edge = min(at, box_size.xz - at) / (box_size.xz * 0.15);
	fade = clamp(min(edge.x, edge.y), 0.0, 1.0);
	vec3 p = vec3(box_min.x + at.x, box_min.y + rnd.y * box_size.y, box_min.z + at.y);
	vec3 v = VERTEX;
	if (streak > 0.5) {
		vec3 along = normalize(vec3(wind.x, 0.0, wind.z));
		vec3 side = vec3(-along.z, 0.0, along.x);
		v = along * VERTEX.x + side * VERTEX.y;
		p.xz += side.xz * sin(travel * 0.6 + rnd.w * 6.28) * 0.35;
	} else {
		p.y += hop * abs(sin(travel * 1.3 + rnd.w * 6.28)) * gust;
		float a = travel * tumble * (1.0 + rnd.y) * 2.0 + rnd.w * 6.28;
		float c = cos(a);
		float s = sin(a);
		v = vec3(v.x * c - v.y * s, (v.x * s + v.y * c) * 0.6, (v.x * s + v.y * c) * 0.8);
	}
	VERTEX = v * (0.7 + 0.6 * rnd.y) + p;
}

void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	ALBEDO = tint.rgb;
	float a = tint.a * fade;
	if (streak > 0.5) {
		a *= smoothstep(0.0, 0.3, e.x) * step(0.12, e.y) * (0.25 + 0.75 * gust);
	} else if (ink > 0.5 && min(e.x, e.y) < 0.12) {
		ALBEDO = vec3(0.04, 0.02, 0.025);
	}
	ALPHA = a;
	ALBEDO = world_mute(ALBEDO);
}
