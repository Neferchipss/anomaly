shader_type spatial;
// Camera-facing flecks that leave an emitter (#2079): sparks, drips, steam on the pump's beat, ceiling dust.
// INSTANCE_CUSTOM holds four random numbers.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;

#include "res://shaders/comic/world_mute.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.8, 0.76, 0.72, 1.0);
uniform vec3 emitters[8];
uniform int emitter_count = 1;
uniform float time_s = 0.0;
uniform float life_s = 1.0;
uniform float cycle_s = 1.0;
/** metres moved over a whole life: negative falls, positive rises */
uniform float rise_m = -3.0;
uniform float curve = 2.0;
uniform float spread_m = 0.2;
uniform float grow = 0.0;
/** > 0: particles leave on the two beats of the pump every `beat_period` seconds */
uniform float beat_period = 0.0;
uniform float beat_second = 0.3;
/** >= 0: one burst that started then */
uniform float burst_at = -1.0;
uniform float only_burst = 0.0;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float drift_m = 0.0;

varying float fade;

void vertex() {
	vec4 rnd = INSTANCE_CUSTOM;
	float age;
	if (only_burst > 0.5) {
		age = burst_at < 0.0 ? -1.0 : time_s - burst_at - rnd.y * cycle_s;
	} else if (beat_period > 0.0) {
		age = mod(time_s - step(0.5, rnd.w) * beat_second - rnd.y * 0.18, beat_period);
	} else {
		age = mod(time_s + rnd.y * cycle_s, cycle_s);
	}
	float t = age / life_s;
	float alive = step(0.0, t) * step(t, 1.0);
	int k = int(rnd.x * float(emitter_count) * 0.999);
	vec3 p = emitters[k];
	float u = clamp(t, 0.0, 1.0);
	p.xz += (vec2(rnd.z, rnd.w) - 0.5) * 2.0 * spread_m * (0.3 + u);
	p.xz += wind_dir * drift_m * u;
	p.y += rise_m * pow(u, curve) * (0.7 + 0.3 * rnd.z);
	fade = alive * (1.0 - smoothstep(0.6, 1.0, u)) * smoothstep(0.0, 0.08, u);
	float size = (1.0 + grow * u) * (0.7 + 0.6 * rnd.z) * alive;
	VERTEX = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float d = length(c);
	ALBEDO = tint.rgb * (d > 0.72 ? 0.62 : 1.0);
	ALPHA = step(d, 1.0) * tint.a * fade;
	ALBEDO = world_mute(ALBEDO);
}
