shader_type spatial;
render_mode unshaded;

// #2271: the face of a Killing Yard floodlight: a dark ringed reflector, a small warm bulb and a steel grille,
// drawn on the lens box itself (no extra triangles: the level is at its triangle budget). Heads stand 0.62 m
// apart along x; `lamp_y` is their height in the piece.
uniform float lamp_y = 2.5;
uniform vec3 reflector : source_color = vec3(0.36, 0.33, 0.25);
uniform vec3 bulb : source_color = vec3(1.0, 0.957, 0.878);
uniform vec3 steel : source_color = vec3(0.078, 0.063, 0.071);

varying vec2 v_face;

void vertex() {
	v_face = vec2(mod(VERTEX.x + 0.31, 0.62) - 0.31, VERTEX.y - lamp_y);
}

void fragment() {
	float r = length(v_face);
	float ring = step(0.5, fract(r / 0.06));
	vec3 colour = reflector * mix(1.0, 0.35, smoothstep(0.05, 0.22, r)) * mix(1.0, 0.75, ring);
	float lit = 1.0 - smoothstep(0.052, 0.064, r);
	colour = mix(colour, bulb, lit);
	// Grille: three flat bars and an upright, then the rim.
	float bar = step(abs(mod(v_face.y + 0.04, 0.08) - 0.04), 0.009);
	float upright = step(abs(abs(v_face.x) - 0.09), 0.008);
	float rim = step(0.185, abs(v_face.x)) + step(0.135, abs(v_face.y));
	ALBEDO = mix(colour, steel, clamp(bar + upright + rim, 0.0, 1.0));
	EMISSION = bulb * 0.25 * lit * (1.0 - bar);
}
