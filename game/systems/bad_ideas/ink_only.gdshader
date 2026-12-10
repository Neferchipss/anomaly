shader_type canvas_item;
// Ink Only: grayscale-to-ink post effect. Reads the 3D view drawn so far; HUD layers above stay untouched.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float threshold = 0.46;
uniform vec4 ink : source_color = vec4(0.078, 0.063, 0.071, 1.0);
uniform vec4 paper : source_color = vec4(0.93, 0.90, 0.82, 1.0);

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	float t = smoothstep(threshold - 0.06, threshold + 0.06, g);
	// A little tone so it reads as ink wash, not pure 1-bit.
	float tone = g * 0.25;
	COLOR = vec4(mix(ink.rgb, paper.rgb, clamp(t * 0.85 + tone * (1.0 - t), 0.0, 1.0)), 1.0);
}
