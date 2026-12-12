"""Gives the Level 4 arena greybox materials their hand-painted detail (#1031). Idempotent: run it again any time.

Run:  python art-src/env/level4/apply_detail_to_scenes.py
Swaps the arenas' comic / b08 shader for the l4_*_detail twin (build_detail_shaders.py) and sets the detail
uniforms per material, the same rule as Level 1 (#996): albedo = albedo_color * mix(1, tex / mean(tex), strength).
Walls use a trim-sheet band by world position (no UVs on CSG boxes), up-facing faces of floor materials use the
ground at 5 m per tile (strength <= 0.5), vertical faces never get the ground. Band means come from measure_bands.py.
"""
import os
import re

ROOT = os.path.dirname(os.path.abspath(__file__))
LEVEL = os.path.abspath(os.path.join(ROOT, "..", "..", "..", "game", "levels", "level4"))

TEX = {
    "conc": ("l4_tex_conc", "l4_trim_bunker_concrete"),
    "steel": ("l4_tex_steel", "l4_trim_military_steel"),
    "ground": ("l4_tex_ground", "l4_ground"),
}
# band -> (sheet key, top px, bottom px, px per metre, mirror v, linear mean, strength)
# wall: cracked concrete with bullet strikes (2.2 m tall at 220 px/m, 9.3 m before the pattern repeats)
# plate: riveted steel plates (1.7 m tall)
BANDS = {
    "wall": ("conc", 530, 1010, 220.0, True, (0.4159, 0.3764, 0.2518), 0.7),
    "plate": ("steel", 530, 910, 220.0, True, (0.3373, 0.3105, 0.1086), 0.7),
}
GROUND_MEAN = (0.3598, 0.2818, 0.1093)
GROUND_STRENGTH = 0.45

# material id -> (wall band or "", ground on up-facing faces)
A1 = {
    "m_floor": ("", True),
    "m_wallLo": ("wall", False), "m_wallHi": ("wall", False), "m_lip": ("wall", False),
    "m_bunker": ("wall", False), "m_bunkerT": ("wall", False), "m_alcove": ("wall", False),
    "m_trap": ("wall", False), "m_cover": ("wall", False),
    "m_bridge": ("plate", False), "m_rail": ("plate", False),
}
A2 = {
    "m_asphalt": ("", True), "m_yard_floor": ("", True), "m_ramp": ("", True),
    "m_curb": ("wall", False), "m_concrete": ("wall", False), "m_cover": ("wall", False),
    "m_trap": ("wall", False), "m_wall_lower": ("wall", False), "m_wall_upper": ("wall", False),
    "m_lip": ("wall", False), "m_bunker": ("wall", False), "m_roof": ("wall", False),
    "m_alcove": ("wall", False),
    "m_steel": ("plate", False), "m_rail": ("plate", False),
}
SCENES = {
    "l4_a1_checkpoint_rampart.tscn": (A1, {"17_comic": "l4_comic_detail"}),
    "l4_a2_killing_yard.tscn": (A2, {"17_comic": "l4_comic_detail", "21_b08": "l4_b08_detail"}),
}
SHADER_ID = {"l4_comic_detail": "l4_sh_comic", "l4_b08_detail": "l4_sh_b08"}


def vec3(v):
    return "Vector3(%s, %s, %s)" % v


def params(wall, floor):
    out = []
    if wall:
        sheet, y0, y1, ppm, mirror, mean, strength = BANDS[wall]
        out += [
            'shader_parameter/detail_tex = ExtResource("%s")' % TEX[sheet][0],
            "shader_parameter/detail_band_px = Vector2(%s, %s)" % (y0, y1),
            "shader_parameter/detail_ppm = %s" % ppm,
            "shader_parameter/detail_mirror = %s" % str(mirror).lower(),
            "shader_parameter/detail_mean = " + vec3(mean),
            "shader_parameter/detail_strength = %s" % strength,
        ]
    if floor:
        out += [
            'shader_parameter/detail_floor_tex = ExtResource("%s")' % TEX["ground"][0],
            "shader_parameter/detail_floor_mean = " + vec3(GROUND_MEAN),
            "shader_parameter/detail_floor_tile_m = 5.0",
            "shader_parameter/detail_floor_strength = %s" % GROUND_STRENGTH,
        ]
    return out


def patch(name, table, shader_map):
    path = os.path.join(LEVEL, name)
    text = open(path, encoding="utf-8").read()
    # idempotent: drop anything a previous run added
    text = re.sub(r'\[ext_resource type="Texture2D"[^\n]*id="l4_tex_[a-z]+"\]\n', "", text)
    text = re.sub(r'\[ext_resource type="Shader"[^\n]*id="l4_sh_[a-z0-9]+"\]\n', "", text)
    text = re.sub(r"shader_parameter/detail_[a-z_]+ = [^\n]*\n", "", text)
    for old_id, base in shader_map.items():
        # the arena shader id may already point at the detail twin from an earlier run
        text = re.sub(r'(\[ext_resource type="Shader" path=")res://[^"]*("[^\n]* id="%s"\])' % re.escape(old_id),
                      lambda m, b=base: m.group(1) + "res://art/env/level4/%s.gdshader" % b + m.group(2), text)
    used = set()
    out = []
    block_id = None
    for line in text.split("\n"):
        out.append(line)
        m = re.match(r'\[sub_resource type="ShaderMaterial" id="([^"]+)"\]', line)
        if m:
            block_id = m.group(1)
        elif line.startswith("["):
            block_id = None
        elif block_id in table and line.startswith("shader = ExtResource("):
            wall, floor = table[block_id]
            for p in params(wall, floor):
                out.append(p)
                used.update(re.findall(r'ExtResource\("(l4_tex_[a-z]+)"\)', p))
    text = "\n".join(out)
    tex_by_id = {v[0]: v[1] for v in TEX.values()}
    lines = "".join('[ext_resource type="Texture2D" path="res://art/env/level4/textures/%s.png" id="%s"]\n'
                    % (tex_by_id[i], i) for i in sorted(used))
    # insert after the last ext_resource line
    idx = max(m.end() for m in re.finditer(r"\[ext_resource [^\n]*\]\n", text))
    text = text[:idx] + lines + text[idx:]
    n_ext = len(re.findall(r"^\[(ext_resource|sub_resource)", text, re.M))
    steps = int(re.search(r"load_steps=(\d+)", text).group(1))
    if steps < n_ext + 1:  # load_steps is only a hint; never shrink it
        text = re.sub(r"load_steps=\d+", "load_steps=%d" % (n_ext + 1), text, count=1)
    open(path, "w", encoding="utf-8", newline="\n").write(text)
    print(name, "materials:", sum(1 for k in table), "textures:", sorted(used))


for scene, (table, smap) in SCENES.items():
    patch(scene, table, smap)
