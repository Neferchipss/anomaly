"""Dresses l4_a2_killing_yard.tscn (#604): re-skins the greybox materials with the base08 kit's weathered trim
shader (world-space rust and grime) and adds ONE `Dressing` node full of collision-free dressing: base08 kit
pieces (wall panels, gantry deck + rails + legs, bunker lintels, roof plating, crates) plus the few pieces the
kit lacks (dragon's teeth, sandbag walls, floodlight rigs, gun emplacements; `game/art/env/level4/yard_prop.gd`).
Touches no collision node's transform or size.

Run once on the greybox scene:  python art-src/env/level4/dress_killing_yard.py
"""
import math
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SCENE = os.path.join(REPO, "game", "levels", "level4", "l4_a2_killing_yard.tscn")

text = open(SCENE, encoding="utf-8", newline="").read()
eol = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
assert 'name="Dressing"' not in text, "already dressed"

# ---------------------------------------------------------------- resources
text = text.replace(
    '[ext_resource type="PackedScene" path="res://levels/props/wreck_backdrop.tscn" id="18_wreck"]',
    '[ext_resource type="PackedScene" path="res://levels/props/wreck_backdrop.tscn" id="18_wreck"]\n'
    '[ext_resource type="Script" path="res://art/env/level4/yard_prop.gd" id="20_prop"]\n'
    '[ext_resource type="Shader" path="res://art/env/kit_base08/b08_trim.gdshader" id="21_b08"]')
text = re.sub(r"load_steps=\d+", "load_steps=62", text, count=1)

# Greybox material -> same colour on the kit's weathered trim shader (no textures: CSG UVs are per face).
# name: (rust_amount, grime_amount, rust_height_m)
WEATHER = {
    "m_asphalt": (0.30, 0.35, 0.6), "m_yard_floor": (0.30, 0.30, 0.6), "m_curb": (0.2, 0.2, 0.5),
    "m_concrete": (0.35, 0.45, 2.0), "m_cover": (0.3, 0.4, 1.4), "m_trap": (0.3, 0.4, 2.0),
    "m_wall_lower": (0.45, 0.55, 3.0), "m_wall_upper": (0.35, 0.5, 3.0), "m_lip": (0.2, 0.3, 1.0),
    "m_ramp": (0.3, 0.3, 1.0), "m_bunker": (0.4, 0.5, 3.0), "m_roof": (0.3, 0.35, 1.0),
    "m_steel": (0.55, 0.4, 3.0), "m_rail": (0.4, 0.3, 1.0), "m_alcove": (0.3, 0.4, 2.0),
}
for mat_id, (rust, grime, rust_h) in WEATHER.items():
    rust = round(rust * (0.3 if mat_id in ("m_asphalt", "m_yard_floor", "m_curb") else 0.6), 2)
    grime = round(grime * 0.8, 2)
    m = re.search(r'\[sub_resource type="ShaderMaterial" id="%s"\]\nshader = ExtResource\("17_comic"\)\n'
                  r'shader_parameter/albedo_color = (Color\([^)]*\))\n'
                  r'shader_parameter/roughness_value = ([\d.]+)\n'
                  r'shader_parameter/specular_strength = ([\d.]+)\n' % mat_id, text)
    assert m, mat_id
    body = ('[sub_resource type="ShaderMaterial" id="%s"]\nshader = ExtResource("21_b08")\n'
            'shader_parameter/albedo_color = %s\nshader_parameter/roughness_value = %s\n'
            'shader_parameter/specular_strength = %s\nshader_parameter/normal_strength = 0.0\n'
            'shader_parameter/rust_amount = %s\nshader_parameter/grime_amount = %s\n'
            'shader_parameter/rust_height_m = %s\n'
            % (mat_id, m.group(1), m.group(2), m.group(3), rust, grime, rust_h))
    text = text.replace(m.group(0), body)

# ---------------------------------------------------------------- read the collision boxes
BOX = re.compile(r'\[node name="([^"]+)" type="CSGBox3D" parent="([^"]+)"\]\ntransform = Transform3D\(([^)]*)\)\n'
                 r'(?:use_collision = true\n)?size = Vector3\(([^)]*)\)')
boxes = {}
for m in BOX.finditer(text):
    v = [float(x) for x in m.group(3).split(",")]
    boxes[m.group(1)] = {"basis": v[:9], "pos": tuple(v[9:12]), "size": tuple(float(x) for x in m.group(4).split(","))}

nodes = []


def xf(pos, yaw=0.0, scale=(1, 1, 1)):
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    basis = [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]
    return "Transform3D(%s)" % ", ".join("%g" % round(v, 5) for v in basis + list(pos))


def add(parent, name, transform, kit=None, kind=None, size=None, orange=False):
    body = '[node name="%s" type="Node3D" parent="%s"]\ntransform = %s\nscript = ExtResource("20_prop")\n' % (name, parent, transform)
    if kit:
        body += 'kit = "%s"\n' % kit
    # base08's burnt-orange trim reads red in the sun (art bible: no red / amber on decoration): slate only.
    if kind:
        body += 'kind = "%s"\nsize = Vector3(%g, %g, %g)\n' % ((kind,) + tuple(size))
    nodes.append(body.rstrip("\n"))


def group(name, parent="Dressing"):
    nodes.append('[node name="%s" type="Node3D" parent="%s"]' % (name, parent))


nodes.append('[node name="Dressing" type="Node3D" parent="."]')
for g in ("Gantry", "Walls", "Cover", "Bunker", "Roofs", "Lights", "Annex", "Floor"):
    group(g)

# ---------------------------------------------------------------- rail-gantry deck (top 7.0, 34 x 3, centre 0,0)
deck_w = 34.0 / 8
for i in range(8):
    add("Dressing/Gantry", "Deck%d" % i, xf((-17 + deck_w * (i + 0.5), 6.915, 0), scale=(deck_w / 5.12, 1, 3.0 / 5.12)),
        kit="b08_platform_deck")
rails = 31
for side, z in (("N", -1.42), ("S", 1.42)):
    for i in range(rails):
        add("Dressing/Gantry", "Rail%s%d" % (side, i), xf((-17 + 34.0 / rails * (i + 0.5), 7.0, z), yaw=90),
            kit="b08_catwalk_rail_1m")
for leg_x in (-15, -5, 5, 15):
    for cx in (-0.8, 0.8):
        for cz in (-0.8, 0.8):
            for tier in range(2):
                add("Dressing/Gantry", "Leg%d_%d_%d_%d" % (leg_x, int(cx * 10), int(cz * 10), tier),
                    xf((leg_x + cx, 3.0 * tier, cz), scale=(1, 1.25, 1)), kit="b08_support_post", orange=True)
for x, yaw in ((-2.0, 0), (2.0, 180)):
    add("Dressing/Lights", "GantryFlood%d" % int(x), xf((x, 8.95, 0), yaw=yaw), kind="floodlight", size=(1, 2.4, 1))

# ---------------------------------------------------------------- wall armour panels (visual only, 22 cm proud of the wall)
PANEL = "b08_block_0p375x3x2p125"  # 2.69 wide x 3.8 tall x 0.44 thick, origin bottom centre
step = 2.7
for i in range(18):  # west wall, inner face x = -29.0
    add("Dressing/Walls", "PanelW%d" % i, xf((-28.78, 0, -22.95 + step * i), yaw=90), kit=PANEL, orange=(i % 5 == 2))
north_x = [-28.3 + step * i for i in range(22)]
for i, x in enumerate(north_x):
    if -8.6 < x < -3.4:  # the exit portal and its stub
        continue
    add("Dressing/Walls", "PanelN%d" % i, xf((x, 0, -23.78)), kit=PANEL, orange=(i % 5 == 2))
for i in range(5):  # east wall, north + south of the bunker front
    add("Dressing/Walls", "PanelEN%d" % i, xf((28.78, 0, -23.7 + step * i), yaw=90), kit=PANEL)
    add("Dressing/Walls", "PanelES%d" % i, xf((28.78, 0, 12.9 + step * i), yaw=90), kit=PANEL)
for i in range(4):  # the bunker front pier, orange: it is the wall the wreck opens
    add("Dressing/Bunker", "PanelPier%d" % i, xf((28.78, 0, -3.4 + 2.267 * i), yaw=90), kit=PANEL, orange=True)
# lintels above the two shutters (clear height 4.2 m): start at 4.5 m
for tag, z in (("N", -8.4), ("S", 8.4)):
    add("Dressing/Bunker", "Lintel%s" % tag, xf((28.8, 4.5, z), scale=(1, 1, 7.2 / 6.01)), kit="b08_bunker_block_4p75x2p875x0p25", orange=True)

# ---------------------------------------------------------------- cover: dragon's teeth, sandbags, crates, the annex block
def wrap(name, parent_group, **kw):
    b = boxes[name]
    return add("Dressing/" + parent_group, name, "Transform3D(%s)" % ", ".join("%g" % v for v in b["basis"] + list(b["pos"])),
               size=b["size"], **kw)


for n in ("TrapW1", "TrapE1", "TrapW2", "TrapE2", "TrapC", "TrapSE", "TrapSW"):
    wrap(n, "Cover", kind="dragon_teeth")
for n in ("Barrier1", "Barrier2", "Barrier3", "Barrier4", "Barrier5", "Barrier6"):
    wrap(n, "Cover", kind="sandbags")
for n in ("AnnexCrateA", "AnnexCrateB"):
    b = boxes[n]
    add("Dressing/Cover", n, xf((b["pos"][0], 0, b["pos"][2]), scale=(1.41 / 1.28, 1.11 / 0.82, 1.41 / 1.28)),
        kit="b08_block_1x0p625x1", orange=True)
b = boxes["AnnexCentreBlock"]
add("Dressing/Annex", "CentreBlock", xf((b["pos"][0], 0, b["pos"][2]), scale=(6.02 / 4.02, 2.22 / 2.42, 6.02 / 3.84)),
    kit="b08_bunker_gatehouse", orange=True)

# ---------------------------------------------------------------- floodlight rigs and gun emplacements aimed at the wreck (-Z)
for name, pos, yaw in (("FloodNW", (-28.3, 0, -23.3), -135), ("FloodNE", (28.2, 0, -23.3), 135),
                       ("FloodSW", (-28.2, 3.25, 23.2), -45), ("FloodSE", (28.2, 3.25, 23.2), 45),
                       ("FloodWestRoof", (-15.4, 6.5, -20.4), 0), ("FloodNorthRoof", (9.2, 6.0, -21.2), 0)):
    add("Dressing/Lights", name, xf(pos, yaw=yaw), kind="floodlight", size=(1, 2.4, 1))
add("Dressing/Roofs", "EmplacementWest", xf((-23.5, 6.5, -18.5)), kind="emplacement", size=(2.6, 0.9, 1.8))
add("Dressing/Roofs", "EmplacementNorth", xf((18.0, 6.0, -15.0)), kind="emplacement", size=(2.6, 0.9, 1.8))

# ---------------------------------------------------------------- staging yard floor and stacked crates by the walls
for i, (x, z, yaw) in enumerate(((-27.6, -9.0, 90), (-27.6, 4.5, 90), (-27.6, 12.0, 90), (20.0, -23.0, 0), (-12.0, -23.0, 0))):
    add("Dressing/Floor", "CrateStack%d" % i, xf((x, 0, z), yaw=yaw), kit="b08_block_1x0p625x1", orange=(i % 2 == 0))
    add("Dressing/Floor", "CrateTop%d" % i, xf((x, 0.82, z), yaw=yaw + 12), kit="b08_block_0p5x0p625x1")

# ---------------------------------------------------------------- annex interior (visible once the roof is gone)
for i in range(9):
    add("Dressing/Annex", "PanelAnnexE%d" % i, xf((43.78, 0, -10.8 + step * i), yaw=90), kit=PANEL)
for i in range(5):
    add("Dressing/Annex", "PanelAnnexN%d" % i, xf((31.9 + step * i, 0, -11.78)), kit=PANEL)
    add("Dressing/Annex", "PanelAnnexS%d" % i, xf((31.9 + step * i, 0, 11.78)), kit=PANEL)
for i, (x, z) in enumerate(((43.2, -10.8), (43.2, 10.8), (31.6, -10.8), (31.6, 10.8))):
    add("Dressing/Annex", "AnnexCrate%d" % i, xf((x, 0, z)), kit="b08_block_1x0p625x1", orange=(i % 2 == 1))
    add("Dressing/Annex", "AnnexCrateTop%d" % i, xf((x, 0.82, z), yaw=15), kit="b08_block_1x0p625x1")

# ---------------------------------------------------------------- annex roof plating: children of AnnexRoof, so they vanish with it
roof = "Geometry/AnnexProps/AnnexRoof"
for ci in range(3):
    for ri in range(4):
        add(roof, "Plate%d_%d" % (ci, ri), xf((-14 / 3 + 14 / 3 * ci, 0.3, -9 + 6 * ri), scale=(14 / 3 / 5.12 * 1.01, 1, 6 / 5.12 * 1.01)), kit="b08_platform_deck")
for i, (x, z, yaw) in enumerate(((-4.5, -9.5, 0), (4.5, 9.5, 180))):
    add(roof, "RoofFlood%d" % i, xf((x, 0.3, z), yaw=yaw), kind="floodlight", size=(1, 2.4, 1))

block = "\n\n".join(nodes)
text = text.rstrip("\n") + "\n\n" + block + "\n"
open(SCENE, "w", encoding="utf-8", newline="").write(text.replace("\n", eol))
print("dressed: %d nodes" % len(nodes))
