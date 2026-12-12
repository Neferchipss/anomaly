"""Slices l2_decals.png and places Decal nodes in the two Level 2 arenas (#1030, same method as Level 4 #1032).

Run from the repo root: python art-src/env/level2/place_decals.py   (idempotent)
Cells are index = row*4+col. 12 (bone ring) and 13 (striped plate, too close to the weakpoint amber) are not used.
Wall decals get an explicit basis: local +Y = wall normal (the decal projects along -Y), image bottom = world down.
"""
import math
import os
import re

import numpy as np
from PIL import Image

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SRC = os.path.join(REPO, "art-src", "env", "level2", "textures", "l2_decals.png")
OUT = os.path.join(REPO, "game", "art", "env", "level2", "decals")
LEVEL = os.path.join(REPO, "game", "levels", "level2")

# name, cell, wall normal ("+x" "-x" "+z" "-z") or "F" floor, point ON the surface, size in metres, floor yaw
A1 = [
    ("CoverBulletsN", 10, "+z", (0.3, 0.65, -6.0), 1.0, 0),
    ("ContainerBulletsSE", 11, "-z", (9.0, 1.4, 9.0), 1.6, 0),
    ("ContainerRustNW", 6, "+z", (-9.0, 1.7, -9.0), 1.8, 0),
    ("WestWallRust", 5, "+x", (-17.0, 3.0, -3.0), 2.6, 0),
    ("EastWallCrack", 8, "-x", (17.0, 2.0, 4.0), 2.2, 0),
    ("NorthWallGash", 9, "+z", (-4.0, 3.2, -15.0), 2.4, 0),
    ("PitOil", 1, "F", (4.0, 0.0, 9.0), 2.4, 30),
    ("PitTread", 3, "F", (0.0, 0.0, 2.5), 3.6, 40),
    ("CoverGrimeE", 15, "F", (11.2, 0.0, 0.5), 2.2, 0),
]
A2 = [
    ("StackBulletsW", 10, "+z", (-9.5, 1.3, 2.0), 1.4, 0),
    ("DerrickBulletsS", 11, "+z", (1.2, 1.3, 2.5), 1.6, 0),
    ("WestWallRust", 7, "+x", (-19.0, 3.4, 4.0), 2.8, 0),
    ("BermRustSW", 5, "-z", (-15.0, 1.6, 5.0), 2.0, 0),
    ("SouthWallCrack", 8, "-z", (-11.0, 2.6, 17.0), 2.6, 0),
    ("EastWallGash", 9, "-x", (19.0, 2.5, 3.0), 2.6, 0),
    ("YardOil", 0, "F", (-7.0, 0.0, 5.0), 2.6, 0),
    ("YardTread", 4, "F", (-3.0, 0.0, 8.0), 3.8, 60),
    ("CoverGrimeSW", 15, "F", (-6.0, 0.0, 11.3), 2.4, 0),
]
SCENES = {"l2_a1_crusher_pit.tscn": A1, "l2_a2_hanging_derrick.tscn": A2}
NORMALS = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+z": (0, 0, 1), "-z": (0, 0, -1)}


def slice_cells(used):
    os.makedirs(OUT, exist_ok=True)
    img = Image.open(SRC).convert("RGBA")
    cw, ch = img.width // 4, img.height // 4
    for i in used:
        r, c = divmod(i, 4)
        a = np.asarray(img.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))).copy()
        alpha = a[:, :, 3].astype(float)
        a[:, :, 3] = np.clip((alpha - 64.0) * 255.0 / 191.0, 0, 255).astype(np.uint8)  # drop the faint haze
        ys, xs = np.where(a[:, :, 3] >= 16)
        box = (max(xs.min() - 4, 0), max(ys.min() - 4, 0), min(xs.max() + 5, cw), min(ys.max() + 5, ch))
        out = Image.fromarray(a).crop(box)
        side = max(out.size)
        square = Image.new("RGBA", (side, side), (0, 0, 0, 0))  # square so the decal footprint never stretches it
        square.paste(out, ((side - out.width) // 2, (side - out.height) // 2))
        square = square.resize((256, 256), Image.LANCZOS)
        path = os.path.join(OUT, "l2_decal_%02d.png" % i)
        square.save(path)
        if not os.path.exists(path + ".import"):
            with open(path + ".import", "w", newline="\n") as fh:
                fh.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n'
                         'source_file="res://art/env/level2/decals/l2_decal_%02d.png"\n\n[params]\n\n'
                         'compress/mode=2\nmipmaps/generate=true\ndetect_3d/compress_to=0\n' % i)


def f(v):
    return "%g" % round(v, 4)


def transform(side, pos, yaw):
    if side == "F":
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        rows = (c, 0, s, 0, 1, 0, -s, 0, c)
        origin = (pos[0], pos[1] + 0.1, pos[2])
    else:
        y = NORMALS[side]
        z = (0, -1, 0)
        x = (y[1] * z[2] - y[2] * z[1], y[2] * z[0] - y[0] * z[2], y[0] * z[1] - y[1] * z[0])
        rows = (x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2])
        origin = tuple(pos[k] + 0.3 * y[k] for k in range(3))
    return ", ".join(f(v) for v in rows + origin)


def build(name, table):
    path = os.path.join(LEVEL, name)
    raw = open(path, encoding="utf-8", newline="").read()
    eol = "\r\n" if "\r\n" in raw else "\n"
    text = raw.replace("\r\n", "\n")
    text = re.sub(r'\[ext_resource type="Texture2D" path="res://art/env/level2/decals/[^\n]*\n', "", text)
    text = re.sub(r'\n\[node name="Decals" type="Node3D" parent="\."\].*?(?=\n\[connection|\Z)', "", text, flags=re.S)
    tail = ""
    cut = text.find("\n[connection ")
    if cut >= 0:
        text, tail = text[:cut], text[cut:]
    text = text.rstrip("\n") + "\n"
    ids = sorted({d[1] for d in table})
    ext = "".join('[ext_resource type="Texture2D" path="res://art/env/level2/decals/l2_decal_%02d.png" id="l2_dec_%02d"]\n'
                  % (i, i) for i in ids)
    idx = max(m.end() for m in re.finditer(r"(?m)^\[ext_resource [^\n]*\]\n", text))
    text = text[:idx] + ext + text[idx:]
    text += '\n[node name="Decals" type="Node3D" parent="."]\n'
    for label, i, side, pos, size, yaw in table:
        depth = 0.5 if side == "F" else 1.4
        text += ('\n[node name="%s" type="Decal" parent="Decals"]\ntransform = Transform3D(%s)\n'
                 'size = Vector3(%s, %s, %s)\ntexture_albedo = ExtResource("l2_dec_%02d")\n'
                 'modulate = Color(0.85, 0.85, 0.85, 1)\nnormal_fade = 0.4\ndistance_fade_enabled = true\n'
                 'distance_fade_begin = 40.0\ndistance_fade_length = 15.0\n'
                 % (label, transform(side, pos, yaw), f(size), f(depth), f(size), i))
    n_res = len(re.findall(r"(?m)^\[(ext_resource|sub_resource)", text))
    m = re.search(r"load_steps=(\d+)", text)
    if m and int(m[1]) < n_res + 1:
        text = text.replace(m[0], "load_steps=%d" % (n_res + 1), 1)
    open(path, "w", encoding="utf-8", newline="").write((text + tail).replace("\n", eol))
    print(name, len(table), "decals")


slice_cells(sorted({d[1] for t in SCENES.values() for d in t}))
for scene, table in SCENES.items():
    build(scene, table)
