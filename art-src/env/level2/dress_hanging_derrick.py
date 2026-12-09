"""Dresses l2_a2_hanging_derrick.tscn (#414): swaps greybox materials for the world-space surface shader, hides the
greybox jib arms/cables and wreck boxes (all collision-free), and adds a `Dressing` node of kit props, a warm-white
exit frame, and the horizon wreck backdrop. Touches no collision node's transform, size or shape.

Run once on the greybox scene:  python art-src/env/level2/dress_hanging_derrick.py
Crane geometry from the greybox: mast head (0, 8.5, 0); jib tips (-9.5, 12, -5.5), (9.5, 12, -5.5), (0, 12, 11).
"""
import math
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SCENE = os.path.join(REPO, "game", "levels", "level2", "l2_a2_hanging_derrick.tscn")

text = open(SCENE, encoding="utf-8", newline="").read()
eol = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
assert 'name="Dressing"' not in text, "already dressed"


def srgb(h):
    return "Color(%s, 1)" % ", ".join("%.4f" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))


def surface(kind, base, accent, ink="2f2422"):
    return ("shader = ExtResource(\"30_surface\")\n"
            "shader_parameter/surface_kind = %d\n"
            "shader_parameter/albedo_color = %s\n"
            "shader_parameter/accent_color = %s\n"
            "shader_parameter/ink_color = %s\n"
            "shader_parameter/roughness_value = 0.95\n"
            "shader_parameter/specular_strength = 0.0\n") % (kind, srgb(base), srgb(accent), srgb(ink))


MATERIALS = {
    "m_floor": surface(4, "86705a", "86503a"),
    "m_wall": surface(1, "8a6249", "5f4a46"),
    "m_wall_hi": surface(3, "5d4a42", "7a4b36"),
    "m_alcove": surface(1, "a08a6a", "7e6a54"),
    "m_ramp": surface(2, "6f5c4c", "5a4a3e"),
    "m_cover": surface(3, "6d4c3a", "553a2d"),
    "m_crush": surface(3, "3f3837", "4a3a34"),
    "m_crush_cap": surface(3, "6d6c6c", "5a5555"),
    "m_cont_a": surface(3, "8e4b33", "6d3a2a"),
    "m_cont_b": surface(3, "4d6a6c", "3e5556"),
    "m_cont_c": surface(3, "a8844a", "86683a"),
    "m_cont_d": surface(3, "4d6a6c", "3e5556"),
}
for mat_id, body in MATERIALS.items():
    pattern = r'\[sub_resource type="ShaderMaterial" id="%s"\]\n.*?\n\n' % mat_id
    repl = '[sub_resource type="ShaderMaterial" id="%s"]\n%s\n' % (mat_id, body)
    text, n = re.subn(pattern, lambda _m: repl, text, flags=re.S)
    assert n == 1, mat_id

# greybox pieces the kit replaces (none of them has collision)
for name, parent in [("Jib1_Arm", "Derrick"), ("Jib1_Cable", "Derrick"), ("Jib2_Arm", "Derrick"),
                     ("Jib2_Cable", "Derrick"), ("Jib3_Arm", "Derrick"), ("Jib3_Cable", "Derrick"),
                     ("WreckSpire", "WreckLandmark"), ("WreckRib", "WreckLandmark")]:
    head = '[node name="%s" type="CSGBox3D" parent="Geometry/%s"]\n' % (name, parent)
    assert head in text and "use_collision" not in text.split(head)[1].split("\n\n")[0], name
    text = text.replace(head, head + "visible = false\n", 1)

nodes = []
PROP = 'script = ExtResource("31_prop")\nglb_path = "res://art/env/level2/%s.glb"'


def fmt(nums):
    return ", ".join("%g" % round(v, 5) for v in nums)


def prop(parent, name, piece, pos=(0, 0, 0), yaw=0.0, scale=(1, 1, 1)):
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    basis = [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]
    nodes.append('[node name="%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n%s'
                 % (name, parent, fmt(basis + list(pos)), PROP % piece))


def group(name, parent="Dressing"):
    nodes.append('[node name="%s" type="Node3D" parent="%s"]' % (name, parent))
    return "%s/%s" % (parent, name)


def sub(a, b):
    return [a[i] - b[i] for i in range(3)]


def add(a, b):
    return [a[i] + b[i] for i in range(3)]


def mul(a, k):
    return [v * k for v in a]


def norm(a):
    ln = math.sqrt(sum(v * v for v in a))
    return [v / ln for v in a]


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def frame(p0, p1):
    """Same frame as the kit's `frame`: z along p0 -> p1, y as close to world up as possible."""
    z = norm(sub(p1, p0))
    up = [0, 1, 0] if abs(z[1]) < 0.95 else [1, 0, 0]
    x = norm(cross(up, z))
    y = cross(z, x)
    return x, y, z


def aim(parent, name, piece, p0, p1, length_unit, ycol=1.0):
    """Place a piece whose local +Z runs 'length_unit' metres so that it spans p0 -> p1 (Godot Transform3D rows)."""
    x, y, z = frame(p0, p1)
    ln = math.sqrt(sum(v * v for v in sub(p1, p0)))
    cols = [x, mul(y, ycol), mul(z, ln / length_unit)]
    nums = [cols[c][r] for r in range(3) for c in range(3)] + list(p0)
    nodes.append('[node name="%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n%s'
                 % (name, parent, fmt(nums), PROP % piece))


nodes.append('[node name="Dressing" type="Node3D" parent="."]')

# ---- the derrick: carbody, lattice mast + gantry, three jibs, hook drops, pendants
HEAD = [0.0, 8.5, 0.0]
PEAK = [0.0, 13.1, 0.0]
TIPS = {"Jib1": [-9.5, 12.0, -5.5], "Jib2": [9.5, 12.0, -5.5], "Jib3": [0.0, 12.0, 11.0]}
crane = group("Crane")
prop(crane, "Carbody", "dd_base_shell", (0, 0, 0))
prop(crane, "Mast", "dd_mast", (0, 0, 0))
for jib, tip in TIPS.items():
    aim(crane, jib, "dd_jib", HEAD, tip, 11.52)
    prop(crane, jib + "_Drop", "dd_hook_drop", (tip[0], tip[1] + 0.05, tip[2]))
    x, y, z = frame(HEAD, tip)
    ln = math.sqrt(sum(v * v for v in sub(tip, HEAD)))
    lug = add(add(HEAD, mul(z, ln - 0.9)), mul(y, 0.58))
    aim(crane, jib + "_Pendant", "dd_pendant", PEAK, lug, 10.0)

# ---- Kite nests in the rigging: on the jib top chords and the mast head; torn tarp flags under the jibs
nests = group("KiteNests")


def on_jib(jib, t, lift):
    tip = TIPS[jib]
    x, y, z = frame(HEAD, tip)
    ln = math.sqrt(sum(v * v for v in sub(tip, HEAD)))
    half = 0.4 * (1 - 0.45 * t)
    return add(add(HEAD, mul(z, ln * t)), mul(y, half + 0.04 + lift))


for name, jib, t, yaw, s in [("Nest_Jib1_a", "Jib1", 0.34, 20, 1.0), ("Nest_Jib1_b", "Jib1", 0.66, 140, 0.8),
                             ("Nest_Jib2", "Jib2", 0.5, 250, 1.0), ("Nest_Jib3", "Jib3", 0.4, 70, 1.0)]:
    p = on_jib(jib, t, -0.08)
    prop(nests, name, "dd_kite_nest", p, yaw, (s, s, s))
prop(nests, "Nest_MastHead", "dd_kite_nest", (-0.55, 9.03, 0.6), 200, (0.75, 0.75, 0.75))

flags = group("Flags")
for name, jib, t in [("Flag_Jib1", "Jib1", 0.78), ("Flag_Jib2", "Jib2", 0.62), ("Flag_Jib3", "Jib3", 0.8),
                     ("Flag_Jib3b", "Jib3", 0.5)]:
    tip = TIPS[jib]
    x, y, z = frame(HEAD, tip)
    ln = math.sqrt(sum(v * v for v in sub(tip, HEAD)))
    p = add(add(HEAD, mul(z, ln * t)), [0, -0.4, 0])
    yaw = math.degrees(math.atan2(-z[2], z[0]))
    prop(flags, name, "dd_tarp_flag", p, yaw, (1, 0.85, 1))

# ---- scrap berms (skins over the four 6.5 x 2.4 x 7 collision boxes; front faces the yard)
berms = group("Berms")
for name, x, z, yaw in [("Berm_NW", -15.75, -8.5, 0), ("Berm_SW", -15.75, 8.5, 0),
                        ("Berm_NE", 15.75, -8.5, 180), ("Berm_SE", 15.75, 8.5, 180)]:
    prop(berms, name, "dd_berm_skin", (x, 0, z), yaw)

# ---- wall crests: jagged scrap sheet, posts and strung cable on the wall tops (y 16.5)
crests = group("WallCrests")
i = 0
for z in (-13.5, -4.5, 4.5, 13.5):
    prop(crests, "CrestW%d" % i, "dd_wall_crest", (-19.5, 16.5, z), 90)
    prop(crests, "CrestE%d" % i, "dd_wall_crest", (19.5, 16.5, z), -90)
    i += 1
i = 0
for x in (-13.0, -5.0, 5.0, 13.0):
    prop(crests, "CrestN%d" % i, "dd_wall_crest", (x, 16.5, -17.5), 0)
    prop(crests, "CrestS%d" % i, "dd_wall_crest", (x, 16.5, 17.5), 180)
    i += 1

# ---- siphon cables: the web from jib tips and the mast peak out to the wall tops, and the runs to the wreck
cables = group("Cables")
web = [("Web_J1_W", TIPS["Jib1"], (-18.8, 16.0, -8.0), 1.6), ("Web_J1_N", TIPS["Jib1"], (-9.0, 16.1, -16.9), 1.6),
       ("Web_J2_E", TIPS["Jib2"], (18.8, 16.0, -8.0), 1.6), ("Web_J2_N", TIPS["Jib2"], (9.0, 16.1, -16.9), 1.6),
       ("Web_J3_W", TIPS["Jib3"], (-8.0, 16.1, 16.9), 1.6), ("Web_J3_E", TIPS["Jib3"], (8.0, 16.1, 16.9), 1.6),
       ("Relay_W", PEAK, (-2.6, 16.3, -16.8), 3.2), ("Relay_E", PEAK, (2.6, 16.3, -16.8), 3.2),
       ("WreckRun_W", (-2.6, 16.3, -16.8), (-10.0, 33.0, -140.0), 6.0),
       ("WreckRun_E", (2.6, 16.3, -16.8), (4.0, 31.0, -140.0), 6.0)]
for name, p0, p1, sag in web:
    aim(cables, name, "cp_cable_span", list(p0), list(p1), 10.0, ycol=sag)

# ---- spawn chute screens: tarp strips and chains in front of every SpawnChute mouth
chute_re = re.compile(r'\[node name="(\w+)" parent="Arena/SpawnPoints" instance=ExtResource\("chute"\)\]\n'
                      r'transform = Transform3D\(([^)]*)\)')
screens = group("ChuteScreens")
for m in chute_re.finditer(text):
    nodes.append('[node name="Screen_%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n%s'
                 % (m.group(1), screens, m.group(2), PROP % "dd_chute_screen"))
assert len(chute_re.findall(text)) == 10

# ---- yard litter on the floor against the north/south walls (visual only, clear of the chutes and the alcove)
scrap = group("ScrapPiles")
for k, (piece, x, z, yaw, s) in enumerate([("a", -14.6, -16.0, 0, 0.55), ("b", 14.6, -16.0, 0, 0.55),
                                           ("b", -14.6, 16.0, 180, 0.55), ("a", 14.6, 16.0, 180, 0.55),
                                           ("a", -6.2, -16.0, 0, 0.45), ("b", 6.2, -16.0, 0, 0.45)]):
    prop(scrap, "Pile%d" % k, "cp_scrap_pile_" + piece, (x, 0, z), yaw, (s, s, s))

# ---- the rigger's cache (D-003 story placeholder): on the carbody deck behind the mast, by the counterweight
prop("Dressing", "RiggerCache", "dd_rigger_cache", (1.55, 2.2, -1.55), 35)

# ---- exit: warm-white frame and chevron plate over the north gap, the only wayfinding colour in the yard
nodes.append('[node name="ExitFrame" type="Node3D" parent="Dressing"]')
for name, size, pos in [("PillarL", (0.36, 3.5, 0.14), (-1.9, 1.75, -16.9)),
                        ("PillarR", (0.36, 3.5, 0.14), (1.9, 1.75, -16.9)),
                        ("Lintel", (4.1, 0.34, 0.14), (0, 3.33, -16.9))]:
    nodes.append('[node name="%s" type="MeshInstance3D" parent="Dressing/ExitFrame"]\n'
                 'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %g, %g, %g)\nmesh = SubResource("exit_box_%s")'
                 % (name, pos[0], pos[1], pos[2], name.lower()))
nodes.append('[node name="ExitWayfindingLight" type="OmniLight3D" parent="Dressing/ExitFrame"]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 3.0, -14.8)\n'
             'light_color = Color(1, 0.9569, 0.8784, 1)\nlight_energy = 2.0\nomni_range = 9.0')
prop("Dressing/ExitFrame", "Chevrons", "dd_exit_chevron", (0, 4.15, -16.95))

# ---- horizon wreck: the shared backdrop at 35% of the sky (replaces the greybox spire boxes)
nodes.append('[node name="WreckBackdrop" parent="." instance=ExtResource("32_wreck")]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -4, -150)\n'
             'scale_factor = 0.35\nview_distance_m = 150.0')

ext = ('[ext_resource type="Shader" path="res://art/env/level2/derrick_surface.gdshader" id="30_surface"]\n'
       '[ext_resource type="Script" path="res://art/env/level2/crusher_pit_prop.gd" id="31_prop"]\n'
       '[ext_resource type="PackedScene" path="res://levels/props/wreck_backdrop.tscn" id="32_wreck"]\n')
text = text.replace("\n[sub_resource", ext + "\n[sub_resource", 1)
warm = ('[sub_resource type="StandardMaterial3D" id="exit_warm_mat"]\nalbedo_color = Color(0.95, 0.91, 0.82, 1)\n'
        'roughness = 0.85\nemission_enabled = true\nemission = Color(1, 0.9569, 0.8784, 1)\n'
        'emission_energy_multiplier = 0.25\n\n')
for nm, sz in (("pillarl", (0.36, 3.5, 0.14)), ("pillarr", (0.36, 3.5, 0.14)), ("lintel", (4.1, 0.34, 0.14))):
    warm += ('[sub_resource type="BoxMesh" id="exit_box_%s"]\nmaterial = SubResource("exit_warm_mat")\n'
             'size = Vector3(%g, %g, %g)\n\n' % ((nm,) + sz))
text = text.replace('[sub_resource type="BoxShape3D" id="trigger_shape"]',
                    warm + '[sub_resource type="BoxShape3D" id="trigger_shape"]', 1)
text = text.replace('[node name="GrapplePoints" type="Node3D" parent="."]',
                    "\n\n".join(nodes) + '\n\n[node name="GrapplePoints" type="Node3D" parent="."]', 1)

count = len(re.findall(r"^\[(?:ext|sub)_resource", text, flags=re.M)) + 1
text = re.sub(r"load_steps=\d+", "load_steps=%d" % count, text, count=1)
open(SCENE, "w", encoding="utf-8", newline="").write(text.replace("\n", eol))
print("dressed", len(nodes), "nodes")
