shader_type canvas_item;
render_mode unshaded, blend_mix;

// Rage dash speed-line burst (#1151): the Rage overlay's stepped comic ink wedges, shorter and
// aimed by the dash direction. No blur, no chromatic aberration (kb/art-bible.md).
// Everything inside `safe_radius` (same metric as the Rage overlay) is 0.0 alpha, so the crosshair stays clear.

uniform float amount : hint_range(0.0, 1.5) = 0.0;
uniform float sim_time = 0.0;
// Dash direction on screen: x = right, y = forward (+1 = straight ahead).
uniform vec2 dash_dir = vec2(0.0, 1.0);
uniform float safe_radius : hint_range(0.35, 0.90) = 0.62;
uniform float cadence_hz : hint_range(1.0, 60.0) = 15.0;
uniform vec3 ink_color : source_color = vec3(0.078431, 0.062745, 0.070588);
uniform vec3 rage_color : source_color = vec3(1.0, 0.176471, 0.227451);

const float TAU_VAL = 6.28318530718;
const float WEDGES = 46.0;

float hash11(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float clear_mask = smoothstep(safe_radius, safe_radius + 0.025, r);
	if (amount <= 0.0005 || clear_mask <= 0.0005) {
		COLOR = vec4(0.0);
	} else {
		float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001);
		vec2 pa = vec2(p.x * aspect, p.y);
		float ang = atan(pa.y, pa.x);
		float slot_f = (ang / TAU_VAL + 0.5) * WEDGES;
		float slot = floor(slot_f);
		float within = fract(slot_f);
		float step_id = floor(sim_time * cadence_hz);
		float h = hash11(slot * 1.7 + step_id * 3.3);
		float h2 = hash11(slot * 5.1 + 17.0);

		// Lines trail behind the move: strongest on the screen side the dash comes from.
		vec2 radial = normalize(pa + vec2(0.0001));
		float behind = max(dot(radial, -vec2(dash_dir.x, 0.0)), 0.0);
		float weight = clamp(0.5 + 0.35 * max(dash_dir.y, 0.0) + 0.6 * behind, 0.0, 1.0);

		// Each wedge is a thin tapered needle that begins at a stepped radius and runs to the edge.
		float tip = safe_radius + 0.04 + h * 0.22;
		float width = mix(0.10, 0.34, h2) * (1.0 - clamp((r - tip) / 1.2, 0.0, 1.0) * 0.6);
		float tapered = width * smoothstep(tip - 0.01, tip + 0.18, r);
		float needle = 1.0 - smoothstep(tapered * 0.5, tapered * 0.5 + 0.03, abs(within - 0.5));
		float live = step(h, weight * clamp(amount, 0.0, 1.0));
		float line = needle * live * step(tip, r);

		float is_ink = step(0.45, h2);
		vec3 col = mix(rage_color, ink_color, is_ink);
		float a = line * clear_mask * clamp(amount * 1.2, 0.0, 1.0);
		COLOR = vec4(col, a);
	}
}
