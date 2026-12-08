shader_type spatial;
render_mode unshaded, cull_front;

// Inverted-hull #141012 comic ink outline pass for `spatial_vfx_comic_fireball.gdshader`.
// Mirrors the exact billowing vertex displacement and 45-deg halftone dissolve so
// thick graphic-novel silhouettes hug every fireball lobe at 5 m and 20 m.

group_uniforms outline;
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float displace_amp : hint_range(0.0, 0.45) = 0.22;
uniform float outline_width : hint_range(0.005, 0.18) = 0.048;
uniform float distance_scale : hint_range(0.0, 0.015) = 0.0040;
uniform float halftone_cell_px : hint_range(3.0, 12.0) = 5.5;

varying vec4 v_custom;
varying float v_lobe_height;

float billow_noise(vec3 p, float seed, float t) {
	float a = sin(p.x * 3.1 + seed) * cos(p.y * 2.9 - seed * 0.7 + t * 2.4) * sin(p.z * 3.3 + seed * 1.3);
	float b = sin(p.x * 6.2 - seed * 1.1 + t * 3.1) * sin(p.y * 5.7 + seed * 0.5) * cos(p.z * 5.9 - seed * 0.9);
	return a * 0.72 + b * 0.28;
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_lobe_height = 0.0;

	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	} else {
		float t = clamp(INSTANCE_CUSTOM.x, 0.0, 1.0);
		float seed = INSTANCE_CUSTOM.z;
		float n = billow_noise(normalize(VERTEX + vec3(0.0001)), seed, t);
		v_lobe_height = n;
		float amp = displace_amp * mix(0.84, 1.24, t);
		VERTEX += normalize(NORMAL) * (n * amp);

		// Compensate for instance scale so world-space ink width stays bold and consistent.
		float inst_scale = max(length(MODEL_MATRIX[0].xyz), 0.15);
		vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);
		float world_thickness = outline_width + clamp(cam_dist, 0.0, 32.0) * distance_scale;
		VERTEX += normalize(NORMAL) * (world_thickness / inst_scale);
	}
}

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	float t = clamp(v_custom.x, 0.0, 1.0);
	float heat_bias = clamp(v_custom.y, 0.0, 1.0);
	float dissolve_start = mix(0.42, 0.54, heat_bias);
	if (t > dissolve_start) {
		float scale_px = max(VIEWPORT_SIZE.y / 1080.0, 0.5);
		vec2 rot_p = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * (FRAGCOORD.xy / (halftone_cell_px * scale_px));
		float dot_d = length(fract(rot_p) - vec2(0.5));
		float erode = clamp((t - dissolve_start) / max(1.0 - dissolve_start, 0.05), 0.0, 1.0);
		float keep_radius = (1.0 - erode) * 0.78 + v_lobe_height * 0.14;
		if (dot_d > keep_radius) {
			discard;
		}
	}

	ALBEDO = ink_color;
	ALPHA = 1.0;
}
