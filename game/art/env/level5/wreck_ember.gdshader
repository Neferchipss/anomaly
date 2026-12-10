shader_type spatial;
// Level 5 ember surface (#605): the furnace mouth and the core. A dark crust broken by glowing veins that
// breathe slowly. Mood only, never wayfinding: ember orange (0.9, 0.4, 0.2), no amber/cyan/red/acid green.
render_mode unshaded, fog_disabled;

uniform vec3 glow_color : source_color = vec3(0.9, 0.4, 0.2);
uniform vec3 crust_color : source_color = vec3(0.07, 0.03, 0.025);
uniform float energy : hint_range(0.0, 6.0, 0.05) = 2.4;
uniform float scale : hint_range(0.02, 2.0, 0.01) = 0.16;
uniform float pulse_speed : hint_range(0.0, 3.0, 0.01) = 0.45;
uniform float vein_width : hint_range(0.02, 0.6, 0.01) = 0.2;

varying vec3 v_pos;

float hash31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = v_pos * scale;
	float n = vnoise3(p) * 0.6 + vnoise3(p * 2.3 + 7.0) * 0.3 + vnoise3(p * 5.1 + 3.0) * 0.1;
	float vein = 1.0 - smoothstep(0.0, vein_width, abs(n - 0.5));
	float breathe = 0.78 + 0.22 * sin(TIME * pulse_speed * TAU + n * 9.0);
	float body = 0.28 + 0.5 * vnoise3(p * 0.6 + 11.0);
	// a hot body with a darker crust that breaks into bright veins
	vec3 col = mix(crust_color, glow_color * energy * 0.6, 0.35 + body * 0.65);
	col = mix(col, glow_color * energy, vein * breathe);
	ALBEDO = col;
}
