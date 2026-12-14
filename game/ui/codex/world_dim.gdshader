shader_type canvas_item;
// #2116: the world behind an entrance card: dark, with a coarse comic dot screen. Two values, no soft glow.
uniform vec4 ink : source_color = vec4(0.05, 0.03, 0.04, 1.0);
uniform float darkness : hint_range(0.0, 1.0) = 0.82;
uniform float dot_px = 7.0;

void fragment() {
	vec2 cell = fract(FRAGCOORD.xy / dot_px) - 0.5;
	// Dots a little darker than the plain dim, never lighter.
	float dots = step(length(cell), 0.34);
	COLOR = vec4(ink.rgb, clamp(darkness + 0.13 * dots, 0.0, 0.97));
}
