"""Dresses l2_a1_crusher_pit.tscn (#400): swaps greybox materials, adds a `Dressing` node of kit props and
a warm-white exit frame. Touches no collision node's transform, size or shape.

Run once on the greybox scene:  python art-src/env/level2/dress_crusher_pit.py
"""
import math
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SCENE = os.path.join(REPO, "game", "levels", "level2", "l2_a1_crusher_pit.tscn")

text = open(SCENE, encoding="utf-8", newline="").read()
eol = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
assert 'name="Dressing"' not in text, "already dressed"


def srgb(h):
    return "Color(%s, 1)" % ", ".join("%.4f" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))


def surface(kind, base, accent, ink="2f2422"):
    return ("shader = ExtResource(\"20_surface\")\n"
            "shader_parameter/surface_kind = %d\n"
            "shader_parameter/albedo_color = %s\n"
            "shader_parameter/accent_color = %s\n"
            "shader_parameter/ink_color = %s\n"
            "shader_parameter/roughness_value = 0.95\n"
            "shader_parameter/specular_strength = 0.0\n") % (kind, srgb(base), srgb(accent), srgb(ink))


MATERIALS = {
    "m_floor": surface(0, "6a5b52", "86503a"),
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

nodes = []


def prop(parent, name, piece, pos=(0, 0, 0), yaw=0.0, scale=(1, 1, 1)):
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    basis = [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]
    nums = ", ".join("%g" % round(v, 5) for v in basis + list(pos))
    nodes.append('[node name="%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n'
                 'script = ExtResource("21_prop")\nglb_path = "res://art/env/level2/%s.glb"' % (name, parent, nums, piece))


def group(name, parent="Dressing"):
    nodes.append('[node name="%s" type="Node3D" parent="%s"]' % (name, parent))
    return "%s/%s" % (parent, name)


nodes.append('[node name="Dressing" type="Node3D" parent="."]')

# containers: (node, piece, centre x, centre z, bottom y, wide (m), door faces +z (yaw 0) or -z (yaw 180))
cont = group("Containers")
for name, piece, x, z, y, wide, yaw in [
        ("NW1_0", "rust", -14.25, -12, 0, 5.44, 0), ("NW1_1", "teal", -8.75, -12, 0, 5.44, 0),
        ("NE1_0", "teal", 8.75, -12, 0, 5.44, 0), ("NE1_1", "ochre", 14.25, -12, 0, 5.44, 0),
        ("SW1_0", "ochre", -14.25, 12, 0, 5.44, 180), ("SW1_1", "teal", -8.75, 12, 0, 5.44, 180),
        ("SE1_0", "teal", 8.75, 12, 0, 5.44, 180), ("SE1_1", "rust", 14.25, 12, 0, 5.44, 180),
        ("NW2_0", "teal", -14.5, -12, 2.6, 4.94, 0), ("SE2_0", "ochre", 14.5, 12, 2.6, 4.94, 180)]:
    prop(cont, name, "cp_container_" + piece, (x, y, z), yaw, (wide / 5.44, 1, 1))

press = group("CrusherBlocks")
prop(press, "PressHead_W", "cp_press_head", (-6.2, 0, 0))
prop(press, "PressHead_E", "cp_press_head", (6.2, 0, 0), 180)

# the compactor's platens on the three walls the player sees: the arena landmark, readable from the entry
walls = group("CrusherWalls")
prop(walls, "PlatenNorth", "cp_crusher_wall", (0, 5.4, -14.98))
prop(walls, "PlatenWest", "cp_crusher_wall", (-16.98, 5.4, 0), 90, (0.88, 0.9, 1))
prop(walls, "PlatenEast", "cp_crusher_wall", (16.98, 5.4, 0), -90, (0.88, 0.9, 1))
for i, (x, z, yaw) in enumerate([(-16.98, -6.2, 90), (-16.98, 6.2, 90), (16.98, -6.2, -90), (16.98, 6.2, -90)]):
    prop(walls, "Bay%d" % i, "cp_wall_bay", (x, 0, z), yaw, (4.8 / 3.4, 1, 1))

cover = group("Cover")
for name, x, z, yaw, wide in [("LowCover_N", 0, -6.5, 0, 4.0), ("LowCover_S", 0, 6.5, 180, 4.0),
                              ("LowCover_W", -12, 0, 90, 4.5), ("LowCover_E", 12, 0, -90, 4.5),
                              ("LowCover_NWi", -12.5, -6, 0, 3.5), ("LowCover_SEi", 12.5, 6, 180, 3.5)]:
    prop(cover, name, "cp_cover_low", (x, 0, z), yaw, (wide / 4.0, 1, 1))

ladders = group("Ladders")
for i, (x, y, z, yaw) in enumerate([(-15.9, 0, -8.97, 0), (15.9, 0, -8.97, 0), (-15.9, 0, 8.97, 180),
                                    (15.9, 0, 8.97, 180), (-16.2, 2.6, -8.97, 0), (16.2, 2.6, 8.97, 180)]):
    prop(ladders, "Ladder%d" % i, "cp_ladder", (x, y, z), yaw)

scrap = group("ScrapPiles")
for i, (piece, x, z, yaw, s) in enumerate([
        ("a", -16.1, -8.0, 90, 0.6), ("b", 16.1, 8.0, -90, 0.6), ("a", -4.6, -14.0, 0, 0.55),
        ("b", 4.6, -14.0, 0, 0.55), ("b", -16.1, 5.6, 90, 0.5), ("a", 16.1, -5.6, -90, 0.5)]):
    prop(scrap, "Pile%d" % i, "cp_scrap_pile_" + piece, (x, 0, z), yaw, (s, s, s))

# spawn chute hoods (a container lip + hanging plates screen each mouth from the pit floor)
hoods = group("ChuteHoods")
for name, x, y, z, yaw in [("West_a", -15.1, 0, -2.2, 0), ("West_b", -15.1, 0, 2.2, 0), ("East_a", 15.1, 0, -2.2, 180),
                           ("East_b", 15.1, 0, 2.2, 180), ("NERoof", 15.1, 2.6, -12, 180), ("SWRoof", -15.1, 2.6, 12, 0)]:
    prop(hoods, name, "cp_chute_hood", (x, y, z), yaw)

# overhead siphon cables: three spans across the pit, two bundles running out to the wreck
cables = group("Cables")


def span(name, p0, p1, sag_scale=1.0):
    d = [p1[i] - p0[i] for i in range(3)]
    ln = math.sqrt(sum(v * v for v in d))
    z = [v / ln for v in d]
    x = [z[2], 0.0, -z[0]]  # up (0,1,0) x z, normalised
    xl = math.sqrt(x[0] ** 2 + x[2] ** 2)
    x = [v / xl for v in x]
    y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]]
    cols = [x, [v * sag_scale for v in y], [v * ln / 10.0 for v in z]]
    # Godot Transform3D(basis rows..., origin): rows are the matrix rows, columns are the axes above
    nums = [cols[c][r] for r in range(3) for c in range(3)] + list(p0)
    nodes.append('[node name="%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n'
                 'script = ExtResource("21_prop")\nglb_path = "res://art/env/level2/cp_cable_span.glb"'
                 % (name, cables, ", ".join("%g" % round(v, 5) for v in nums)))


SPAN_SAG = 2.2
for i, z in enumerate((-8.0, 0.5, 8.0)):
    span("Span%d" % i, (-17.0, 13.6, z), (17.0, 13.6, z), SPAN_SAG)
span("SpanHigh", (-17.0, 15.2, -4.0), (17.0, 15.2, -4.0), 1.2)
span("WreckBundleW", (-6.0, 15.7, -14.8), (-14.0, 31.0, -140.0), 6.0)
span("WreckBundleE", (5.0, 15.7, -14.8), (2.0, 31.0, -140.0), 6.0)


def sag_y(x, y0):
    t = (x + 17.0) / 34.0
    return y0 - SPAN_SAG * 0.8 * 4 * t * (1 - t)


hooks = group("Hooks")
for name, x, z, y0 in [("HookW", -9.0, -8.0, 13.6), ("HookE", 9.0, 0.5, 13.6), ("HookS", -3.0, 8.0, 13.6)]:
    prop(hooks, name, "cp_hook_plate", (x, sag_y(x, y0) - 0.1, z), 25 if x < 0 else -35)

cages = group("Cages")
prop(cages, "CageSW", "cp_cage_half", (-11.6, 2.606, 13.9), 180)
prop(cages, "CageNE", "cp_cage_half", (11.6, 2.606, -13.9), 0)

# ---- warm-white exit frame (visual only) and its light: the only wayfinding colour in the arena
nodes.append('[node name="ExitFrame" type="Node3D" parent="Dressing"]')
for name, size, pos in [("PillarL", (0.36, 3.5, 0.14), (-1.88, 1.75, -14.92)),
                        ("PillarR", (0.36, 3.5, 0.14), (1.88, 1.75, -14.92)),
                        ("Lintel", (4.1, 0.34, 0.14), (0, 3.33, -14.92))]:
    nodes.append('[node name="%s" type="MeshInstance3D" parent="Dressing/ExitFrame"]\n'
                 'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %g, %g, %g)\nmesh = SubResource("exit_box_%s")'
                 % (name, pos[0], pos[1], pos[2], name.lower()))
nodes.append('[node name="ExitWayfindingLight" type="OmniLight3D" parent="Dressing/ExitFrame"]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 3.0, -12.8)\n'
             'light_color = Color(1, 0.9569, 0.8784, 1)\nlight_energy = 2.0\nomni_range = 9.0')

ext = ('[ext_resource type="Shader" path="res://art/env/level2/crusher_surface.gdshader" id="20_surface"]\n'
       '[ext_resource type="Script" path="res://art/env/level2/crusher_pit_prop.gd" id="21_prop"]\n')
text = text.replace("\n[sub_resource", ext + "\n[sub_resource", 1)
warm = ('[sub_resource type="StandardMaterial3D" id="exit_warm_mat"]\nalbedo_color = Color(0.95, 0.91, 0.82, 1)\n'
        'roughness = 0.85\nemission_enabled = true\nemission = Color(1, 0.9569, 0.8784, 1)\n'
        'emission_energy_multiplier = 0.25\n\n')
for nm, sz in (("pillarl", (0.36, 3.5, 0.14)), ("pillarr", (0.36, 3.5, 0.14)), ("lintel", (4.1, 0.34, 0.14))):
    warm += ('[sub_resource type="BoxMesh" id="exit_box_%s"]\nmaterial = SubResource("exit_warm_mat")\n'
             'size = Vector3(%g, %g, %g)\n\n' % ((nm,) + sz))
text = text.replace('[sub_resource type="BoxShape3D" id="trigger_shape"]', warm + '[sub_resource type="BoxShape3D" id="trigger_shape"]', 1)
text = text.replace('[node name="GrapplePoints" type="Node3D" parent="."]', "\n\n".join(nodes) + '\n\n[node name="GrapplePoints" type="Node3D" parent="."]', 1)

count = len(re.findall(r"^\[(?:ext|sub)_resource", text, flags=re.M)) + 1
text = re.sub(r"load_steps=\d+", "load_steps=%d" % count, text, count=1)
open(SCENE, "w", encoding="utf-8", newline="").write(text.replace("\n", eol))
print("dressed", len(nodes), "nodes")
