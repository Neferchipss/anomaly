shader_type spatial;
// A flock of black birds (#2079): perched until `takeoff_at`, then up and round, high above the fight.
// INSTANCE_CUSTOM holds four random numbers.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/comic/world_mute.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.1, 0.067, 0.075, 1.0);
uniform vec3 perches[8];
uniform int perch_count = 1;
uniform vec3 orbit_center;
uniform float orbit_radius = 16.0;
uniform float time_s = 0.0;
uniform float takeoff_at = -1.0;

void vertex() {
	vec4 rnd = INSTANCE_CUSTOM;
	int k = int(rnd.x * float(perch_count) * 0.999);
	vec3 perch = perches[k] + vec3((rnd.z - 0.5) * 2.4, 0.15, (rnd.w - 0.5) * 0.6);
	float air = takeoff_at < 0.0 ? 0.0 : clamp((time_s - takeoff_at - rnd.y * 0.8) / 4.0, 0.0, 1.0);
	float a = time_s * (0.35 + 0.2 * rnd.z) + rnd.w * 6.28;
	float r = orbit_radius * (0.6 + 0.6 * rnd.y);
	vec3 high = orbit_center + vec3(cos(a) * r, (rnd.z - 0.5) * 5.0, sin(a) * r);
	vec3 p = mix(perch, high, smoothstep(0.0, 1.0, air));
	p.y += sin(air * 3.14159) * 3.0;
	float heading = air > 0.0 ? -a : rnd.w * 6.28;
	vec3 v = VERTEX;
	float wing = abs(v.x);
	// wings folded while perched, beating in the air
	v.x *= mix(0.3, 1.0, step(0.001, air));
	v.y += wing * sin(time_s * 9.0 + rnd.y * 6.28) * 0.7 * step(0.001, air);
	float c = cos(heading);
	float s = sin(heading);
	VERTEX = vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c) * (0.8 + 0.4 * rnd.z) + p;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALBEDO = world_mute(ALBEDO);
}
