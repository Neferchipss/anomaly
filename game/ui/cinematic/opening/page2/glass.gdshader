shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// The lab window's pane (opening panel 6): a few slanted glints that jump when the glass shakes.

uniform float shake = 0.0;

void fragment() {
	float u = UV.x * 1.8 + UV.y * 0.9 + shake * 0.03;
	float glint = smoothstep(0.006, 0.0, abs(u - 0.62)) + smoothstep(0.016, 0.0, abs(u - 0.69)) * 0.35
			+ smoothstep(0.004, 0.0, abs(u - 2.05)) * 0.7;
	ALBEDO = vec3(0.55, 0.66, 0.78) * glint * (0.10 + 0.25 * shake);
}
