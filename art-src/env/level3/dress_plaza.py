"""Dresses l3_a2_overpass_plaza.tscn (#415): swaps the greybox materials for the shared world-space surface shader,
parents kit shells to the collision boxes they wrap, and adds free-standing dressing (flattened buses and stalls).
Touches no collision node's transform or size.

Run once on the greybox scene:  python art-src/env/level3/dress_plaza.py
"""
import math
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SCENE = os.path.join(REPO, "game", "levels", "level3", "l3_a2_overpass_plaza.tscn")

text = open(SCENE, encoding="utf-8", newline="").read()
eol = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
assert 'name="Dressing"' not in text, "already dressed"


def srgb(h):
    return "Color(%s, 1)" % ", ".join("%.4f" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))


def surface(kind, base, accent, ink="3a2a20", spec="0.0"):
    return ("shader = ExtResource(\"20_surface\")\n"
            "shader_parameter/surface_kind = %d\n"
            "shader_parameter/albedo_color = %s\n"
            "shader_parameter/accent_color = %s\n"
            "shader_parameter/ink_color = %s\n"
            "shader_parameter/roughness_value = 0.95\n"
            "shader_parameter/specular_strength = %s\n"
            "shader_parameter/halftone_enabled = true\n") % (kind, srgb(base), srgb(accent), srgb(ink), spec)


# ---------------------------------------------------------------- surface materials (same ids as the greybox)
MATERIALS = {
    "m_asphalt": surface(0, "5a4f48", "b89c76", "2a201a"),
    "m_sunken_dish": surface(0, "6a5d52", "b89c76", "2a201a"),
    "m_curb": surface(7, "a89680", "7d7060", "2e2a24"),
    "m_concrete_deck": surface(7, "8c7f70", "5e5348", "2e2a24"),
    "m_concrete_pier": surface(7, "857868", "5a5046", "2e2a24"),
    "m_cover_low": surface(6, "8a7050", "6a5238"),
    "m_wall_lower": surface(7, "7f7364", "55493f", "2a241e"),
    "m_wall_upper": surface(1, "c9a57d", "a07a56"),
    "m_shanty_accent": surface(2, "8a6c52", "5d7e7a", "2a1e18"),
    "m_lip": surface(7, "54493f", "3a3028", "1c1612"),
    "m_ramp": surface(7, "7a6e60", "54493f", "2e2a24"),
    "m_ledge": surface(7, "a08670", "6c5a48", "2e2a24"),
    "m_alcove": surface(1, "b8946f", "8f6c4c"),
    "m_bus": surface(4, "8f5a3c", "6a3a28", "2a1a14"),
}
for mat_id, body in MATERIALS.items():
    pattern = r'\[sub_resource type="ShaderMaterial" id="%s"\]\n.*?\n\n' % mat_id
    repl = '[sub_resource type="ShaderMaterial" id="%s"]\n%s\n' % (mat_id, body)
    text, n = re.subn(pattern, lambda _m: repl, text, count=1, flags=re.S)
    assert n == 1, mat_id


def drop(name_regex):
    """Drop greybox-only visual nodes (no collision) matching a node name regex."""
    global text
    blocks = re.split(r"\n\n(?=\[)", text)
    kept = [b for b in blocks if not re.match(r"\[node name=\"%s\"" % name_regex, b)]
    assert len(kept) < len(blocks), name_regex
    text = "\n\n".join(kept)


# the kit decks carry their own road stripes and rebar
drop(r"(OverpassRoadStripe[WE]|BrokenRebar_[WE]\d)")

# ---------------------------------------------------------------- read every collision box
BOX = re.compile(r'\[node name="([^"]+)" type="CSGBox3D" parent="([^"]+)"\]\ntransform = Transform3D\(([^)]*)\)\n'
                 r'(?:use_collision = true\n)?size = Vector3\(([^)]*)\)')
boxes = {}
for m in BOX.finditer(text):
    v = [float(x) for x in m.group(3).split(",")]
    size = [float(x) for x in m.group(4).split(",")]
    boxes.setdefault(m.group(1), {"parent": m.group(2), "origin": tuple(v[9:12]), "size": size})


def path(name, parent_hint=None):
    b = boxes[name]
    return "%s/%s" % (b["parent"], name)


nodes, late = [], []


def kit(parent, name, piece, pos=(0, 0, 0), yaw=0.0, scale=(1, 1, 1), into=None):
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    basis = [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]
    nums = ", ".join("%g" % round(v, 5) for v in basis + list(pos))
    (nodes if into is None else into).append(
        '[node name="%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n'
        'script = ExtResource("21_prop")\nglb_path = "res://art/env/level3/%s.glb"' % (name, parent, nums, piece))


# ---------------------------------------------------------------- the overpass
kit(path("OverpassWestSpan"), "Shell", "l3_op_deck_span")
kit(path("OverpassEastSpan"), "Shell", "l3_op_deck_span", yaw=180)
kit(path("OverpassWestAbutment"), "Shell", "l3_op_deck_abut")
kit(path("OverpassEastAbutment"), "Shell", "l3_op_deck_abut", yaw=180)
kit(path("OverpassBrokenBridge"), "Shell", "l3_op_deck_bridge", (0, 0.012, 0))
for n in ("OverpassColumn_W_Outer", "OverpassColumn_W_Inner", "OverpassColumn_E_Inner", "OverpassColumn_E_Outer"):
    kit(path(n), "Shell", "l3_op_column", yaw=0 if "_W_" in n else 180)

# ---------------------------------------------------------------- concrete piers and covers
for n in ("Pier_NorthCenter", "Pier_NW", "Pier_NE", "Pier_SouthCenter", "Pier_SW", "Pier_SE"):
    kit(path(n), "Shell", "l3_op_pier", scale=(boxes[n]["size"][0] / 3.4, 1, 1))
kit(path("LowCover_WestRing"), "Shell", "l3_op_stall_a")
kit(path("LowCover_EastRing"), "Shell", "l3_op_stall_b", yaw=180)
for n in ("LowCover_OverpassW", "LowCover_OverpassE"):
    kit(path(n), "Shell", "l3_op_barrier")

# ---------------------------------------------------------------- the satchel ledges: chalk lip, cracked faces
for side in ("NW", "NE"):
    kit(path("Ledge_%s" % side), "Shell", "l3_op_ledge")
    kit(path("Ledge_%s_Screen" % side), "Shell", "l3_op_ledge_face")
    kit(path("Ledge_%s_Post" % side), "Shell", "l3_op_column", scale=(1.2 / 1.6, 5.2 / 5.7, 1.2 / 2.2))

# ---------------------------------------------------------------- the north tunnel portal (on the header's south face)
hb = boxes["NorthTunnelHeader"]
kit(path("NorthTunnelHeader"), "Portal", "l3_op_portal", (0, -hb["origin"][1], 0.6))

# ---------------------------------------------------------------- shanty stacks on the upper walls (y 7 to 16)
STACK = ("a", "b", "c")
k = 0


def stacks(box_name, xs, yaw, local_y, face):
    """Stacks on a wall box: xs = positions along the wall in the box's own frame."""
    global k
    for x in xs:
        kit(path(box_name), "Stack%d" % k, "l3_stack_%s" % STACK[k % 3], face(x), yaw)
        k += 1


w_wall = boxes["WestWallUpper"]
stacks("WestWallUpper", (-10, -6, -2, 2, 6, 10), 90, -5.25, lambda z: (0.6, 7.0 - w_wall["origin"][1], z))
stacks("EastWallUpper", (-10, -6, -2, 2, 6, 10), -90, -5.25, lambda z: (-0.6, 7.0 - w_wall["origin"][1], z))
for ch in ("NWChamfer", "NEChamfer", "SWChamfer", "SEChamfer"):
    for x in (-6.0, -2.0, 2.0, 6.0):
        kit("Geometry/Walls/%s/WallUpper" % ch, "Stack%d" % k, "l3_stack_%s" % STACK[k % 3], (x, 7.0 - 12.25, 0.6), 0)
        k += 1
for name, world_x, yaw, z in (("NorthWallWestUpper", (-10.5, -6.0), 0, 0.6), ("SouthWallWestUpper", (-10.0, -6.0), 180, -0.6),
                              ("SouthWallEastUpper", (6.0, 10.0), 180, -0.6)):
    cx = boxes[name]["origin"][0]
    for wx in world_x:
        kit(path(name), "Stack%d" % k, "l3_stack_%s" % STACK[k % 3], (wx - cx, 7.0 - 12.25, z), yaw)
        k += 1

# ---------------------------------------------------------------- free dressing: buses and stalls flattened in the Brute's path
nodes.append('[node name="Dressing" type="Node3D" parent="."]')
kit("Dressing", "FlatBus_Avenue", "l3_op_bus_flat_a", (0.3, 0.012, -13.2), 4)
kit("Dressing", "FlatBus_West", "l3_op_bus_flat_b", (-4.4, 0.012, -16.2), 74)
for i, (x, z, yaw) in enumerate(((-7.6, 3.0, 20), (7.6, 2.6, -15), (-3.6, -3.2, 80))):
    kit("Dressing", "FlatStall%d" % i, "l3_op_stall_flat_%s" % "abc"[i % 3], (x, 0.012, z), yaw)

# ---------------------------------------------------------------- spawn chutes: tarp over the casing, curtain over the mouth
CHUTES = ["jackal_claw_west_%d" % i for i in range(1, 5)] + ["jackal_claw_east_%d" % i for i in range(1, 5)] + \
         ["jackal_pouncer_nw_ledge", "jackal_pouncer_ne_ledge"]
for n in CHUTES:
    assert 'name="%s"' % n in text, n
    kit("Arena/SpawnPoints/%s" % n, "Tarp", "l3_chute_tarp", into=late)
    kit("Arena/SpawnPoints/%s" % n, "Curtain", "l3_chute_curtain", (0, 0, -1.0), into=late)

# ---------------------------------------------------------------- external resources
ext = ('[ext_resource type="Shader" path="res://art/env/level3/bazaar_surface.gdshader" id="20_surface"]\n'
       '[ext_resource type="Script" path="res://art/env/level3/bazaar_prop.gd" id="21_prop"]\n')
text = text.replace("\n[sub_resource", ext + "\n[sub_resource", 1)
text = text.replace('[node name="NorthTunnelShutter"', "\n\n".join(nodes) + '\n\n[node name="NorthTunnelShutter"', 1)
text = text.rstrip("\n") + "\n\n" + "\n\n".join(late) + "\n"

count = len(re.findall(r"^\[(?:ext|sub)_resource", text, flags=re.M)) + 1
text = re.sub(r"load_steps=\d+", "load_steps=%d" % count, text)
open(SCENE, "w", encoding="utf-8", newline="").write(text.replace("\n", eol))
print("dressed", len(nodes) + len(late), "nodes")
