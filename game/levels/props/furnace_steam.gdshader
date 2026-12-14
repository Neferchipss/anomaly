shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, blend_mix;

// Drawn comic steam for the furnace vent: a lumpy cloud billboard with a #141012 ink edge and one
// hard cel band, in the style of vfx/landing/landing_dust.gdshader. COLOR.a fades a puff out.
uniform vec3 steam_color : source_color = vec3(1.0, 0.985, 0.94);
uniform vec3 shade_color : source_color = vec3(0.74, 0.76, 0.81);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);

varying float seed;

void vertex() {
	seed = float(INSTANCE_ID) * 1.37;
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
	float edge = 0.84 + 0.11 * sin(ang * 4.0 + seed) + 0.05 * sin(ang * 7.0 - seed * 1.7);
	if (r > edge) {
		discard;
	}
	float ink = step(edge - 0.09, r);
	float band = step(0.28, p.x * 0.5 + p.y * 0.5 + 0.12 * sin(ang * 3.0 + seed));
	ALBEDO = mix(mix(steam_color, shade_color, band), ink_color, ink);
	ALPHA = COLOR.a * 0.95;
}
