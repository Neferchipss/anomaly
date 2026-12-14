shader_type spatial;
render_mode ambient_light_disabled;

// The pump's black cable (#2138): matte ribbed rubber, worn steel clamps, dust on top, comic light bands.
// The beat is a swelling that runs away from the wreck (UV.x = metres of route from the wreck), on one clock
// (`beat_time`) shared by every cable.

uniform float beat_time = 0.0;
uniform float beat_period_s = 2.4;
uniform float swell_speed_mps = 14.0;
uniform float swell_length_m = 1.3;
uniform float swell_m = 0.2;
// How much of the swell goes up: the cable stays under 0.3 m where people walk.
uniform float swell_up_share = 0.1;
uniform float rib_spacing_m = 0.42;
uniform vec3 rubber_color : source_color = vec3(0.090, 0.078, 0.086);
uniform vec3 steel_color : source_color = vec3(0.290, 0.278, 0.286);
uniform vec3 dust_color : source_color = vec3(0.420, 0.345, 0.290);

varying float v_steel;
varying float v_up;
varying float v_swell;

void vertex() {
	float span = swell_speed_mps * beat_period_s;
	float s = mod(beat_time * swell_speed_mps - UV.x, span);
	s = min(s, span - s);
	v_swell = exp(-pow(s / swell_length_m, 2.0));
	VERTEX += vec3(NORMAL.x, NORMAL.y * swell_up_share, NORMAL.z) * v_swell * swell_m;
	v_steel = COLOR.r;
	v_up = NORMAL.y;
}

void fragment() {
	float groove = smoothstep(0.30, 0.38, abs(fract(UV.x / rib_spacing_m) - 0.5));
	vec3 rubber = rubber_color * mix(1.0, 0.35, groove);
	vec3 base = mix(rubber, steel_color, v_steel);
	float dust = smoothstep(0.72, 0.95, v_up) * (1.0 - groove);
	ALBEDO = mix(base, dust_color, dust * 0.45);
	// A floor of light, so it never turns into a hole in the dark halls.
	EMISSION = ALBEDO * 0.22;
	ROUGHNESS = 0.9;
}

void light() {
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float band = mix(0.3, mix(0.65, 1.15, step(0.65, lit)), step(0.3, lit));
	if (!LIGHT_IS_DIRECTIONAL) {
		band = max(band - 0.3, 0.0);
	}
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * band;
	// One hard glint along the lit flank gives the rubber its round shape.
	float glint = step(0.9, max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0)) * step(0.3, lit);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * glint * 0.07;
}
