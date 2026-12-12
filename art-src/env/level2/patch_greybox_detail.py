"""Adds the hand-painted trim-sheet detail uniforms (#1029) to the greybox surface materials of the Level 2 scenes.

Idempotent: re-running does nothing once a material has `detail_tex`/`detail_floor_tex`. Values mirror
game/art/env/level2/l2_detail.gd (BANDS). Which band a material gets, by its surface_kind:
  0 compactor bed, 4 packed dirt (floors)  -> l2_ground, strength 0.45, up-facing faces only
  1 corrugated scrap wall                  -> corrug band (the procedural wave is switched off in the shader)
  3 riveted rusty plate (cover, containers, crusher) -> rustplate band; `m_wall_hi` (upper wall / structures) -> plain concrete
  2 ramp tread                             -> none (its own cross bars)
Run: python art-src/env/level2/patch_greybox_detail.py
"""
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
LEVELS = os.path.join(REPO, "game", "levels", "level2")
SCENES = ["l2_a1_crusher_pit", "l2_a2_hanging_derrick", "l2_c2a_riggers_gap", "l2_c2b_cable_catwalk"]

TEX = {
    "ground": ("l2_ground", "ground"),
    "concrete": ("l2_trim_concrete_brick", "conc"),
    "metal": ("l2_trim_scrap_metal", "metal"),
}
# band -> (sheet key, top, bottom, ppm, mean, strength)
BANDS = {
    "plain": ("concrete", 262.0, 446.0, 110.0, (0.5145, 0.4055, 0.2467), 0.7),
    "corrug": ("metal", 264.0, 452.0, 146.0, (0.2868, 0.1803, 0.0980), 0.75),
    "rustplate": ("metal", 570.0, 764.0, 120.0, (0.2161, 0.1140, 0.0644), 0.65),
}
GROUND_MEAN = (0.5971, 0.4522, 0.2454)
GROUND_STRENGTH = 0.45


def wall_band(mat_id, kind):
    if kind == 1:
        return "corrug"
    if kind == 3:
        return "plain" if mat_id == "m_wall_hi" else "rustplate"
    return ""


def patch(path):
    text = open(path, encoding="utf-8", newline="").read()
    nl = "\r\n" if "\r\n" in text else "\n"
    text = text.replace("\r\n", "\n")
    used = set()
    blocks = re.split(r"(?m)^(?=\[)", text)
    out = []
    for blk in blocks:
        m = re.match(r'\[sub_resource type="ShaderMaterial" id="([^"]+)"\]', blk)
        k = re.search(r"shader_parameter/surface_kind = (\d+)", blk)
        if not (m and k) or "detail_" in blk:
            out.append(blk)
            continue
        mat_id, kind = m.group(1), int(k.group(1))
        lines = []
        if kind in (0, 4):
            used.add("ground")
            lines += ["shader_parameter/detail_floor_tex = ExtResource(\"l2d_ground\")",
                      "shader_parameter/detail_floor_mean = Vector3(%.4f, %.4f, %.4f)" % GROUND_MEAN,
                      "shader_parameter/detail_floor_tile_m = 5.0",
                      "shader_parameter/detail_floor_strength = %s" % GROUND_STRENGTH]
        band = wall_band(mat_id, kind)
        if band:
            sheet, top, bottom, ppm, mean, strength = BANDS[band]
            used.add(sheet)
            lines += ["shader_parameter/detail_tex = ExtResource(\"l2d_%s\")" % TEX[sheet][1],
                      "shader_parameter/detail_band_px = Vector2(%s, %s)" % (top, bottom),
                      "shader_parameter/detail_ppm = %s" % ppm,
                      "shader_parameter/detail_mirror = true",
                      "shader_parameter/detail_mean = Vector3(%.4f, %.4f, %.4f)" % mean,
                      "shader_parameter/detail_strength = %s" % strength]
        if lines:
            blk = blk.rstrip("\n") + "\n" + "\n".join(lines) + "\n\n"
        out.append(blk)
    text = "".join(out)
    if used:
        ext = "".join('[ext_resource type="Texture2D" path="res://art/env/level2/textures/%s.png" id="l2d_%s"]\n'
                      % (TEX[u][0], TEX[u][1]) for u in sorted(used) if 'id="l2d_%s"' % TEX[u][1] not in text)
        # after the last ext_resource line
        idx = [m.end() for m in re.finditer(r"(?m)^\[ext_resource [^\n]*\n", text)][-1]
        text = text[:idx] + ext + text[idx:]
        n = len(re.findall(r"(?m)^\[ext_resource ", ext))
        text = re.sub(r"load_steps=(\d+)", lambda mm: "load_steps=%d" % (int(mm.group(1)) + n), text, count=1)
    open(path, "w", encoding="utf-8", newline="").write(text.replace("\n", nl))
    print(os.path.basename(path), "textures:", sorted(used))


for s in SCENES:
    patch(os.path.join(LEVELS, s + ".tscn"))
