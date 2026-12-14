shader_type spatial;
// Overlay over the Foundry's own lit materials (#2125): worn plate paint (riveted seams, scraped edges,
// rust runs) and the pit's heat. Unshaded and blended, so it adds no light and no draw state to the base.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

// World to Foundry space: the same hall stands at different heights in Level 3 and Level 5.
uniform mat4 hall_inverse;
// Deep orange-red, between the slag's vein colour and its crust. Not Rage red, not amber.
uniform vec3 heat_color : source_color = vec3(0.55, 0.13, 0.03);
uniform float heat_strength : hint_range(0.0, 1.0) = 0.6;
// 1 = plates, seams, rivets and rust; 0 = heat only.
uniform float wear : hint_range(0.0, 1.0) = 1.0;
// Plate seams and rivets (off on the brick walls, which keep only the rust runs).
uniform float seams : hint_range(0.0, 1.0) = 1.0;
// A flat value laid over the surface first: keeps the roof and beams out of pure black.
uniform vec3 base_color : source_color = vec3(0.0);
uniform float base_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec2 plate_m = vec2(2.0, 1.2);

const vec3 SEAM = vec3(0.07, 0.055, 0.06);
const vec3 SCRAPE = vec3(0.56, 0.55, 0.55);
const vec3 RUST = vec3(0.27, 0.12, 0.08);
const vec2 PIT_HALF = vec2(9.0, 6.0);

varying vec3 hall_pos;
varying vec3 hall_normal;

void vertex() {
	mat4 to_hall = hall_inverse * MODEL_MATRIX;
	hall_pos = (to_hall * vec4(VERTEX, 1.0)).xyz;
	hall_normal = mat3(to_hall) * NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Lays `c` with opacity `a` over the premultiplied pair.
void over(inout vec4 acc, vec3 c, float a) {
	acc = vec4(c * a + acc.rgb * (1.0 - a), a + acc.a * (1.0 - a));
}

void fragment() {
	vec3 n = normalize(hall_normal);
	vec3 p = hall_pos;
	vec4 acc = vec4(0.0);
	over(acc, base_color, base_amount);

	// Heat: the pit's glow on everything low, and on the undersides above it. Gone by head height on
	// upright faces, so the hall reads hot below and cold above.
	vec2 away = max(abs(p.xz) - PIT_HALF, vec2(0.0));
	float closeness = 1.0 - smoothstep(0.0, 13.0, length(away));
	float heat;
	if (n.y < -0.5) {
		heat = (1.0 - smoothstep(1.0, 15.0, p.y)) * mix(0.55, 1.0, closeness) * 0.66;
	} else if (n.y > 0.6) {
		// Decks and floors stay cool to keep enemies readable; only the pit's lip catches light.
		heat = closeness * closeness * closeness * (1.0 - smoothstep(0.0, 1.0, p.y)) * 0.14;
	} else {
		heat = (1.0 - smoothstep(-1.5, 2.1, p.y)) * mix(0.65, 1.0, closeness);
	}
	over(acc, heat_color, heat * heat_strength);

	if (wear > 0.0) {
		bool flat_face = abs(n.y) > 0.6;
		// u runs along the face, v up it (or across it on a deck).
		vec2 uv = flat_face ? p.xz : vec2(abs(n.x) > abs(n.z) ? p.z : p.x, p.y);
		vec2 size = flat_face ? vec2(plate_m.x) : plate_m;
		// Every other course is shifted half a plate, like real plating.
		uv.x += step(0.5, fract(uv.y / size.y * 0.5)) * size.x * 0.5;
		vec2 local = fract(uv / size) * size;
		vec2 cell = floor(uv / size);
		float px = max(fwidth(uv.x), fwidth(uv.y));
		// Fine detail fades out before it shimmers.
		float near = 1.0 - smoothstep(0.02, 0.07, px);

		if (!flat_face) {
			// Rust runs hang from the seam above, in narrow columns.
			float column = floor(uv.x * 4.0);
			float pick = hash(vec2(column, cell.y));
			float len = size.y * (0.2 + 0.75 * hash(vec2(cell.y, column)));
			float below = size.y - local.y;
			float run = step(0.93, pick) * (1.0 - smoothstep(len * 0.55, len, below));
			// A streak thinner than its column, ragged down one side.
			float across = abs(fract(uv.x * 4.0) - 0.5);
			run *= 1.0 - smoothstep(0.12, 0.42, across + 0.12 * hash(vec2(column, floor(uv.y * 7.0))));
			over(acc, RUST, run * 0.6 * wear);
		} else {
			float blot = hash(floor(p.xz * 2.5));
			over(acc, RUST, step(0.96, blot) * 0.35 * wear);
		}

		if (seams > 0.0) {
			vec2 edge = min(local, size - local);
			float seam = 1.0 - smoothstep(0.022, 0.022 + px, min(edge.x, edge.y));
			over(acc, SEAM, seam * 0.8 * seams * wear);
			// A scraped bright lip on the upper side of each horizontal seam, broken by noise.
			float lip = step(0.022, local.y) * (1.0 - smoothstep(0.05, 0.05 + px, local.y));
			float scratched = step(0.35, hash(vec2(floor(uv.x * 4.0), cell.y)));
			over(acc, SCRAPE, lip * scratched * 0.4 * seams * near * wear);
			// Rivets: a row inside every seam.
			float along = edge.y < edge.x ? local.x : local.y;
			float inset = min(edge.x, edge.y);
			vec2 r = vec2(fract(along / 0.5) * 0.5 - 0.25, inset - 0.11);
			float d = length(r);
			over(acc, SEAM, (1.0 - smoothstep(0.034, 0.034 + px, d)) * 0.7 * seams * near * wear);
			over(acc, SCRAPE, (1.0 - smoothstep(0.015, 0.015 + px, length(r - vec2(0.0, 0.009)))) * 0.4 * seams * near * wear);
		}
	}

	ALBEDO = acc.a > 0.0 ? acc.rgb / acc.a : vec3(0.0);
	ALPHA = acc.a;
}
