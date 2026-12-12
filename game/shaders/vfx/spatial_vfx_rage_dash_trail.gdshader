shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Rage dash ground trail (#1151): an ink-edged cream dust smear laid on the floor along the dash,
// hard cel bands, stepped fade (comic "on-threes"), no soft blur.

uniform float fade : hint_range(0.0, 1.0) = 1.0; // 1 = fresh, 0 = gone
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform vec3 dust_color : source_color = vec3(0.93, 0.89, 0.80);
uniform vec3 rage_color : source_color = vec3(1.0, 0.176, 0.227);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// UV.y runs 0 (dash start) to 1 (far end); UV.x across the width.
	vec2 p = vec2((UV.x - 0.5) * 2.0, UV.y);
	float f = floor(fade * 4.0) / 4.0; // stepped fade
	if (f <= 0.0) {
		discard;
	}
	// Streak tapers toward the far end, with notched ragged edges.
	float edge = (1.0 - p.y) * 0.9 + 0.1;
	float rag = (hash21(vec2(floor(p.y * 14.0), 3.0)) - 0.5) * 0.25;
	float d = abs(p.x) - (edge + rag) * 0.8;
	float tail = step(0.0, p.y) * step(p.y, 1.0);
	if (d > 0.07 || tail < 0.5) {
		discard;
	}
	// Dissolve the outer parts first as it fades (halftone dots).
	vec2 ht = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / 5.0);
	float dot_d = length(fract(ht) - vec2(0.5));
	if (dot_d < (1.0 - f) * 0.5 && d > -0.25) {
		discard;
	}
	float is_ink = step(0.0, d);
	float inner = step(d, -0.22);
	vec3 col = mix(dust_color, rage_color, inner * 0.35);
	ALBEDO = mix(col, ink_color, is_ink);
	ALPHA = 1.0;
}
