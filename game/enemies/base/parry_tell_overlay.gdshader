shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

// Electric cyan (#36f0ff) comic parry-tell rim & pulse overlay for attacking limbs and projectiles.
// Applied via GeometryInstance3D.material_overlay so base comic materials and stencil outlines stay untouched.
uniform vec4 tell_color : source_color = vec4(0.2118, 0.9412, 1.0, 1.0);
uniform float pulse_hz : hint_range(1.0, 30.0) = 14.0;
uniform float rim_power : hint_range(0.5, 6.0) = 1.65;
uniform float fill_strength : hint_range(0.0, 1.0) = 0.42;
uniform float emission_boost : hint_range(1.0, 6.0) = 2.4;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float pulse = 0.74 + 0.26 * sin(TIME * pulse_hz * 6.2831853);
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, rim_power);
	float mask = clamp(fill_strength + rim * 0.95, 0.0, 1.0) * pulse * intensity;
	ALBEDO = tell_color.rgb * emission_boost;
	ALPHA = clamp(mask, 0.0, 0.94);
}
