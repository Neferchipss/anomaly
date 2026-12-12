shader_type spatial;
// Unshaded so the rendered colours are the ones named here: the hall's red lights cannot push
// the crust or the veins towards the reserved amber (#ffb21f) or Rage red (#ff2d3a).
render_mode unshaded;

uniform vec3 crust_color : source_color = vec3(0.157, 0.094, 0.098);
uniform vec3 crust_hot_color : source_color = vec3(0.36, 0.13, 0.12);
uniform vec3 vein_color : source_color = vec3(0.82, 0.33, 0.17);
uniform float cell_m = 2.6;
uniform float vein_width = 0.11;
uniform float flow_speed = 0.25;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Distance to the nearest border between two Voronoi cells: the cracks in the crust.
float crack_distance(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			float d = length(g + hash2(n + g) - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}

void fragment() {
	vec2 p = world_pos.xz / cell_m;
	p += 0.12 * vec2(sin(p.y * 2.3 + TIME * flow_speed), cos(p.x * 1.9 - TIME * flow_speed));
	float d = crack_distance(p);
	float vein = 1.0 - smoothstep(vein_width * 0.6, vein_width, d);
	float heat = 1.0 - smoothstep(vein_width, vein_width * 3.0, d);
	float pulse = 0.9 + 0.1 * sin(TIME * 2.0 + world_pos.x * 0.7 + world_pos.z * 0.9);
	ALBEDO = mix(mix(crust_color, crust_hot_color, heat), vein_color * pulse, vein);
}
