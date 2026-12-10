shader_type canvas_item;
// Comic-ink low-health vignette: signal-red edge band with a 45 degree Ben-Day halftone and an
// ink (#141012) rim. Centre stays clear. `amount` 0..1 fades the whole thing, `pulse` 0..1 breathes it.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float safe_radius = 0.72;
uniform vec4 red_color : source_color = vec4(1.0, 0.176, 0.227, 1.0);
uniform vec4 ink_color : source_color = vec4(0.078, 0.063, 0.071, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p * vec2(1.0, 0.75));
	float edge = smoothstep(safe_radius, 1.15 + pulse * 0.1, d);
	// 45 degree halftone, dot size grows toward the edge
	vec2 g = (mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * FRAGCOORD.xy) / 9.0;
	float dots = length(fract(g) - 0.5);
	float halftone = step(dots, edge * 0.62);
	float band = max(step(0.6, edge) * 0.4, halftone * edge * 0.8);
	float rim = step(0.9, edge);
	vec4 col = mix(red_color, ink_color, rim);
	float a = clamp(band + rim * 0.5, 0.0, 1.0) * amount * (0.55 + 0.45 * pulse);
	COLOR = vec4(col.rgb, a);
}
