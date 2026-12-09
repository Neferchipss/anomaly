"""Dresses the Level 1 exit connector (#371) as the last stretch of the dead irrigation works.
Visual only: swaps greybox materials for the comic surface shader, appends a `Dressing` node and a
warm-white gate fill. No existing node is moved and no collision is added.

Run once on the undressed scene, from the repo root:  python art-src/env/level1/dress_exit.py
"""
import math
import random
import re

PATH = "game/levels/level1/l1_c2_exit_connector.tscn"
KIT = "res://art/env/level1/"
rnd = random.Random(371)

text = open(PATH, encoding="utf-8").read()
assert 'name="Dressing"' not in text, "already dressed: restore the scene first"
nodes = ['\n[node name="Dressing" type="Node3D" parent="."]\n']
count = 0


def xform(pos, yaw=0.0, scale=(1, 1, 1)):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    sx, sy, sz = scale
    v = [c * sx, 0, s * sz, 0, sy, 0, -s * sx, 0, c * sz, *pos]
    return "Transform3D(%s)" % ", ".join("%g" % round(n, 5) for n in v)


def prop(piece, pos, yaw=0.0, scale=1.0, outline=True):
    global count
    if not isinstance(scale, (tuple, list)):
        scale = (scale, scale, scale)
    count += 1
    nodes.append('\n[node name="%s_%03d" type="Node3D" parent="Dressing"]\ntransform = %s\nscript = ExtResource("kit")\n'
                 'glb_path = "%s%s.glb"\n%s' % (piece, count, xform(pos, yaw, scale), KIT, piece,
                                                "" if outline else "outline = false\n"))


def light(pos, energy, rng):
    global count
    count += 1
    nodes.append('\n[node name="WarmSlot_%03d" type="OmniLight3D" parent="Dressing"]\ntransform = %s\n'
                 'light_color = Color(1, 0.9569, 0.8784, 1)\nlight_energy = %g\nomni_range = %g\n'
                 % (count, xform(pos), energy, rng))


def comic(mat_id, rgb, spec=0.05, tint=0.5):
    global text
    pattern = r'\[sub_resource type="StandardMaterial3D" id="%s"\]\n(?:[a-z_]+ = .*\n)+' % mat_id
    block = ('[sub_resource type="ShaderMaterial" id="%s"]\nshader = ExtResource("comic")\n'
             'shader_parameter/albedo_color = Color(%s, 1)\nshader_parameter/roughness_value = 0.92\n'
             'shader_parameter/specular_strength = %g\nshader_parameter/shadow_tint_strength = %g\n'
             % (mat_id, ", ".join("%.4f" % (int(rgb[i:i + 2], 16) / 255) for i in (0, 2, 4)), spec, tint))
    text, n = re.subn(pattern, block, text)
    assert n == 1, mat_id


comic("mat_sand", "c1ac91", 0.0)
comic("mat_slate", "857d72", 0.06)

# stained concrete skin on both side walls (inner faces at x = +/-4.0): west faces +X with yaw -90
for i in range(6):
    z = 2.0 - i * 4.0
    prop("shaft_panel", (3.99, 0, z), 90, (1.0, 1.1, 1))
    prop("shaft_panel", (-3.99, 0, z), -90, (1.0, 1.1, 1))

# silt drifted into the run-off channel, thickest at the gate end where the water stopped
for x, z, yaw, s in ((-1.6, -2.5, 30, 1.0), (1.4, -6.5, 100, 1.1), (-0.8, -10.5, 200, 1.0), (1.8, -13.0, 60, 0.9),
                     (-1.2, -15.0, 150, 1.1), (0.6, -18.2, 10, 1.1), (-2.2, -18.4, 80, 0.8)):
    prop("silt_patch", (x, 0.0, z), yaw, s, outline=False)

# rubble and dead brush banked at the wall feet, nothing in the middle of the walkable width
for side in (-1, 1):
    for z in (-3.5, -9.0, -14.0):
        prop(rnd.choice(["rubble_cluster_a", "rubble_cluster_b"]), (side * 3.5, 0, z + rnd.uniform(-1, 1)),
             rnd.uniform(0, 360), rnd.uniform(0.55, 0.8))
for x, z in ((-3.3, -6.0), (3.3, -11.5), (-3.2, -16.0)):
    prop("dead_brush_b", (x, 0, z), rnd.uniform(0, 360), 0.8)

# daylight leaking through the roof near the entrance only: weak, so the gate stays the brightest thing
for x, z in ((0.5, -1.5), (-0.4, -7.0)):
    prop("light_grate", (x, 9.98, z), 0, 1.0, outline=False)
    light((x, 9.2, z), 0.4, 8.0)

# warm-white fill between the gate pillars: the opening reads as daylight, not the slate end wall
nodes.append('\n[node name="GateFill" type="MeshInstance3D" parent="Dressing"]\n'
             'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2.05, -19.97)\ncast_shadow = 0\n'
             'mesh = SubResource("mesh_gate_fill")\n')

ext = ('[ext_resource type="Shader" path="res://shaders/comic/spatial_comic_surface.gdshader" id="comic"]\n'
       '[ext_resource type="Script" path="%sdry_cistern_prop.gd" id="kit"]\n' % KIT)
fill = ('[sub_resource type="BoxMesh" id="mesh_gate_fill"]\nmaterial = SubResource("mat_portal")\n'
        'size = Vector3(4.15, 4.1, 0.04)\n\n')
head_end = text.index("\n") + 1
text = text[:head_end] + "\n" + ext + text[head_end:]
first_node = text.index("[node name=")
text = text[:first_node] + fill + text[first_node:]
text = re.sub(r"load_steps=(\d+)", lambda m: "load_steps=%d" % (int(m[1]) + 3), text, count=1)
open(PATH, "w", encoding="utf-8", newline="\n").write(text.rstrip("\n") + "\n" + "".join(nodes))
print(PATH, count, "dressing nodes")
