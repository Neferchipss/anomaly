shader_type spatial;
render_mode unshaded, cull_front;

// Inverted-hull #141012 comic ink outline pass for pooled 3D gib chunks (`next_pass` on gib material).
// Distance-compensated thickness keeps silhouettes bold at both 5 m and 20 m.

group_uniforms outline;
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float outline_width : hint_range(0.002, 0.06) = 0.014;
uniform float distance_scale : hint_range(0.0, 0.01) = 0.0018;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	} else {
		vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);
		float thickness = outline_width + clamp(cam_dist, 0.0, 28.0) * distance_scale;
		VERTEX += normalize(NORMAL) * thickness;
	}
}

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	float fade = clamp(v_custom.x, 0.0, 1.0);
	if (fade < 0.999) {
		float scale = max(VIEWPORT_SIZE.y / 1080.0, 0.5);
		vec2 rot_p = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / (6.0 * scale));
		float d = length(fract(rot_p) - vec2(0.5));
		if (d > fade * 0.72) {
			discard;
		}
	}

	ALBEDO = ink_color;
	ALPHA = 1.0;
}
