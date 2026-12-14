shader_type spatial;
// Lightning far behind the wreck (#2079): a jagged bolt in a flat glow, so the wreck reads as a silhouette.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 tint : source_color = vec4(0.87, 0.89, 0.95, 1.0);
uniform float flash = 0.0;
uniform float bolt_seed = 1.0;

float rnd(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

float zig(float y) {
	float i = floor(y);
	return mix(rnd(i + bolt_seed), rnd(i + 1.0 + bolt_seed), fract(y)) - 0.5;
}

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// The wreck and its ridge squash their depth to stay behind the world (reverse-Z); squash further, behind them.
	POSITION.z *= 0.0001;
}

void fragment() {
	vec2 c = UV - vec2(0.5, 0.55);
	float glow = clamp(1.0 - length(c * vec2(1.5, 1.8)), 0.0, 1.0);
	glow = floor(glow * 4.0 + 0.5) / 4.0;
	float x = 0.5 + (rnd(bolt_seed) - 0.5) * 0.5 + zig(UV.y * 9.0) * 0.09 + zig(UV.y * 23.0) * 0.03;
	float bolt = step(abs(UV.x - x), 0.006) * step(UV.y, 0.85);
	ALBEDO = mix(tint.rgb, vec3(1.0), bolt);
	ALPHA = max(glow * 0.75, bolt) * flash;
}
