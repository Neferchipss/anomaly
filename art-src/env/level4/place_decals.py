"""Places ~8 Decal nodes per Level 4 arena (#1032). Idempotent: run it again any time.

Run:  python art-src/env/level4/place_decals.py
Decals come from slice_decals.py (game/art/env/level4/decals/l4_decal_NN.png, index = row*4+col of l4_decals.png):
  0-2 scorch bursts, 3-5 bullet holes, 6-7 chevrons (not used), 8-9 tyre tread, 10-11 oil splats, 12 ring (not used),
  13 X (not used), 14 burst, 15 cracked crater.
Each arena gets a "Decals" Node3D at the end of its .tscn. Wall decals project along their local -Y rotated into the
wall; floor decals project straight down. Reserved colours never appear: the sheet is soot, bone and mud only.
"""
import math
import os
import re

LEVEL = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "game", "levels", "level4"))
PI = math.pi

# wall side -> rotation about the axis that points the decal's -Y into the wall
#   "W" wall on the -x side (faces +x), "E" +x side, "S" +z side, "N" -z side, "F" floor
ROT = {"W": (0, 0, -PI / 2), "E": (0, 0, PI / 2), "S": (-PI / 2, 0, 0), "N": (PI / 2, 0, 0), "F": (0, 0, 0)}

# name, decal index, side, position (x, y, z) 10 cm off the surface, footprint in metres, yaw degrees (floor only)
A1 = [
    ("WestBullets", 3, "W", (-15.9, 1.6, -4.0), 1.8, 0),
    ("EastCrater", 15, "E", (15.9, 2.3, 3.0), 2.6, 0),
    ("SouthScorch", 1, "S", (-6.0, 1.4, 12.9), 2.8, 0),
    ("NorthBullets", 4, "N", (6.0, 1.5, -12.9), 1.8, 0),
    ("WestBunkerBullets", 5, "W", (-7.9, 1.6, -3.0), 1.5, 0),
    ("EastBunkerGrime", 11, "F", (7.6, 0.3, 4.0), 2.2, 0),
    ("LaneTread", 8, "F", (0.0, 0.3, 4.0), 3.6, 20),
    ("CentreScorch", 2, "F", (3.0, 0.3, -6.0), 2.8, 0),
]
A2 = [
    ("WestBullets", 3, "W", (-28.9, 1.6, -10.0), 2.0, 0),
    ("WestCrater", 15, "W", (-28.9, 2.6, 10.0), 2.6, 0),
    ("SouthScorch", 1, "S", (-14.0, 1.3, 23.9), 3.0, 0),
    ("NorthBullets", 5, "N", (15.0, 1.6, -23.9), 1.8, 0),
    ("EastBurst", 14, "E", (28.9, 2.0, 19.0), 2.6, 0),
    ("YardOil", 10, "F", (-12.0, 0.3, 6.0), 3.0, 0),
    ("YardTread", 8, "F", (6.0, 0.3, -4.0), 4.5, 70),
    ("YardScorch", 0, "F", (-4.0, 0.3, -14.0), 3.5, 0),
    ("EastWallGrime", 11, "F", (27.4, 0.3, 14.0), 2.4, 0),
]
SCENES = {"l4_a1_checkpoint_rampart.tscn": A1, "l4_a2_killing_yard.tscn": A2}


def f(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") or "0"


def build(name, table):
    path = os.path.join(LEVEL, name)
    text = open(path, encoding="utf-8").read()
    text = re.sub(r'\[ext_resource type="Texture2D" path="res://art/env/level4/decals/[^\n]*\n', "", text)
    text = re.sub(r'\n\[node name="Decals" type="Node3D" parent="\."\].*\Z', "", text, flags=re.S).rstrip("\n") + "\n"
    ids = sorted({d[1] for d in table})
    ext = "".join('[ext_resource type="Texture2D" path="res://art/env/level4/decals/l4_decal_%02d.png" id="l4_dec_%02d"]\n' % (i, i) for i in ids)
    idx = max(m.end() for m in re.finditer(r"\[ext_resource [^\n]*\]\n", text))
    text = text[:idx] + ext + text[idx:]
    nodes = ['\n[node name="Decals" type="Node3D" parent="."]\n']
    for label, i, side, pos, size, yaw in table:
        rot = list(ROT[side])
        if side == "F":
            rot[1] = math.radians(yaw)
        nodes.append(
            '\n[node name="%s" type="Decal" parent="Decals"]\n'
            "position = Vector3(%s, %s, %s)\n"
            "rotation = Vector3(%s, %s, %s)\n"
            "size = Vector3(%s, 0.8, %s)\n"
            'texture_albedo = ExtResource("l4_dec_%02d")\n'
            "distance_fade_enabled = true\n"
            "distance_fade_begin = 40.0\n"
            "distance_fade_length = 15.0\n" % (label, f(pos[0]), f(pos[1]), f(pos[2]), f(rot[0]), f(rot[1]), f(rot[2]), f(size), f(size), i))
    text += "".join(nodes)
    n_res = len(re.findall(r"^\[(ext_resource|sub_resource)", text, re.M))
    steps = int(re.search(r"load_steps=(\d+)", text).group(1))
    if steps < n_res + 1:
        text = re.sub(r"load_steps=\d+", "load_steps=%d" % (n_res + 1), text, count=1)
    open(path, "w", encoding="utf-8", newline="\n").write(text)
    print(name, len(table), "decals")


for scene, table in SCENES.items():
    build(scene, table)
