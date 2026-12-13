shader_type spatial;
render_mode unshaded, cull_disabled;

// Outside the toppled lab's window (opening panel 7): sky on the left, sand on the right,
// the horizon standing upright between them.

uniform float slide = 0.0;

void fragment() {
	float dune = sin(UV.y * 9.0) * 0.012 + sin(UV.y * 23.0 + 1.7) * 0.006;
	float horizon = 0.66 + dune + slide;
	vec3 sky = mix(vec3(0.34, 0.42, 0.47), vec3(0.72, 0.74, 0.70), smoothstep(0.25, horizon, UV.x));
	float sun = smoothstep(0.052, 0.049, length((UV - vec2(0.50, 0.30)) * vec2(1.7, 1.0)));
	sky = mix(sky, vec3(1.0, 0.98, 0.94), sun);
	vec3 sand = mix(vec3(0.20, 0.14, 0.11), vec3(0.085, 0.06, 0.055), smoothstep(horizon, 1.0, UV.x));
	vec2 cell = fract(FRAGCOORD.xy / 7.0) - vec2(0.5);
	sand *= 1.0 - step(length(cell), 0.3) * 0.35;
	ALBEDO = UV.x < horizon ? sky : sand;
}
