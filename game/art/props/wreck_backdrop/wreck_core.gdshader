shader_type spatial;
// The wreck's spine and head (#2065): Amber, the substance itself, beating. Same depth squash as the hull.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 lit_color : source_color = vec3(1.0, 0.698, 0.122);
uniform vec3 shadow_color : source_color = vec3(1.0, 0.698, 0.122);
uniform float glow = 0.22;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z *= 0.001;
}

void fragment() {
	// Dead is near-black; between beats a dull ember; on a thud full amber pushed over the bloom threshold.
	vec3 dead = vec3(0.012, 0.007, 0.006);
	ALBEDO = mix(dead, lit_color, clamp(glow, 0.0, 1.0)) * (1.0 + 1.2 * max(glow - 0.5, 0.0));
}
