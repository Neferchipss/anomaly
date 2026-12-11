"""Writes game/art/env/level1/cistern_surface.gdshader (#335).

Run:  python art-src/env/level1/build_surface_shader.py
It is the shared comic surface shader with only the albedo changed: world-space masonry, tide lines and
cracked silt, so any CSG box gets them at the right scale with no UVs. The lighting is taken verbatim from
res://shaders/comic/spatial_comic_surface.gdshader; re-run this after that shader changes.
"""
import os

ROOT = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(ROOT, "..", "..", "..", "game"))
SRC = os.path.join(GAME, "shaders", "comic", "spatial_comic_surface.gdshader")
DST = os.path.join(GAME, "art", "env", "level1", "cistern_surface.gdshader")

UNIFORMS = """
#include "res://art/env/level1/l1_detail.gdshaderinc"

group_uniforms cistern;
uniform vec2 block_size = vec2(1.3, 0.62);
uniform float mortar_strength : hint_range(0.0, 1.0) = 0.5;
uniform float tide_strength : hint_range(0.0, 1.0) = 1.0;
uniform float crack_strength : hint_range(0.0, 1.0) = 0.0;
uniform float crack_cell_m = 1.15;
uniform vec3 stain_color : source_color = vec3(0.36, 0.33, 0.30);
uniform vec3 crust_color : source_color = vec3(0.91, 0.86, 0.77);
uniform vec3 ink_color : source_color = vec3(0.20, 0.16, 0.14);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + vec2(19.19, 73.7)));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Anti-aliased line: 1 inside `half_width` of distance 0, fading over one pixel.
float line_mask(float d, float half_width, float px) {
	return 1.0 - smoothstep(half_width - px, half_width + px, d);
}

// Distance to the nearest Voronoi cell border (cracks), and the cell's random value.
vec2 mud_cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = g + hash22(i + g) - f;
			float d = length(o);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash21(i + g + vec2(5.3, 1.7));
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2((d2 - d1) * 0.5, id);
}

vec3 wall_albedo(vec3 base, vec2 uv, float px) {
	float row = floor(uv.y / block_size.y);
	float bu = uv.x / block_size.x + 0.5 * mod(row, 2.0);
	vec3 col = base * (0.93 + 0.13 * hash21(vec2(floor(bu), row)));
	// Tide lines: the water stood at these heights; darker the lower you go.
	float wobble = (vnoise(vec2(uv.x * 0.9, 0.0)) - 0.5) * 0.28;
	float h = uv.y + wobble;
	float stain = 0.0;
	stain += 0.34 * (1.0 - step(1.15, h));
	stain += 0.24 * (1.0 - step(3.4, h));
	stain += 0.17 * (1.0 - step(5.7, h));
	stain += 0.11 * (1.0 - step(8.4, h));
	col = mix(col, stain_color, stain * tide_strength);
	float levels[4] = {1.15, 3.4, 5.7, 8.4};
	for (int i = 0; i < 4; i++) {
		float below = levels[i] - h;
		// salt crust on the line, rust-brown runs hanging under it
		col = mix(col, crust_color, line_mask(abs(below - 0.06), 0.055, px) * 0.55 * tide_strength);
		float run = smoothstep(0.62, 0.8, vnoise(vec2(uv.x * 4.3, float(i) * 7.0)));
		float len = 0.35 + 1.1 * vnoise(vec2(uv.x * 1.7, float(i) * 3.0));
		float drip = run * step(0.1, below) * (1.0 - smoothstep(len * 0.5, len, below));
		col = mix(col, stain_color * 0.85, drip * 0.45 * tide_strength);
	}
	float du = min(fract(bu), 1.0 - fract(bu)) * block_size.x;
	float dv = min(fract(uv.y / block_size.y), 1.0 - fract(uv.y / block_size.y)) * block_size.y;
	float joint = max(line_mask(du, 0.018, px), line_mask(dv, 0.018, px));
	// joints dissolve into a flat tone far away instead of shimmering
	col = mix(col, ink_color, joint * mortar_strength * (1.0 - smoothstep(0.03, 0.09, px)));
	return col;
}

vec3 floor_albedo(vec3 base, vec2 p, float px) {
	float silt = vnoise(p * 0.23);
	vec3 col = base * (0.94 + 0.12 * step(0.52, silt));
	// the last puddles: two flat dark silt shapes with a pale salt rim
	float pool = vnoise(p * 0.16 + vec2(11.0, 4.0)) + (vnoise(p * 0.9) - 0.5) * 0.12;
	col = mix(col, col * vec3(0.76, 0.73, 0.72), step(0.66, pool) * tide_strength);
	vec2 warp = vec2(vnoise(p * 2.1), vnoise(p * 2.1 + vec2(31.0, 17.0))) * 0.45;
	vec2 cell = mud_cells(p / crack_cell_m + warp);
	col *= 0.93 + 0.13 * cell.y;
	float crack = line_mask(cell.x * crack_cell_m, 0.016, px);
	float patchy = smoothstep(0.22, 0.45, vnoise(p * 0.37 + vec2(3.0, 9.0)));
	col = mix(col, ink_color, crack * patchy * crack_strength * (1.0 - smoothstep(0.03, 0.1, px)));
	return col;
}

"""

VERTEX_ADD = """	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
"""

FRAGMENT_ALBEDO = """	vec3 wp = v_world_pos;
	vec3 wn = normalize(v_world_normal);
	float px = max(length(fwidth(wp)), 0.001);
	vec3 surface_col = albedo_color.rgb * tex.rgb;
	if (!detail_uv_mode) {
		if (wn.y > 0.7) {
			surface_col = floor_albedo(surface_col, wp.xz, px);
		} else if (wn.y > -0.7) {
			vec2 uv = abs(wn.x) > abs(wn.z) ? vec2(wp.z, wp.y) : vec2(wp.x, wp.y);
			surface_col = wall_albedo(surface_col, uv, px);
		}
	}
	ALBEDO = l1_detail(surface_col, wp, wn, UV);
"""


def swap(code, old, new):
    assert code.count(old) == 1, "comic shader changed, marker not found once: " + old
    return code.replace(old, new)


code = open(SRC, encoding="utf-8").read()
code = swap(code, "void vertex() {\n", UNIFORMS.lstrip("\n") + "void vertex() {\n" + VERTEX_ADD)
code = swap(code, "\tALBEDO = albedo_color.rgb * tex.rgb;\n", FRAGMENT_ALBEDO)
code = swap(code, "shader_type spatial;\n",
            "shader_type spatial;\n// GENERATED by art-src/env/level1/build_surface_shader.py (#335): edit that, not this.\n")
open(DST, "w", encoding="utf-8", newline="\n").write(code)
print("wrote", DST)
