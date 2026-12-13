shader_type spatial;
render_mode unshaded, cull_disabled;

// The cold haze far behind the heart (opening panel 6), so it reads as a black shape.

uniform float lift = 1.0;
uniform float warm = 0.0;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.6, 1.4);
	float r = length(d);
	// three hard steps, like inked light
	float band = smoothstep(0.50, 0.49, r) * 0.35 + smoothstep(0.34, 0.33, r) * 0.35 + smoothstep(0.20, 0.19, r) * 0.3;
	vec2 cell = fract(FRAGCOORD.xy / 8.0) - vec2(0.5);
	float dots = step(length(cell), 0.33) * step(0.12, r);
	vec3 col = mix(vec3(0.085, 0.11, 0.15), vec3(0.17, 0.085, 0.03), warm);
	ALBEDO = vec3(0.004, 0.004, 0.007) + col * band * (1.0 - dots * 0.35) * lift;
}
