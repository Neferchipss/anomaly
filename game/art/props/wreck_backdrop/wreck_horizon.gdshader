shader_type spatial;
// Horizon ridge under the wreck (#1950): comic rock fading into haze at eye level. No distance fog, always
// behind the world, in front of the wreck. With `detail` the rock is drawn as dunes: slopes in light and shade,
// broken wind lines and an inked crest.
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;

uniform vec3 rock_color : source_color = vec3(0.64, 0.40, 0.31);
uniform vec3 haze_color : source_color = vec3(0.76, 0.58, 0.46);
uniform float haze_top_m = 40.0;
uniform float detail : hint_range(0.0, 1.0) = 0.0;
// Metres along the ring per radian, and a shift so two rings never repeat each other.
uniform float ring_m = 300.0;
uniform float seed = 0.0;

varying float world_y;
varying vec3 ring_at;
varying float below_crest;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	ring_at = VERTEX;
	below_crest = UV.y;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Same depth squash as the wreck: every world object stays in front.
	POSITION.z *= 0.001;
}

void fragment() {
	vec3 rock = rock_color;
	if (detail > 0.0) {
		float x = atan(ring_at.x, -ring_at.z) * ring_m + seed * 97.0;
		float d = below_crest;
		// Spurs running down from the crest: one side in the sun, one in shade, with a hard edge.
		float bend = x / 46.0 + 0.55 * sin(d * 0.07 + seed) + 1.3 * noise(vec2(x * 0.012, seed)) + d * 0.011;
		float spur = fract(bend);
		float shade = step(spur, 0.42 - 0.16 * noise(vec2(x * 0.05, d * 0.06)));
		rock *= mix(1.07, 0.80, shade * detail);
		// Lower dunes lying in front of one another.
		float fold = d - 13.0 - 9.0 * noise(vec2(x * 0.021, 3.0 + seed)) - 3.0 * sin(x * 0.05);
		rock *= mix(1.0, 0.88, step(0.0, fold) * detail);
		// Wind lines: thin, broken, following the slope.
		float line = d * 0.36 + 2.6 * noise(vec2(x * 0.03, d * 0.05 + seed)) + 0.5 * sin(x * 0.07);
		float width = fwidth(line);
		float stroke = 1.0 - smoothstep(0.07, 0.07 + width * 1.5, abs(fract(line) - 0.5));
		stroke *= step(0.5, noise(vec2(x * 0.09 + 11.0, floor(line) * 3.7))) * (1.0 - smoothstep(0.25, 0.6, width));
		rock *= 1.0 - 0.34 * stroke * detail;
		// Ink on the crest and on the fold.
		float ink = max(1.0 - smoothstep(0.35, 0.35 + fwidth(d) * 1.5, d), (1.0 - smoothstep(0.3, 0.3 + fwidth(fold) * 1.5, abs(fold))) * 0.6);
		rock = mix(rock, rock_color * 0.36, ink * 0.75 * detail);
	}
	ALBEDO = mix(haze_color, rock, mix(1.0, smoothstep(-haze_top_m * 0.4, haze_top_m, world_y), mix(1.0, 0.72, detail)));
}
