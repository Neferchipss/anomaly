shader_type spatial;
// Horizon ridge under the wreck (#1950): flat comic rock fading into haze at eye level. No distance fog, always
// behind the world, in front of the wreck.
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;

uniform vec3 rock_color : source_color = vec3(0.64, 0.40, 0.31);
uniform vec3 haze_color : source_color = vec3(0.76, 0.58, 0.46);
uniform float haze_top_m = 40.0;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Same depth squash as the wreck: every world object stays in front.
	POSITION.z *= 0.001;
}

void fragment() {
	ALBEDO = mix(haze_color, rock_color, smoothstep(0.0, haze_top_m, world_y));
}
