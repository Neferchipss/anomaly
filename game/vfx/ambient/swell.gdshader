shader_type spatial;
// A hanging cable that swells a little as each beat of the pump travels along it (#2079).
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/comic/world_mute.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.13, 0.09, 0.1, 1.0);
uniform float time_s = 0.0;
uniform float beat_period = 2.4;
uniform float beat_second = 0.3;
uniform float swell_m = 0.05;

float hit(float since) {
	return exp(-mod(since, beat_period) / 0.14);
}

void vertex() {
	float t = time_s - UV.x * 0.35;
	float beat = max(hit(t), hit(t - beat_second));
	VERTEX += NORMAL * swell_m * beat;
}

void fragment() {
	ALBEDO = tint.rgb * (fract(UV.x * 14.0) > 0.85 ? 1.7 : 1.0);
	ALBEDO = world_mute(ALBEDO);
}
