"""Builds game/art/env/level5/wreck_surface.gdshader (#605): the shared comic surface shader plus
world-space steel patterns, so the Level 5 greybox collision boxes can wear dark steel, rust and soot
without UVs or new geometry. (Same method as art-src/env/level2/build_crusher_surface_shader.py.)

Run:  python art-src/env/level5/build_wreck_surface_shader.py   (re-run if the comic shader changes)
surface_kind: 0 riveted wall plate, 1 floor plate with tread, 2 open grating, 3 rib/girder steel,
4 worn rail, 5 piston steel, 6 braided cable (uses mesh UV: u around, v along; `cable_len` metres).
"""
import os

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = os.path.join(REPO, "game", "shaders", "comic", "spatial_comic_surface.gdshader")
OUT = os.path.join(REPO, "game", "art", "env", "level5", "wreck_surface.gdshader")

PATTERNS = """#include "res://art/env/level1/l1_detail.gdshaderinc"

group_uniforms wreck;
uniform int surface_kind = 0;
uniform vec3 accent_color : source_color = vec3(0.30, 0.15, 0.09);
uniform vec3 ink_color : source_color = vec3(0.045, 0.04, 0.045);
uniform float cable_len = 10.0;
uniform float rust_amount : hint_range(0.0, 1.0, 0.01) = 0.55;
// Grating only: the gaps glow with whatever burns below (the core, the foundry). Mood, never wayfinding.
uniform vec3 gap_glow_color : source_color = vec3(0.9, 0.4, 0.2);
uniform float gap_glow : hint_range(0.0, 3.0, 0.01) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec2 v_uv;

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

float ink_line(float d, float half_width, float px) {
	return 1.0 - smoothstep(half_width - px, half_width + px, d);
}

// 1 inside a dot of radius r around the nearest lattice point, spacing s.
float rivet(vec2 p, float s, float r, float px) {
	vec2 q = (fract(p / s + 0.5) - 0.5) * s;
	return 1.0 - smoothstep(r - px, r + px, length(q));
}

// `drawn` is 0 where a painted band (l1_detail) already draws the plates: no second seam/rivet pattern.
vec3 plate_pattern(vec3 base, vec2 uv, vec2 plate, float px, float seed, float drawn) {
	float row = floor(uv.y / plate.y);
	vec2 puv = vec2(uv.x + hash21(vec2(row, seed)) * plate.x, uv.y);
	vec2 cell = floor(puv / plate);
	vec2 f = fract(puv / plate);
	vec3 col = base * mix(1.0, 0.82 + 0.3 * hash21(cell + seed), drawn);
	vec2 e = min(f, 1.0 - f) * plate;
	float edge = min(e.x, e.y);
	col = mix(col, ink_color, ink_line(edge, 0.035, px) * 0.9 * drawn);
	// rivets along the plate borders
	float rv = rivet(puv, 0.55, 0.05, px) * (1.0 - smoothstep(0.16, 0.22, edge)) * step(0.06, edge);
	col = mix(col, base * 1.5, rv * 0.8 * drawn);
	// rust pools low on each plate and streaks that run down from the top seam
	float pool = smoothstep(0.45, 0.8, vnoise(puv * vec2(0.5, 0.35) + seed) + (0.5 - f.y) * 0.35);
	float streak = smoothstep(0.62, 0.78, vnoise(vec2(puv.x * 3.1, puv.y * 0.18) + seed)) * (1.0 - f.y);
	col = mix(col, accent_color, clamp(pool * 0.55 + streak * 0.5, 0.0, 1.0) * rust_amount * mix(0.6, 1.4, drawn));
	return col;
}

vec3 pattern(vec3 base, vec3 p, vec3 n, float px) {
	bool flat_top = abs(n.y) > 0.6;
	vec2 side = normalize(vec2(-n.z, n.x) + vec2(1e-5, 0.0));
	vec2 uv = flat_top ? p.xz : vec2(dot(p.xz, side), p.y);
	vec3 col = base;
	float strength = n.y > 0.7 ? detail_floor_strength : detail_strength;
	float drawn = strength > 0.0 ? 0.0 : 1.0;
	if (surface_kind == 0) {
		col = plate_pattern(base, uv, vec2(3.6, 4.2), px, 1.0, drawn);
		// soot: ceilings and the upper walls blacken
		float soot = smoothstep(0.25, 0.9, vnoise(uv * 0.22 + 5.0)) * 0.5 + (n.y < -0.5 ? 0.4 : 0.0);
		col = mix(col, ink_color, clamp(soot, 0.0, 0.85));
	} else if (surface_kind == 1) {
		col = plate_pattern(base, uv, vec2(2.4, 2.4), px, 3.0, drawn);
		// diamond tread
		vec2 d = vec2(uv.x + uv.y, uv.x - uv.y) / 0.26;
		float tread = min(abs(fract(d.x) - 0.5), abs(fract(d.y) - 0.5));
		col = mix(col, base * 1.35, (1.0 - smoothstep(0.07, 0.14, tread)) * 0.5 * drawn * (flat_top ? 1.0 : 0.0));
		col = mix(col, ink_color, smoothstep(0.62, 0.8, vnoise(uv * 0.5 + 9.0)) * 0.55);
	} else if (surface_kind == 2) {
		// open grating: 0.32 m cells, bars 0.07 m, dark gaps
		vec2 g = abs(fract(uv / 0.32 + 0.5) - 0.5) * 0.32;
		float bar = max(ink_line(g.x, 0.035, px), ink_line(g.y, 0.035, px));
		col = mix(ink_color * 0.5, base * (0.8 + 0.4 * hash21(floor(uv / 0.32 / 6.0))), bar);
		float frame = ink_line(min(abs(fract(uv.x / 2.4 + 0.5) - 0.5), abs(fract(uv.y / 2.4 + 0.5) - 0.5)) * 2.4, 0.06, px);
		col = mix(col, base * 1.2, frame * 0.8);
		col = mix(col, accent_color, smoothstep(0.6, 0.8, vnoise(uv * 0.6 + 2.0)) * rust_amount);
	} else if (surface_kind == 3) {
		// rib/girder: near-black steel, vertical rolling grooves, bolt rows, rusty feet, soot
		float groove = abs(fract(uv.x / 0.5 + 0.5) - 0.5) * 0.5;
		col *= mix(1.0, 0.9 + 0.2 * smoothstep(0.02, 0.1, groove), drawn);
		float seam_d = abs(fract(uv.y / 3.0 + 0.5) - 0.5) * 3.0;
		col = mix(col, ink_color, ink_line(seam_d, 0.03, px) * 0.9 * drawn);
		col = mix(col, base * 1.9, rivet(uv, 0.7, 0.045, px) * 0.7 * drawn * (seam_d < 0.3 ? 1.0 : 0.0));
		col = mix(col, accent_color, smoothstep(0.55, 0.75, vnoise(vec2(uv.x * 2.0, uv.y * 0.25) + 4.0)) * rust_amount * 0.7);
	} else if (surface_kind == 4) {
		float wear = vnoise(uv * 0.9 + 1.0);
		col = mix(base, accent_color, smoothstep(0.35, 0.7, wear) * rust_amount * 1.5);
		col = mix(col, ink_color, ink_line(abs(fract(uv.x / 1.5 + 0.5) - 0.5) * 1.5, 0.04, px) * 0.8);
	} else if (surface_kind == 5) {
		// piston steel: machined, scored lengthwise, oily black bands
		float score = vnoise(vec2(uv.x * 14.0, uv.y * 0.15));
		col *= 0.85 + 0.35 * score;
		float band = abs(fract(p.y / 4.0 + 0.5) - 0.5) * 4.0;
		col = mix(col, ink_color, ink_line(band, 0.22, px) * 0.85);
		col = mix(col, accent_color, smoothstep(0.7, 0.85, vnoise(vec2(uv.x * 2.0, p.y * 0.3))) * 0.45);
	}
	return col;
}

// Braided black rubber: two crossing strand sets over a matte core. UV.x runs around, UV.y along.
vec3 braid(vec3 base, vec2 uv) {
	float around = uv.x * 12.0;
	float along = uv.y * cable_len / 0.45;
	float s1 = abs(fract(around + along) - 0.5);
	float s2 = abs(fract(around - along) - 0.5);
	float over = step(fract(around * 0.5 + floor(along * 0.5) * 0.5 + 0.25), 0.5);
	float strand = mix(s1, s2, over);
	vec3 col = base * (0.55 + 0.9 * smoothstep(0.05, 0.5, strand));
	col = mix(col, ink_color, (1.0 - smoothstep(0.0, 0.08, min(s1, s2))) * 0.6);
	return col;
}

void vertex() {
	v_uv = UV;
"""

text = open(SRC, encoding="utf-8").read()
assert "void vertex() {\n" in text and "ALBEDO = albedo_color.rgb * tex.rgb;" in text
text = text.replace("void vertex() {\n", PATTERNS, 1)
# world position/normal varyings are set in vertex(); add them right after v_uv
text = text.replace(
    "\tv_uv = UV;\n",
    "\tv_uv = UV;\n"
    "\tv_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n"
    "\tv_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);\n", 1)
text = text.replace(
    "ALBEDO = albedo_color.rgb * tex.rgb;",
    "float px = max(length(fwidth(v_world_pos)) * 0.7, 0.001);\n"
    "\tif (surface_kind == 6) {\n"
    "\t\tALBEDO = braid(albedo_color.rgb * tex.rgb, v_uv);\n"
    "\t} else {\n"
    "\t\tvec3 wn = normalize(v_world_normal);\n"
    "\t\tALBEDO = l1_detail(pattern(albedo_color.rgb * tex.rgb, v_world_pos, wn, px), v_world_pos, wn, v_uv);\n"
    "\t}\n"
    "\tif (surface_kind == 2 && gap_glow > 0.0) {\n"
    "\t\tvec2 gg = abs(fract(v_world_pos.xz / 0.32 + 0.5) - 0.5) * 0.32;\n"
    "\t\tfloat gbar = max(ink_line(gg.x, 0.035, px), ink_line(gg.y, 0.035, px));\n"
    "\t\tEMISSION += gap_glow_color * gap_glow * (1.0 - gbar) * (0.7 + 0.3 * vnoise(v_world_pos.xz * 0.4));\n"
    "\t}", 1)
text = text.replace(
    "shader_type spatial;\n",
    "shader_type spatial;\n// GENERATED by art-src/env/level5/build_wreck_surface_shader.py (#605): edit that, not this.\n", 1)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
open(OUT, "w", encoding="utf-8", newline="\n").write(text)
print("wrote", OUT)
