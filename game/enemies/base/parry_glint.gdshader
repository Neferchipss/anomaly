shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Comic-inked 8-point electric cyan (#36f0ff) parry-tell starburst billboard.
// Dark #141012 ink outline guarantees contrast against sunlit sky, sand, and dark shadow bands.
uniform vec4 tell_color : source_color = vec4(0.2118, 0.9412, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.0784, 0.0627, 0.0706, 1.0);
uniform float pulse_hz : hint_range(1.0, 30.0) = 14.0;
uniform float spin_speed : hint_range(-8.0, 8.0) = 2.4;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle_offset = TIME * spin_speed;
	float ca = cos(angle_offset);
	float sa = sin(angle_offset);
	vec2 rp = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);

	float r = length(rp);
	float a = atan(rp.y, rp.x);

	float primary_rays = pow(abs(cos(a * 2.0)), 7.0);
	float secondary_rays = pow(abs(cos((a + 0.78539816) * 2.0)), 8.0);
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_hz * 6.2831853);

	float star_r = (0.19 + primary_rays * 0.68 + secondary_rays * 0.36) * pulse;
	float ink_r = star_r + 0.085;
	float core_r = (0.14 + primary_rays * 0.24) * pulse;

	if (r > ink_r || intensity <= 0.001) {
		discard;
	}

	float cyan_mask = 1.0 - smoothstep(star_r - 0.02, star_r + 0.015, r);
	float core_mask = 1.0 - smoothstep(core_r - 0.02, core_r + 0.015, r);

	vec3 col = mix(ink_color.rgb, tell_color.rgb * 1.95, cyan_mask);
	col = mix(col, vec3(0.90, 0.99, 1.0) * 2.4, core_mask);

	ALBEDO = col;
	ALPHA = clamp(intensity, 0.0, 1.0);
}
