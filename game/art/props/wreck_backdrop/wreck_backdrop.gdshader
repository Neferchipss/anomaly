shader_type spatial;
// Horizon wreck: flat two-band comic colour, the sky catching its left edge, no distance fog, always behind the
// world.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 lit_color : source_color = vec3(0.278, 0.133, 0.129);
uniform vec3 shadow_color : source_color = vec3(0.169, 0.086, 0.090);
uniform vec3 edge_color : source_color = vec3(0.851, 0.404, 0.263);
uniform float edge_strength = 0.0;
uniform vec3 sun_dir = vec3(-0.55, 0.6, 0.58);
// Model-space depth towards the viewer past which nothing is drawn (the cables, where the ridge's take over).
uniform float clip_front = 100000.0;

varying vec3 world_normal;
varying float model_z;

void vertex() {
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	model_z = VERTEX.z;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Reverse-Z: 0 is the far plane. Squashing depth puts every world object in front
	// of the wreck while the wreck's own parts still sort against each other.
	POSITION.z *= 0.001;
}

void fragment() {
	if (model_z > clip_front) {
		discard;
	}
	vec3 colour = dot(normalize(world_normal), normalize(sun_dir)) > 0.3 ? lit_color : shadow_color;
	// Faces turning away to the left in view carry the sky's colour as one hard comic band.
	if (NORMAL.x < -0.62) {
		colour = mix(colour, edge_color, edge_strength);
	}
	ALBEDO = colour;
}
