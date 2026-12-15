// Shape and colour of the boss hall's slag jet, shared by the jet and its ink hull.
// The mesh is a unit tube: y 0 at the crack, 1 at the top, radius 1.

uniform float radius_m = 1.4;
uniform float height_m = 9.0;
// 0 = still in the crack, 1 = standing at full height.
uniform float rise : hint_range(0.0, 1.0) = 1.0;
// 0 = whole, 1 = thinned to nothing (the end of the jet).
uniform float thin : hint_range(0.0, 1.0) = 0.0;
uniform float flow_mps = 13.0;
uniform float ink_m = 0.0;
// 0 = a column, 1 = a cone that opens from a point: the Heart's flame breath.
uniform float cone : hint_range(0.0, 1.0) = 0.0;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

// Lumps that ride up the jet.
float lumps(vec3 dir, float y_m) {
	float up = y_m - TIME * flow_mps;
	return noise3(vec3(dir.xz * 1.5, up * 0.6)) * 0.65 + noise3(vec3(dir.xz * 3.4 + 7.0, up * 1.3)) * 0.35;
}

// 0 in the gaps between the crown's tongues, 1 at their tips; the tongues wander as the jet boils.
float tongue(float angle) {
	float t = floor(TIME * 12.0) / 12.0;
	float w = fract(angle * 7.0 / TAU + 0.35 * sin(angle * 2.0 + t * 5.0));
	float lot = hash3(vec3(floor(angle * 7.0 / TAU + 0.35 * sin(angle * 2.0 + t * 5.0)), 3.0, 1.0));
	return (1.0 - abs(w * 2.0 - 1.0)) * mix(0.45, 1.0, lot);
}

vec3 jet_vertex(vec3 v) {
	float h = v.y;
	vec3 dir = normalize(vec3(v.x, 0.0, v.z) + vec3(0.0001));
	// The top opens into a ragged crown of tongues that bend outwards.
	float crown = smoothstep(0.58, 1.0, h);
	float tip = tongue(atan(dir.z, dir.x) + PI);
	float y_m = h * height_m * rise * (1.0 - 0.38 * crown * (1.0 - tip));
	// Wide splash at the crack, then a narrow throat.
	float wide = 0.5 + 0.62 * pow(1.0 - h, 5.0) + 0.5 * crown * crown;
	float n = lumps(dir, y_m);
	float r = radius_m * mix(wide * (0.62 + 0.75 * n), h * (0.8 + 0.35 * n), cone) * (1.0 - thin);
	r += ink_m;
	return vec3(dir.x * r, y_m + ink_m * crown * 2.0, dir.z * r);
}
