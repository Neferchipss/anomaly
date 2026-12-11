"""Builds game/art/env/level1/windmill_surface.gdshader (#342): the shared comic surface shader plus
world-space patterns, so the greybox collision boxes can wear surfaces without UVs or new geometry.

Run:  python art-src/env/level1/build_windmill_surface_shader.py   (re-run if the comic shader changes)
surface_kind: 0 cracked silt, 1 basin lining slabs, 2 corrugated scrap sheet, 3 rippled sand,
4 riveted plate, 5 planks.
"""
import os

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = os.path.join(REPO, "game", "shaders", "comic", "spatial_comic_surface.gdshader")
OUT = os.path.join(REPO, "game", "art", "env", "level1", "windmill_surface.gdshader")

PATTERNS = """#include "res://art/env/level1/l1_detail.gdshaderinc"

group_uniforms windmill;
uniform int surface_kind = 0;
uniform vec3 accent_color : source_color = vec3(0.45, 0.40, 0.35);
uniform vec3 ink_color : source_color = vec3(0.24, 0.19, 0.16);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 1 on a line of `half_width` metres around distance 0, one pixel of anti-aliasing.
float ink_line(float d, float half_width, float px) {
	return 1.0 - smoothstep(half_width - px, half_width + px, d);
}

// x: distance to the nearest Voronoi border (mud cracks), y: the cell's random value.
vec2 mud_cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = g + vec2(hash21(i + g), hash21(i + g + vec2(19.2, 73.7))) - f;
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

vec3 pattern(vec3 base, vec3 p, vec3 n, float px) {
	bool flat_top = abs(n.y) > 0.6;
	// u runs along a wall, v is height; on floors and tops it is the ground plane.
	vec2 side = normalize(vec2(-n.z, n.x) + vec2(1e-5, 0.0));
	vec2 uv = flat_top ? p.xz : vec2(dot(p.xz, side), p.y);
	vec3 col = base;
	if (surface_kind == 0) {
		float silt = smoothstep(0.50, 0.56, vnoise(p.xz * 0.21));
		col = mix(col, accent_color, silt * 0.55);
		vec2 c = mud_cells(p.xz * 0.85 + vec2(vnoise(p.xz * 1.7)) * 0.25);
		col *= 0.95 + 0.09 * c.y;
		col = mix(col, ink_color, ink_line(c.x / 0.85, 0.014, px) * (1.0 - silt) * 0.65);
	} else if (surface_kind == 1) {
		float u = uv.x + 0.4;
		float joint = min(abs(fract(u / 3.4 + 0.5) - 0.5) * 3.4, abs(fract(uv.y / 1.7 + 0.5) - 0.5) * 1.7);
		col *= 0.93 + 0.12 * hash21(floor(vec2(u / 3.4, uv.y / 1.7)));
		// old waterline: darker below, a pale salt crust on it, drips under it
		float tide = 2.0 + vnoise(vec2(uv.x * 0.7, 3.1)) * 0.28;
		if (!flat_top) {
			col = mix(col, accent_color, (1.0 - smoothstep(tide - px, tide + px, uv.y)) * 0.75);
			col = mix(col, vec3(0.80, 0.74, 0.63), ink_line(abs(uv.y - tide - 0.07), 0.07, px));
			float drip = step(0.72, vnoise(vec2(uv.x * 3.3, 0.7))) * step(uv.y, tide)
					* smoothstep(tide - 1.5, tide, uv.y);
			col = mix(col, ink_color, drip * 0.35);
		}
		col = mix(col, ink_color, ink_line(joint, 0.018, px) * 0.6);
		float crack = abs(vnoise(uv * vec2(0.9, 0.5)) - 0.5);
		col = mix(col, ink_color, ink_line(crack, 0.006, px) * step(0.62, vnoise(uv * 0.23)) * 0.7);
	} else if (surface_kind == 2) {
		float sheet = floor(uv.x / 1.7);
		float row = floor((uv.y + hash21(vec2(sheet, 2.0)) * 2.0) / 2.9);
		float pick = hash21(vec2(sheet, row));
		col = mix(col, accent_color, step(0.62, pick));
		col *= 0.86 + 0.22 * hash21(vec2(row, sheet) + 7.0);
		float wave = abs(fract(uv.x / 0.28) - 0.5) * 2.0;
		col *= mix(0.84, 1.08, smoothstep(0.35, 0.65, wave));
		float seam = min(abs(fract(uv.x / 1.7 + 0.5) - 0.5) * 1.7,
				abs(fract((uv.y + hash21(vec2(sheet, 2.0)) * 2.0) / 2.9 + 0.5) - 0.5) * 2.9);
		col = mix(col, ink_color, ink_line(seam, 0.025, px) * 0.8);
		float streak = step(0.68, vnoise(vec2(uv.x * 4.0, uv.y * 0.25)));
		col = mix(col, ink_color, streak * 0.22);
	} else if (surface_kind == 3) {
		float r = sin(dot(p.xz, vec2(1.9, 5.2)) + vnoise(p.xz * 0.6) * 5.0);
		col = mix(col, accent_color, smoothstep(0.55, 0.75, r) * 0.45);
		col *= 0.95 + 0.1 * step(0.5, vnoise(p.xz * 0.35));
		if (!flat_top) {
			// bank faces: bedding lines
			float bed = abs(fract((p.y + vnoise(p.xz * 0.8) * 0.2) / 0.6) - 0.5) * 0.6;
			col = mix(col, ink_color, ink_line(bed, 0.015, px) * 0.35);
		}
	} else if (surface_kind == 4) {
		float seam = abs(fract(p.y / 1.1 + 0.5) - 0.5) * 1.1;
		col = mix(col, ink_color, ink_line(seam, 0.02, px) * 0.7);
		col = mix(col, accent_color, step(0.58, vnoise(uv * vec2(1.4, 0.5))) * 0.8);
		col = mix(col, ink_color, step(0.7, vnoise(vec2(uv.x * 6.0, uv.y * 0.4))) * 0.25);
	} else {
		float plank = floor(uv.x / 0.34);
		col *= 0.85 + 0.25 * hash21(vec2(plank, 4.0));
		col = mix(col, ink_color, ink_line(abs(fract(uv.x / 0.34 + 0.5) - 0.5) * 0.34, 0.012, px) * 0.8);
	}
	return col;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
"""

text = open(SRC, encoding="utf-8").read()
assert "void vertex() {\n" in text and "ALBEDO = albedo_color.rgb * tex.rgb;" in text
text = text.replace("void vertex() {\n", PATTERNS, 1)
text = text.replace(
    "ALBEDO = albedo_color.rgb * tex.rgb;",
    "float px = max(length(fwidth(v_world_pos)) * 0.7, 0.001);\n"
    "\tvec3 wn = normalize(v_world_normal);\n"
    "\tvec3 surface_col = albedo_color.rgb * tex.rgb;\n"
    "\tif (!detail_uv_mode) {\n"
    "\t\tsurface_col = pattern(surface_col, v_world_pos, wn, px);\n"
    "\t}\n"
    "\tALBEDO = l1_detail(surface_col, v_world_pos, wn, UV);", 1)
text = text.replace(
    "shader_type spatial;\n",
    "shader_type spatial;\n// GENERATED by art-src/env/level1/build_windmill_surface_shader.py (#342): edit that, not this.\n", 1)
open(OUT, "w", encoding="utf-8", newline="\n").write(text)
print("wrote", OUT)
