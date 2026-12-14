shader_type spatial;
render_mode unshaded;
// Opening film s08a (#2201): the veins of the lab arm. Amber spreads out from the needle as far as `front`
// (metres along the arm), then red follows it out to `red_front`.

uniform float needle_x = -0.04;
uniform float front = 0.0;
uniform float red_front = 0.0;
uniform float beat = 0.0;
uniform vec3 dead : source_color = vec3(0.13, 0.08, 0.10);
uniform vec3 amber : source_color = vec3(1.0, 0.70, 0.12);
uniform vec3 red : source_color = vec3(1.0, 0.07, 0.12);

varying float along;

void vertex() {
	along = abs(VERTEX.x - needle_x);
	VERTEX += NORMAL * (0.0009 + beat * 0.0009);
}

void fragment() {
	float lit = front > 0.0 ? 1.0 - smoothstep(front - 0.012, front, along) : 0.0;
	float turned = red_front > 0.0 ? 1.0 - smoothstep(red_front - 0.012, red_front, along) : 0.0;
	vec3 col = mix(dead, amber * 1.5, lit);
	col = mix(col, red * (1.6 + beat * 1.6), turned);
	ALBEDO = col;
}
