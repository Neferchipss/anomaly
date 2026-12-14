shader_type spatial;
// Soft amber glow round the wreck's spine on each beat. Faces the camera, behind the world like the wreck.
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, depth_draw_never, cull_disabled;

uniform vec3 amber : source_color = vec3(1.0, 0.698, 0.122);
uniform float glow = 0.22;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 centre = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	// Pulled towards the camera so the spine's own plates do not cut the glow in half.
	centre.xyz *= max(1.0 - 14.0 * size / length(centre.xyz), 0.5);
	POSITION = PROJECTION_MATRIX * (centre + vec4(VERTEX.xy * size * (1.0 - 14.0 * size / length(centre.xyz)), 0.0, 0.0));
	POSITION.z *= 0.001;
}

void fragment() {
	float fall = max(1.0 - length(UV - 0.5) * 2.0, 0.0);
	ALBEDO = amber;
	ALPHA = fall * fall * max(glow - 0.15, 0.0) * 0.6;
}
