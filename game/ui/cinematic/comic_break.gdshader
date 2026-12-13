shader_type canvas_item;
// Ink edge round the part that breaks a panel's border, so it reads as drawn over the frame.

uniform vec4 ink : source_color = vec4(0.078, 0.063, 0.071, 1.0);
uniform float width_px = 4.0;

void fragment() {
	vec4 own = texture(TEXTURE, UV);
	float around = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		around = max(around, texture(TEXTURE, UV + vec2(cos(a), sin(a)) * width_px * TEXTURE_PIXEL_SIZE).a);
	}
	float edge = clamp(around - own.a, 0.0, 1.0);
	COLOR = vec4(mix(own.rgb, ink.rgb, edge), max(own.a, edge) * COLOR.a);
}
