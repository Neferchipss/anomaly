shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Flat cream comic dust puff with a #141012 ink edge. Billboarded; `progress` 0..1 over the puff's life.
uniform float progress = 0.0;
uniform vec3 puff_color : source_color = vec3(0.957, 0.937, 0.886);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float seed = 0.0;

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	mv[0] = vec4(sx, 0.0, 0.0, 0.0);
	mv[1] = vec4(0.0, sy, 0.0, 0.0);
	mv[2] = vec4(0.0, 0.0, 1.0, 0.0);
	MODELVIEW_MATRIX = mv;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// Lumpy cartoon cloud edge, hard-edged.
	float edge = 0.86 + 0.09 * sin(ang * 3.0 + seed) + 0.05 * sin(ang * 5.0 - seed * 1.7);
	if (r > edge) {
		discard;
	}
	float is_ink = step(edge - 0.16, r);
	// One hard cel band, lower-right shadow.
	float band = step(0.15, p.x * 0.5 - p.y * 0.5 + 0.1 * sin(seed));
	vec3 fill = mix(puff_color, puff_color * 0.80, band);
	ALBEDO = mix(fill, ink_color, is_ink);
	ALPHA = 1.0 - smoothstep(0.55, 1.0, progress);
}
