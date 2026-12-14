shader_type canvas_item;
render_mode unshaded, blend_mix;
// Low health: a black jagged edge that closes in and colour drained at the sides. No red.
// The centre stays untouched. `amount` 0..1 fades the whole thing, `pulse` 0..1 closes the teeth in.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec4 ink_color : source_color = vec4(0.078, 0.063, 0.071, 1.0);

float hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// a rounded box: the teeth follow the screen's shape
	float r = pow(pow(abs(p.x), 5.0) + pow(abs(p.y), 5.0), 0.2);
	float angle = atan(p.y, p.x) / 6.28318 + 0.5;
	float teeth = 44.0;
	float id = floor(angle * teeth);
	float tri = 1.0 - abs(fract(angle * teeth) * 2.0 - 1.0);
	float depth = tri * (0.06 + 0.12 * hash(id));
	float edge = 1.02 - depth - 0.03 * pulse;
	float aa = max(fwidth(r), 0.002);
	float ink = smoothstep(edge - aa, edge + aa, r);
	float drain = smoothstep(0.35, 0.95, r);
	vec3 screen = texture(screen_tex, SCREEN_UV).rgb;
	float grey = dot(screen, vec3(0.299, 0.587, 0.114));
	vec3 drained = vec3(grey * 0.8);
	vec3 col = mix(drained, ink_color.rgb, ink);
	COLOR = vec4(col, max(drain, ink) * amount);
}
