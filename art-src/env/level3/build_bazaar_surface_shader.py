"""Builds game/art/env/level3/bazaar_surface.gdshader (#408): the shared comic surface shader plus
world-space patterns, so the greybox collision boxes can wear surfaces without UVs or new geometry.

Run:  python art-src/env/level3/build_bazaar_surface_shader.py   (re-run if the comic shader changes)
surface_kind: 0 asphalt, 1 patched plaster, 2 corrugated sheet, 3 planks, 4 rusted bus metal,
5 tar-paper roof, 6 crate slats, 7 poured concrete (#415).
"""
import os

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = os.path.join(REPO, "game", "shaders", "comic", "spatial_comic_surface.gdshader")
OUT = os.path.join(REPO, "game", "art", "env", "level3", "bazaar_surface.gdshader")

PATTERNS = """group_uniforms bazaar;
uniform int surface_kind = 0;
uniform vec3 accent_color : source_color = vec3(0.45, 0.40, 0.35);
uniform vec3 ink_color : source_color = vec3(0.24, 0.19, 0.16);
// how much of the procedural pattern shows (#1057: painted bands replace most of it)
uniform float pattern_strength : hint_range(0.0, 1.0) = 1.0;

// hand-painted albedo detail, Level 1's shader (#964); off until a material sets a detail strength
#include "res://art/env/level1/l1_detail.gdshaderinc"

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
	if (surface_kind < 0) {
		return base; // kit pieces: painted detail only
	}
	if (surface_kind == 0) {
		// street asphalt: dust drifts at the edges, oil stains, hairline cracks, a patched trench
		float drift = smoothstep(3.6, 5.4, abs(p.x)) * (0.55 + 0.45 * vnoise(p.xz * 0.7));
		col = mix(col, accent_color, drift * 0.7);
		col *= 0.92 + 0.14 * vnoise(p.xz * 0.9);
		col = mix(col, ink_color, step(0.74, vnoise(p.xz * 0.33 + 4.0)) * 0.25);
		vec2 c = mud_cells(p.xz * 0.55 + vec2(vnoise(p.xz * 1.3)) * 0.2);
		col = mix(col, ink_color, ink_line(c.x / 0.55, 0.012, px) * 0.6);
		float patch = step(0.8, vnoise(floor(p.xz / vec2(2.4, 1.6)) * 1.7 + 9.0));
		col = mix(col, accent_color * 0.8, patch * 0.35);
	} else if (surface_kind == 1) {
		// patched plaster wall: grimy foot, rain streaks, mismatched patches, hairline cracks
		float cell = hash21(floor(vec2(uv.x / 1.7, uv.y / 1.3)) + 3.0);
		col *= 0.9 + 0.2 * cell;
		col = mix(col, accent_color, step(0.78, cell) * 0.8);
		col = mix(col, ink_color, (1.0 - smoothstep(0.2, 1.4, p.y)) * 0.55);
		float streak = step(0.7, vnoise(vec2(uv.x * 5.0, uv.y * 0.18)));
		col = mix(col, ink_color, streak * 0.22 * smoothstep(0.2, 3.0, uv.y));
		float joint = min(abs(fract(uv.x / 1.7 + 0.5) - 0.5) * 1.7, abs(fract(uv.y / 1.3 + 0.5) - 0.5) * 1.3);
		col = mix(col, ink_color, ink_line(joint, 0.012, px) * step(0.8, cell) * 0.8);
		float crack = abs(vnoise(uv * vec2(0.8, 0.45)) - 0.5);
		col = mix(col, ink_color, ink_line(crack, 0.006, px) * step(0.6, vnoise(uv * 0.21)) * 0.7);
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
		// planks: boards run along the surface's long axis on tops, vertical on walls
		float along = flat_top ? p.z : uv.x;
		float across = flat_top ? p.x : uv.x;
		float plank = floor(across / 0.34);
		col *= 0.82 + 0.28 * hash21(vec2(plank, 4.0));
		col = mix(col, ink_color, ink_line(abs(fract(across / 0.34 + 0.5) - 0.5) * 0.34, 0.012, px) * 0.85);
		float butt = floor(along / 2.0 + hash21(vec2(plank, 1.0)));
		col = mix(col, ink_color, ink_line(abs(fract(along / 2.0 + hash21(vec2(plank, 1.0)) + 0.5) - 0.5) * 2.0, 0.015, px) * 0.6);
		col = mix(col, accent_color, step(0.82, hash21(vec2(plank, butt))) * 0.5);
	} else if (surface_kind == 4) {
		// rusted bus metal: horizontal seams, rivet rows, rust blooms that climb from the sills
		float seam = abs(fract(p.y / 1.1 + 0.5) - 0.5) * 1.1;
		col = mix(col, ink_color, ink_line(seam, 0.018, px) * 0.65);
		float rust = smoothstep(0.45, 0.8, vnoise(uv * vec2(1.3, 0.7)) + (1.0 - smoothstep(0.0, 1.3, p.y)) * 0.35);
		col = mix(col, accent_color, rust * 0.85);
		col = mix(col, ink_color, step(0.7, vnoise(vec2(uv.x * 6.0, uv.y * 0.4))) * 0.22);
	} else if (surface_kind == 5) {
		// tar-paper roof: patch squares of tarp and sheet, nail lines, scorch marks
		vec2 q = p.xz / vec2(2.1, 1.7);
		float cell = hash21(floor(q) + 11.0);
		col *= 0.9 + 0.18 * cell;
		col = mix(col, accent_color, step(0.7, cell) * 0.75);
		float edge = min(abs(fract(q.x + 0.5) - 0.5) * 2.1, abs(fract(q.y + 0.5) - 0.5) * 1.7);
		col = mix(col, ink_color, ink_line(edge, 0.014, px) * step(0.7, cell) * 0.8);
		col = mix(col, ink_color, step(0.78, vnoise(p.xz * 0.5 + 2.0)) * 0.3);
	} else if (surface_kind == 7) {
		// poured concrete (#415): formwork panel joints, tie-rod dimples, rain streaks, spalled patches, hairline cracks
		vec2 q = vec2(uv.x / 2.4, uv.y / 1.2);
		float panel = hash21(floor(q) + 21.0);
		col *= 0.9 + 0.2 * panel;
		float joint = min(abs(fract(q.x + 0.5) - 0.5) * 2.4, abs(fract(q.y + 0.5) - 0.5) * 1.2);
		col = mix(col, ink_color, ink_line(joint, 0.014, px) * 0.7);
		vec2 tie = abs(fract(vec2(uv.x / 0.8 + 0.5, uv.y / 0.6 + 0.5)) - 0.5) * vec2(0.8, 0.6);
		col = mix(col, ink_color, (1.0 - smoothstep(0.02, 0.045, length(tie))) * 0.55 * step(0.35, panel));
		float streak = step(0.66, vnoise(vec2(uv.x * 4.0, uv.y * 0.2)));
		col = mix(col, ink_color, streak * 0.24 * smoothstep(0.2, 4.0, uv.y));
		float spall = step(0.74, vnoise(uv * 0.55 + 7.0));
		col = mix(col, accent_color, spall * 0.7);
		float crack = abs(vnoise(uv * vec2(0.7, 0.5)) - 0.5);
		col = mix(col, ink_color, ink_line(crack, 0.007, px) * step(0.55, vnoise(uv * 0.19)) * 0.75);
		col = mix(col, ink_color, (1.0 - smoothstep(0.0, 1.0, p.y)) * 0.4);
	} else {
		// crates: slats on every face
		float slat = abs(fract((flat_top ? p.x : p.y) / 0.32 + 0.5) - 0.5) * 0.32;
		col *= 0.88 + 0.2 * hash21(vec2(floor((flat_top ? p.x : p.y) / 0.32), 6.0));
		col = mix(col, ink_color, ink_line(slat, 0.012, px) * 0.8);
	}
	return mix(base, col, pattern_strength);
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
    "\tALBEDO = l1_detail(pattern(albedo_color.rgb * tex.rgb, v_world_pos, wn, px), v_world_pos, wn, UV);", 1)
text = text.replace(
    "shader_type spatial;\n",
    "shader_type spatial;\n// GENERATED by art-src/env/level3/build_bazaar_surface_shader.py (#408): edit that, not this.\n", 1)
open(OUT, "w", encoding="utf-8", newline="\n").write(text)
print("wrote", OUT)
