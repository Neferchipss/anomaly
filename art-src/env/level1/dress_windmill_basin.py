"""Dresses l1_a2_windmill_basin.tscn (#342): swaps greybox materials, removes visual-only greybox
meshes and adds a `Dressing` node of kit props. Touches no collision node's transform or size.

Run once on the greybox scene:  python art-src/env/level1/dress_windmill_basin.py
"""
import math
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SCENE = os.path.join(REPO, "game", "levels", "level1", "l1_a2_windmill_basin.tscn")

text = open(SCENE, encoding="utf-8", newline="").read()
eol = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
assert 'name="Dressing"' not in text, "already dressed"


def srgb(h):
    return "Color(%s, 1)" % ", ".join("%.4f" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))


# ---- surface materials replace the flat greybox ones (same ids, so nodes keep pointing at them)
def surface(kind, base, accent, halftone=True):
    return ("shader = ExtResource(\"20_surface\")\n"
            "shader_parameter/surface_kind = %d\n"
            "shader_parameter/albedo_color = %s\n"
            "shader_parameter/accent_color = %s\n"
            "shader_parameter/roughness_value = 0.95\n"
            "shader_parameter/specular_strength = 0.0\n"
            "shader_parameter/halftone_enabled = %s\n") % (kind, srgb(base), srgb(accent), str(halftone).lower())


MATERIALS = {
    "sand_floor_mat": surface(0, "c1ac91", "cfbb98"),
    "dune_mat": surface(3, "b9a27e", "a08763"),
    "terrace_mat": surface(3, "ab9370", "937a5b"),
    "wall_lower_mat": surface(1, "a8967d", "6f655b"),
    "wall_upper_mat": surface(2, "8c6a50", "716c68"),
    "cover_low_mat": surface(1, "6e6254", "5a5149"),
    "cover_high_mat": surface(4, "6a605a", "855a41"),
    "pylon_mat": surface(4, "5c5a5c", "7c533d"),
}
for mat_id, body in MATERIALS.items():
    pattern = r'\[sub_resource type="StandardMaterial3D" id="%s"\]\n.*?\n\n' % mat_id
    repl = '[sub_resource type="ShaderMaterial" id="%s"]\n%s\n' % (mat_id, body)
    text, n = re.subn(pattern, lambda _m: repl, text, flags=re.S)
    assert n == 1, mat_id
extra = '[sub_resource type="ShaderMaterial" id="plank_mat"]\n%s\n' % surface(5, "85715a", "6a5a48")
text = text.replace('[sub_resource type="StandardMaterial3D" id="exit_warm_mat"]',
                    extra + '[sub_resource type="StandardMaterial3D" id="exit_warm_mat"]', 1)
# the entry overlook is a plank deck
text = text.replace('size = Vector3(6.8, 1, 8.8)\nmaterial = SubResource("terrace_mat")',
                    'size = Vector3(6.8, 1, 8.8)\nmaterial = SubResource("plank_mat")')


# ---- drop greybox-only visuals (none of these has collision)
def drop(name_regex):
    global text
    blocks = re.split(r"\n\n(?=\[)", text)
    blocks = [b for b in blocks if not re.match(r"\[(node|sub_resource) %s[ \]]" % name_regex, b)]
    text = "\n\n".join(blocks)


drop(r'name="(GridLines|XMinus10|XMinus5|X0|X5|X10|ZMinus10|ZMinus5|Z0|Z5|Z10)"')
drop(r'name="(PylonNacelle|PylonTailVane|PylonEmblemPlacard|HubCap|BladePivot[123]|BladeMesh|SparMesh)"')
drop(r'type="(BoxMesh|CylinderMesh)" id="(grid_line_x|grid_line_z|rotor_hub_mesh|rotor_blade_mesh|rotor_spar_mesh)"')
drop(r'type="StandardMaterial3D" id="(grid_mat|blade_mat)"')


# ---- props
nodes = []
used = []


def prop(parent, name, piece, pos=(0, 0, 0), yaw=0.0, scale=(1, 1, 1)):
    if piece not in used:
        used.append(piece)
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    basis = [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]
    nums = ", ".join("%g" % round(v, 5) for v in basis + list(pos))
    nodes.append('[node name="%s" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n'
                 'script = ExtResource("21_prop")\nglb_path = "res://art/env/level1/%s.glb"' % (name, parent, nums, piece))


def group(name, parent="Dressing"):
    nodes.append('[node name="%s" type="Node3D" parent="%s"]' % (name, parent))
    return "%s/%s" % (parent, name)


nodes.append('[node name="Dressing" type="Node3D" parent="."]')

mill = group("Windmill")
prop(mill, "Tower", "wb_mill_tower")
prop(mill, "WellHead", "wb_wellhead")

cover = group("Cover")
prop(cover, "TankNW", "wb_tank_high", (-6.2, 0, -6.8))
prop(cover, "TankNE", "wb_tank_high", (6.2, 0, -6.8), 180)
prop(cover, "TroughNorth", "wb_trough_low", (0, 0, -8.4), 0, (3.6 / 3.2, 1, 1))
prop(cover, "TroughSW", "wb_trough_low", (-5.6, 0, 6.8), 180)
prop(cover, "TroughSE", "wb_trough_low", (5.6, 0, 6.8))
prop(cover, "TroughWestRidge", "wb_trough_low", (-10.1, 2.4, 0), 90, (3.8 / 3.2, 1, 0.75 / 0.85))
prop(cover, "TroughEastRidge", "wb_trough_low", (10.1, 2.4, 0.4), -90, (3.8 / 3.2, 1, 0.75 / 0.85))
prop(cover, "Crates", "wb_crates", (-8.8, 0, 11.8), 30)

# wall bays: (name, face centre, yaw, from, to) with `from`/`to` measured along the wall
walls = group("Walls")
RUNS = [
    ("West", (-16, 0), 90, -7.0, 7.0, 4),
    ("East", (16, 0), -90, -7.0, 7.0, 4),
    ("NorthW", (0, -14), 0, -9.2, -2.3, 2),
    ("NorthE", (0, -14), 0, 2.3, 9.2, 2),
    ("SouthW", (0, 14), 180, 2.9, 9.2, 2),
    ("SouthE", (0, 14), 180, -9.2, -2.9, 2),
    ("ChamferNW", (-12.5, -10.5), 45, -4.9, 4.9, 3),
    ("ChamferSW", (-12.5, 10.5), 135, -4.9, 4.9, 3),
    ("ChamferSE", (12.5, 10.5), -135, -4.9, 4.9, 3),
    ("ExitL", (12.5, -10.5), -45, -4.9, -2.5, 1),
    ("ExitR", (12.5, -10.5), -45, 2.5, 4.9, 1),
]


def along(centre, yaw, u, out=0.0, y=0.0):
    a = math.radians(yaw)
    return (centre[0] + math.cos(a) * u + math.sin(a) * out, y, centre[1] - math.sin(a) * u + math.cos(a) * out)


k = 0
for name, centre, yaw, u0, u1, count in RUNS:
    w = (u1 - u0) / count
    for i in range(count):
        piece = "wb_wall_bay_b" if (k * 5) % 3 == 1 else "wb_wall_bay_a"
        prop(walls, "%s%d" % (name, i), piece, along(centre, yaw, u0 + w * (i + 0.5)), yaw, (w / 3.4, 1, 1))
        k += 1

pipes = group("Pipes")
for i, (centre, yaw, u, y) in enumerate([
        ((-16, 0), 90, -4.0, 4.2), ((-16, 0), 90, 0.0, 4.2), ((-16, 0), 90, 4.0, 4.2),
        ((16, 0), -90, -2.0, 4.0), ((16, 0), -90, 2.0, 4.0),
        ((0, -14), 0, -6.8, 3.6), ((-12.5, -10.5), 45, 1.6, 3.6), ((-12.5, -10.5), 45, -2.4, 3.6),
        ((-12.5, 10.5), 135, 0.0, 3.4), ((12.5, 10.5), -135, 0.0, 3.4)]):
    prop(pipes, "Run%d" % i, "wb_pipe_run", along(centre, yaw, u, 0.02, y), yaw)
for i, (centre, yaw, u) in enumerate([((0, -14), 0, -4.6), ((-12.5, 10.5), 135, 2.2), ((12.5, 10.5), -135, -2.2)]):
    prop(pipes, "Drop%d" % i, "wb_pipe_drop", along(centre, yaw, u), yaw)

fences = group("Fences")
for i, (centre, yaw, u, y) in enumerate([
        ((-16, 0), 90, -2.4, 2.4), ((-16, 0), 90, 2.4, 2.4), ((16, 0), -90, -2.8, 2.4), ((16, 0), -90, 2.0, 2.4),
        ((-12.5, -10.5), 45, -0.6, 0.0), ((12.5, 10.5), -135, 2.0, 0.0), ((0, 14), 180, 6.4, 0.0)]):
    prop(fences, "Fence%d" % i, "wb_fence", along(centre, yaw, u, 0.06, y), yaw)

debris = group("Debris")
for i, (piece, pos, yaw) in enumerate([
        ("wb_debris_a", (-3.0, 0, 1.4), 70), ("wb_debris_b", (2.7, 0, -2.0), -40),
        ("wb_debris_a", (-13.6, 0, -8.2), 45), ("wb_debris_b", (-13.2, 0, 8.8), 135),
        ("wb_debris_b", (13.4, 0, 8.6), -150), ("wb_debris_a", (7.4, 0, 13.2), 180),
        ("wb_debris_a", (-4.2, 0, -13.3), 10), ("wb_debris_b", (4.4, 0, -13.2), -15),
        ("wb_debris_a", (-15.1, 2.4, -3.9), 90), ("wb_debris_b", (15.2, 2.4, 4.2), -90),
        ("wb_debris_a", (1.9, 3.5, 20.8), 25)]):
    prop(debris, "Pile%d" % i, piece, pos, yaw)

# shared with the Dry Cistern kit (#335): walk-over litter, drains, rubble at the wall feet
shared = group("CisternKit")
for i, (piece, pos, yaw) in enumerate([
        ("floor_scatter_a", (-8.4, 0, -2.6), 0), ("floor_scatter_b", (8.2, 0, 3.0), 90),
        ("floor_scatter_a", (-2.6, 0, 11.0), 200), ("floor_scatter_b", (3.4, 0, -11.2), 40),
        ("floor_scatter_a", (10.2, 0, -8.0), 130), ("drain_grate", (-3.4, 0, -4.4), 20),
        ("drain_grate", (3.6, 0, 4.6), -15), ("rubble_cluster_a", (-9.4, 0, -12.9), 30),
        ("rubble_cluster_b", (-9.0, 0, 13.0), 160), ("rubble_cluster_a", (9.6, 0, 12.7), -120)]):
    prop(shared, "Shared%d" % i, piece, pos, yaw)
    nodes[-1] = nodes[-1].replace('ExtResource("21_prop")', 'ExtResource("23_cistern")')
    if piece.startswith("rubble_cluster"):  # the SAM 3D pile (#1675), same spots
        nodes[-1] = nodes[-1].replace("res://art/env/level1/%s.glb" % piece, "res://art/props/sam3d/rubble_pile.glb")

prop("Geometry/CentralTurbine/TurbineRotor", "Wheel", "wb_mill_wheel", scale=(0.86, 0.86, 1))
wheel = nodes.pop()
text = text.replace('\n\n[node name="Cover" type="Node3D" parent="Geometry"]',
                    "\n\n" + wheel + '\n\n[node name="Cover" type="Node3D" parent="Geometry"]', 1)

ext = ('[ext_resource type="Shader" path="res://art/env/level1/windmill_surface.gdshader" id="20_surface"]\n'
       '[ext_resource type="Script" path="res://art/env/level1/windmill_basin_prop.gd" id="21_prop"]\n'
       '[ext_resource type="Script" path="res://art/env/level1/dry_cistern_prop.gd" id="23_cistern"]\n')
text = text.replace("\n[sub_resource", ext + "\n[sub_resource", 1)
text = text.replace('[node name="NorthBreachShutter"', "\n\n".join(nodes) + '\n\n[node name="NorthBreachShutter"', 1)
# locked-exit wayfinding (DESIGN.md arena rules): black-and-bone chevrons that ride the exit slab
text = text.replace("\n[sub_resource",
                    '\n[ext_resource type="Shader" path="res://levels/props/spatial_prop_hazard_chevron.gdshader" '
                    'id="22_chevron"]\n[sub_resource', 1)
text = text.replace('[sub_resource type="BoxShape3D" id="trigger_shape"]',
                    '[sub_resource type="ShaderMaterial" id="chevron_mat"]\nshader = ExtResource("22_chevron")\n\n'
                    '[sub_resource type="BoxMesh" id="chevron_band"]\nmaterial = SubResource("chevron_mat")\n'
                    'size = Vector3(3.5, 0.62, 0.43)\n\n[sub_resource type="BoxShape3D" id="trigger_shape"]', 1)
text = text.replace('[node name="SpawnPoints" type="Node3D" parent="Arena"]',
                    '[node name="LockedChevrons" type="MeshInstance3D" parent="Arena/Doors/ExitDoor/Slab"]\n'
                    'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.6, 0)\nmesh = SubResource("chevron_band")\n\n'
                    '[node name="SpawnPoints" type="Node3D" parent="Arena"]', 1)

count = len(re.findall(r"^\[(?:ext|sub)_resource", text, flags=re.M)) + 1
text = re.sub(r"load_steps=\d+", "load_steps=%d" % count, text)
open(SCENE, "w", encoding="utf-8", newline="").write(text.replace("\n", eol))
print("dressed", len(nodes), "nodes")
