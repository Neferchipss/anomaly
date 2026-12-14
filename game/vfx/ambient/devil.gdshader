shader_type spatial;
// A far dust devil (#2079): a swirling funnel drawn in flat bands.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://shaders/comic/world_mute.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.71, 0.56, 0.42, 1.0);
uniform float time_s = 0.0;
uniform float gust = 0.0;
uniform vec2 wind_dir = vec2(1.0, 0.0);

void vertex() {
	float h = 1.0 - UV.y * 2.0;
	h = clamp(h, 0.0, 1.0);
	VERTEX.x += sin(time_s * 1.3 + h * 5.0) * 2.2 * h + wind_dir.x * gust * 5.0 * h * h;
	VERTEX.z += cos(time_s * 1.1 + h * 4.0) * 2.2 * h + wind_dir.y * gust * 5.0 * h * h;
}

void fragment() {
	float band = fract(UV.x * 3.0 + UV.y * 5.0 - time_s * 0.9);
	float up = clamp(UV.y * 2.0, 0.0, 1.0);
	ALBEDO = tint.rgb * (band > 0.5 ? 1.0 : 0.8);
	ALPHA = tint.a * (band > 0.3 ? 1.0 : 0.35) * smoothstep(0.0, 0.3, up);
	ALBEDO = world_mute(ALBEDO);
}
