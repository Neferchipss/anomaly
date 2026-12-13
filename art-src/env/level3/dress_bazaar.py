"""Dresses l3_a1_slanted_bazaar.tscn (#408): swaps the greybox materials for world-space surface
shaders, parents kit shells to the collision boxes they wrap, and adds free-standing dressing
(back-wall stacks, tread scars, the story billboard). Touches no collision node's transform or size.

Run once on the greybox scene:  python art-src/env/level3/dress_bazaar.py
"""
import math
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SCENE = os.path.join(REPO, "game", "levels", "level3", "l3_a1_slanted_bazaar.tscn")

text = open(SCENE, encoding="utf-8", newline="").read()
eol = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
assert 'name="Dressing"' not in text, "already dressed"

SC, SS = 0.99897, 0.04541  # the street's slope: cos / sin of about 2.6 degrees


def srgb(h):
    return "Color(%s, 1)" % ", ".join("%.4f" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))


# ---------------------------------------------------------------- surface materials (same ids as the greybox)
def surface(kind, base, accent, ink="3a2a20"):
    return ("shader = ExtResource(\"20_surface\")\n"
            "shader_parameter/surface_kind = %d\n"
            "shader_parameter/albedo_color = %s\n"
            "shader_parameter/accent_color = %s\n"
            "shader_parameter/ink_color = %s\n"
            "shader_parameter/roughness_value = 0.95\n"
            "shader_parameter/specular_strength = 0.0\n"
            "shader_parameter/halftone_enabled = true\n") % (kind, srgb(base), srgb(accent), srgb(ink))


MATERIALS = {
    "m_street": surface(0, "6a5d52", "b89c76", "2a201a"),
    "m_bldg": surface(1, "c9a57d", "a07a56"),
    "m_roof": surface(5, "7a6650", "8c8a68", "2e2218"),
    "m_plank": surface(3, "a58559", "7a5c3c"),
    "m_hull": surface(4, "8f5a3c", "6a3a28", "2a1a14"),
    "m_hulltop": surface(4, "6f4630", "553022", "2a1a14"),
    "m_crate": surface(6, "8a7050", "6a5238"),
    "m_cart": surface(3, "9a7a52", "6e5236"),
    "m_perch": surface(2, "a07b58", "5d7e7a"),
    "m_wall": surface(2, "8a6c52", "5d7e7a", "2a1e18"),
    "m_baffle": surface(2, "7a5a3e", "5d7e7a"),
}
for mat_id, body in MATERIALS.items():
    pattern = r'\[sub_resource type="StandardMaterial3D" id="%s"\]\n.*?\n\n' % mat_id
    repl = '[sub_resource type="ShaderMaterial" id="%s"]\n%s\n' % (mat_id, body)
    text, n = re.subn(pattern, lambda _m: repl, text, count=1, flags=re.S)
    assert n == 1, mat_id


# ---------------------------------------------------------------- drop greybox-only visuals (no collision)
def drop(name_regex):
    global text
    blocks = re.split(r"\n\n(?=\[)", text)
    kept = [b for b in blocks if not re.match(r"\[(node|sub_resource) %s[ \]]" % name_regex, b)]
    assert len(kept) < len(blocks), name_regex
    text = "\n\n".join(kept)


drop(r'name="(Sacks|DroppedCrate)"')
drop(r'name="LaundryLine_[A-Za-z_0-9]*_Cloth\d"')
drop(r'type="BoxMesh" id="(bm0|bm1|bm2|bm3|bm4|bm_sacks|bm_dropped)"')
drop(r'type="StandardMaterial3D" id="(m_cloth_a|m_cloth_b|m_cloth_c|m_line|m_sack)"')

# laundry lines become kit lines (same node names: the level test counts them)
for name, glb in (("LaundryLine_Street_1", "l3_laundry_10"), ("LaundryLine_Street_2", "l3_laundry_10"),
                  ("LaundryLine_WestAlley", "l3_laundry_8"), ("LaundryLine_EastAlley", "l3_laundry_8")):
    pat = r'(\[node name="%s") type="MeshInstance3D"( parent="Props/LaundryLines"\]\ntransform = [^\n]*\n)mesh = SubResource\("bm\d"\)' % name
    text, n = re.subn(pat, lambda m: m.group(1) + ' type="Node3D"' + m.group(2) +
                      'script = ExtResource("21_prop")\nglb_path = "res://art/env/level3/%s.glb"' % glb, text)
    assert n == 1, name

# ---------------------------------------------------------------- read every collision box
BOX = re.compile(r'\[node name="([^"]+)" type="CSGBox3D" parent="([^"]+)"\]\ntransform = Transform3D\(([^)]*)\)\n'
                 r'(?:use_collision = true\n)?size = Vector3\(([^)]*)\)')
boxes = {}
for m in BOX.finditer(text):
    v = [float(x) for x in m.group(3).split(",")]
    size = [float(x) for x in m.group(4).split(",")]
    ox, oy, oz = v[9:12]
    local = (ox, SC * oy - SS * oz, SS * oy + SC * oz)  # world -> street-local
    # M_local = S^T M: row 0 of the local rotation is [cos, 0, sin] for a yaw
    r0 = (v[0], v[1], v[2])
    r2 = (v[6], v[7], v[8])
    # S^T rows applied: row0 stays row0 (S row0 = [1,0,0]); row2 of local = SS*row1 + SC*row2
    l0 = r0
    yaw = math.degrees(math.atan2(l0[2], l0[0]))
    boxes[m.group(1)] = {"parent": m.group(2), "local": local, "size": size, "yaw": yaw, "origin": (ox, oy, oz)}


def path(name):
    return "%s/%s" % (boxes[name]["parent"], name)


nodes = []     # kit nodes that hang off existing collision nodes (appended after the geometry)
late = []      # nodes that hang off the arena spawn chutes (appended at the end)
used = []


SAM = "res://art/props/sam3d/%s.glb"  # SAM 3D models (#1675): textured by Sam3dLook in bazaar_prop.gd


def kit(parent, name, piece, pos=(0, 0, 0), yaw=0.0, scale=(1, 1, 1), into=None):
    glb = piece if piece.startswith("res://") else "res://art/env/level3/%s.glb" % piece
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    basis = [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]
    nums = ", ".join("%g" % round(v, 5) for v in basis + list(pos))
    (nodes if into is None else into).append(
        '[node name="%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n'
        'script = ExtResource("21_prop")\nglb_path = "%s"' % (name, parent, nums, glb))


def group(parent, name, into=None):
    (nodes if into is None else into).append('[node name="%s" type="Node3D" parent="%s"]' % (name, parent))
    return "%s/%s" % (parent, name)


# ---------------------------------------------------------------- bus hulls: shell + tread gouge
for i, n in enumerate(("BusHull_1", "BusHull_2", "BusHull_3")):
    b = boxes[n]
    hx = b["local"][0]
    a = math.radians(b["yaw"])
    t = -hx / math.sin(a)  # where the street axis (x = 0) crosses the hull's long axis
    kit(path(n), "Shell", SAM % "wreck_bus", (0, -1.1, 0))
    if i == 0:  # only the story bus at the entry is torn open; the overlay would hide the other two
        kit(path(n), "TreadGouge", "l3_bus_gouge_%s" % ("a" if b["yaw"] > 0 else "b"), (0, -1.1, t))
    kit(path(n + "_StepCrate"), "Shell", "l3_step_crate", (0, -0.55, 0)) if (n + "_StepCrate") in boxes else None

# ---------------------------------------------------------------- carts, stall screens, bridges
for i in range(1, 6):
    nodes.append('[node name="Shell" type="Node3D" parent="Props/MarketCarts/MarketCart_HalfPacked_%d"]\n'
                 'script = ExtResource("21_prop")\nglb_path = "%s"' % (i, SAM % "market_cart"))
for n in ("StallScreen_R1", "StallScreen_R2"):
    kit(path(n), "Shell", "l3_stall_screen", (0, -1.1, 0))
kit(path("StallScreen_R3"), "Shell", "l3_stall_screen", (0, -1.1, 0), yaw=180)  # canopy runs over the chute at +Z
for n in ("BridgeNorth", "BridgeSouth"):
    kit(path(n), "Deck", "l3_plank_bridge")

# ---------------------------------------------------------------- shanty rows: facades on the street faces, roof litter
rows = [("Shanty_Wa", 1), ("Shanty_Wb", 1), ("Shanty_WT", 1), ("Shanty_Ea", -1), ("Shanty_Eb", -1), ("Shanty_ET", -1)]
k = 0
for n, side in rows:
    b = boxes[n]
    w, h, ln = b["size"]
    cy = b["local"][1]
    bays = max(1, int(ln // 3.6))
    bw = ln / bays
    for i in range(bays):
        piece = "l3_facade_%s" % "abc"[(k * 5 + i) % 3]
        kit(path(n), "Facade%d" % i, piece, (side * (w / 2 + 0.01), -cy, -ln / 2 + bw * (i + 0.5)),
            90 * side, (bw / 3.4, 1, 1))
        k += 1
    roof_y = h / 2 + 0.03
    spots = [(-1.6 * side, -ln * 0.31), (1.4 * side, ln * 0.04), (-0.4 * side, ln * 0.33)]
    for i, (px, pz) in enumerate(spots):
        kit(path(n), "RoofLitter%d" % i, "l3_roof_litter_%s" % "ab"[(k + i) % 2], (px, roof_y, pz), (37 * (k + i)) % 180)
    k += 1

# ---------------------------------------------------------------- back-wall stacks on the containment faces
roofs = []  # (side, z0, z1, top in street-local y)
for n, side in rows:
    b = boxes[n]
    zc = b["local"][2]
    roofs.append((side, zc - b["size"][2] / 2, zc + b["size"][2] / 2, b["local"][1] + b["size"][1] / 2))
for cn, side, x_face in (("Contain_West", 1, 0.5), ("Contain_East", -1, -0.5)):
    cb = boxes[cn]
    for i, zc in enumerate(range(-26, 27, 4)):
        tops = [top for s, z0, z1, top in roofs if s == side and z1 > zc - 2 and z0 < zc + 2]
        base_w = SC * (max(tops) if tops else 5.0) + SS * zc + 2.6
        base_w = min(base_w, 9.4)
        ox, oy, oz = cb["origin"]  # containment boxes carry no slope: their frame is the world frame
        kit(path(cn), "Stack%d" % i, "l3_stack_%s" % "abc"[(i + (0 if side > 0 else 1)) % 3],
            (x_face, base_w - oy, zc - oz), 90 * side)
# south end: stacks flank the view corridor, the middle stays open so the wreck backdrop shows above it
cb = boxes["Contain_South"]
for i, xc in enumerate((-10.0, -6.0, 6.0, 10.0)):
    kit(path("Contain_South"), "Stack%d" % i, "l3_stack_%s" % "abc"[i % 3], (xc - cb["origin"][0], 8.6 - cb["origin"][1], 0.5))

# ---------------------------------------------------------------- the story billboard, shrine, east-wall stacks
bw_ = boxes["BottomEndWall_W"]
y_roof = 4.52 - bw_["local"][1]
kit(path("BottomEndWall_W"), "WreckBillboard", "l3_billboard_wreck", (0.0, y_roof, 0.41))
kit(path("BottomEndWall_W"), "ShrineShelf", "l3_shrine_shelf", (0.0, y_roof, 0.41))
be = boxes["BottomEndWall_E"]
for i, dx in enumerate((-3.8, 0.0, 3.8)):
    kit(path("BottomEndWall_E"), "Stack%d" % i, "l3_stack_%s" % "abc"[i], (dx, 4.52 - be["local"][1], 0.41), 0, (0.95, 0.5, 1))

# ---------------------------------------------------------------- tread scars on the street
group_name = group(".", "Dressing")
nodes[-1] = '[node name="Dressing" type="Node3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, %g, %g, 0, %g, %g, 0, 0, 0)' % (SC, SS, -SS, SC)
for i, z in enumerate((10.0, -2.0, -14.0)):
    kit("Dressing", "TreadScar%d" % i, "l3_tread_scar", (0, 0, z))

# ---------------------------------------------------------------- spawn chutes: tarp over the casing, curtain over the mouth
CHUTES_STREET = ("jackal_claw_w_alley_back", "jackal_claw_e_alley_back", "jackal_claw_w_alley_face", "jackal_claw_e_alley_face")
for n in CHUTES_STREET:
    kit("Arena/SpawnPoints/%s" % n, "Tarp", "l3_chute_tarp", into=late)
    kit("Arena/SpawnPoints/%s" % n, "Curtain", "l3_chute_curtain", (0, 0, -1.0), into=late)

# ---------------------------------------------------------------- the exit: a warm-white lamp over the locked shutter
ext = ('[ext_resource type="Shader" path="res://art/env/level3/bazaar_surface.gdshader" id="20_surface"]\n'
       '[ext_resource type="Script" path="res://art/env/level3/bazaar_prop.gd" id="21_prop"]\n')
text = text.replace("\n[sub_resource", ext + "\n[sub_resource", 1)
lamp_mat = ('[sub_resource type="StandardMaterial3D" id="exit_lamp_mat"]\nalbedo_color = Color(1, 0.945, 0.84, 1)\n'
            'shading_mode = 0\nemission_enabled = true\nemission = Color(1, 0.92, 0.78, 1)\nemission_energy_multiplier = 2.0\n\n'
            '[sub_resource type="BoxMesh" id="exit_lamp_mesh"]\nmaterial = SubResource("exit_lamp_mat")\nsize = Vector3(2.6, 0.18, 0.18)\n\n')
text = text.replace('[sub_resource type="BoxShape3D" id="trigger_shape"]', lamp_mat + '[sub_resource type="BoxShape3D" id="trigger_shape"]', 1)
nodes.append('[node name="ExitLamp" type="MeshInstance3D" parent="Dressing"]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 3.3, -21.4)\nmesh = SubResource("exit_lamp_mesh")')
nodes.append('[node name="ExitLight" type="OmniLight3D" parent="Dressing/ExitLamp"]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.5, 0.6)\nlight_color = Color(1, 0.93, 0.8, 1)\n'
             'light_energy = 1.6\nomni_range = 9.0')

text = text.replace('[node name="GrapplePoints" type="Node3D" parent="."]', "\n\n".join(nodes) + '\n\n[node name="GrapplePoints" type="Node3D" parent="."]', 1)
text = text.rstrip("\n") + "\n\n" + "\n\n".join(late) + "\n"

count = len(re.findall(r"^\[(?:ext|sub)_resource", text, flags=re.M)) + 1
text = re.sub(r"load_steps=\d+", "load_steps=%d" % count, text)
open(SCENE, "w", encoding="utf-8", newline="").write(text.replace("\n", eol))
print("dressed", len(nodes) + len(late), "nodes")
