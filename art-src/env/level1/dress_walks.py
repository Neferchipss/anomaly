"""Dresses the two Level 1 walk scenes (#343). Visual only: swaps greybox materials for the comic surface
shader and appends a `Dressing` node. No existing node is moved and no collision is added.

Run once on undressed scenes, from the repo root:  python art-src/env/level1/dress_walks.py
"""
import math
import random
import re

LEVELS = "game/levels/level1/"
KIT = "res://art/env/level1/"
rnd = random.Random(343)


class Dressing:
    def __init__(self, scene):
        self.path = LEVELS + scene
        with open(self.path, encoding="utf-8") as f:
            self.text = f.read()
        assert 'name="Dressing"' not in self.text, "already dressed: restore the scene first"
        self.nodes = ['\n[node name="Dressing" type="Node3D" parent="."]\n']
        self.count = 0

    @staticmethod
    def xform(pos, yaw=0.0, scale=(1, 1, 1)):
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        sx, sy, sz = scale
        v = [c * sx, 0, s * sz, 0, sy, 0, -s * sx, 0, c * sz, *pos]
        return "Transform3D(%s)" % ", ".join("%g" % round(n, 5) for n in v)

    def prop(self, piece, pos, yaw=0.0, scale=1.0, outline=True):
        if not isinstance(scale, (tuple, list)):
            scale = (scale, scale, scale)
        self.count += 1
        self.nodes.append(
            '\n[node name="%s_%03d" type="Node3D" parent="Dressing"]\ntransform = %s\nscript = ExtResource("kit")\n'
            'glb_path = "%s%s.glb"\n%s' % (piece, self.count, self.xform(pos, yaw, scale), KIT, piece,
                                           "" if outline else "outline = false\n"))

    def strip(self, a, b, offset, width, mat, y=0.012):
        """Flat decal strip from a to b (x, z), shifted sideways."""
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dz)
        yaw = math.degrees(math.atan2(dx, dz))
        side = (dz / length * offset, -dx / length * offset)
        self.count += 1
        self.nodes.append(
            '\n[node name="Rut_%03d" type="MeshInstance3D" parent="Dressing"]\ntransform = %s\ncast_shadow = 0\n'
            'mesh = SubResource("mesh_rut")\nsurface_material_override/0 = SubResource("%s")\n'
            % (self.count, self.xform(((a[0] + b[0]) / 2 + side[0], y, (a[1] + b[1]) / 2 + side[1]), yaw,
                                      (width, 1, length)), mat))

    def light(self, pos, energy, rng):
        self.count += 1
        self.nodes.append(
            '\n[node name="WarmSlot_%03d" type="OmniLight3D" parent="Dressing"]\ntransform = %s\n'
            'light_color = Color(1, 0.9569, 0.8784, 1)\nlight_energy = %g\nomni_range = %g\n'
            % (self.count, self.xform(pos), energy, rng))

    def comic(self, mat_id, rgb, spec=0.05, tint=0.6):
        pattern = r'\[sub_resource type="StandardMaterial3D" id="%s"\]\n(?:[a-z_]+ = .*\n)+' % mat_id
        block = ('[sub_resource type="ShaderMaterial" id="%s"]\nshader = ExtResource("comic")\n'
                 'shader_parameter/albedo_color = Color(%s, 1)\nshader_parameter/roughness_value = 0.92\n'
                 'shader_parameter/specular_strength = %g\nshader_parameter/shadow_tint_strength = %g\n'
                 % (mat_id, ", ".join("%.4f" % (int(rgb[i:i + 2], 16) / 255) for i in (0, 2, 4)), spec, tint))
        self.text, n = re.subn(pattern, block, self.text)
        assert n == 1, mat_id

    def hide(self, node_name):
        self.text, n = re.subn(r'(\[node name="%s" [^\n]*\]\n)' % node_name, r"\1visible = false\n", self.text)
        assert n == 1, node_name

    def save(self):
        ext = ('[ext_resource type="Shader" path="res://shaders/comic/spatial_comic_surface.gdshader" id="comic"]\n'
               '[ext_resource type="Script" path="%sdry_cistern_prop.gd" id="kit"]\n' % KIT)
        rut = '[sub_resource type="BoxMesh" id="mesh_rut"]\nsize = Vector3(1, 0.01, 1)\n\n'
        t = self.text
        head_end = t.index("\n", 0) + 1
        t = t[:head_end] + "\n" + ext + t[head_end:]
        first_node = t.index("[node name=")
        t = t[:first_node] + rut + t[first_node:]
        t = re.sub(r"load_steps=(\d+)", lambda m: "load_steps=%d" % (int(m[1]) + 3), t, count=1)
        with open(self.path, "w", encoding="utf-8", newline="\n") as f:
            f.write(t.rstrip("\n") + "\n" + "".join(self.nodes))
        print(self.path, self.count, "dressing nodes")


def local(center, yaw, x, z):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return (center[0] + c * x + s * z, center[1] - s * x + c * z)


# ================================================================ C1A, the Sunlit Ridge
def ridge():
    d = Dressing("l1_c1a_sunlit_ridge.tscn")
    for mat, rgb in (("mat_sand", "c1ac91"), ("mat_tan", "b2956d"), ("mat_rock_dark", "8a7052"),
                     ("mat_slate", "8d8477"), ("mat_slate_dark", "5c5a5c"), ("mat_chalk", "e6dccb"),
                     ("mat_buggy_body", "a28665"), ("mat_rubber", "2a2729"), ("mat_crate_wood", "c9ad85"),
                     ("mat_crate_slat", "a58a64"), ("mat_iron", "3a3638"), ("mat_skid", "a38c70")):
        d.comic(mat, rgb)
    for n in ("RoadSlab01", "RoadSlab02", "RoadSlab03"):
        d.hide(n)

    # layered rock over every canyon wall face that looks at the path
    # (centre x, centre z, yaw, size x, size y, side of the path-facing face)
    walls = [(-4.8, -9, 0, 2.4, 9, 1), (4.8, -7, 0, 2.4, 7.6, -1), (-4.5, -37, -13, 4.5, 10.4, 1),
             (-1.8, -74, 0, 3.2, 12, 1), (-0.2, -58, 15, 2.4, 7, 1), (-0.4, -90, -15, 2.6, 7.6, 1),
             (-3.8, -112, 14, 3.6, 10.4, 1)]
    for w, (cx, cz, yaw, sx, sy, side) in enumerate(walls):
        sz = (30, 26, 30, 56, 10, 12, 28)[w]
        n = max(1, round(sz / 8))
        for i in range(n):
            z = -sz / 2 + (i + 0.5) * sz / n
            x, wz = local((cx, cz), yaw, side * (sx / 2 - 0.22), z)
            d.prop("cliff_face_%s" % "ab"[(i + w) % 2], (x, 0, wz), yaw - 90 * side, (sz / n / 8, sy / 10, 0.8))
        for i in range(int(sz / 5)):                       # brush and stones hugging the foot
            x, wz = local((cx, cz), yaw, side * (sx / 2 + 0.55), -sz / 2 + 3 + i * 5 + rnd.uniform(-1, 1))
            if wz > -3:
                continue
            piece = rnd.choice(["dead_brush_a", "dead_brush_b", "dead_brush_b", "ridge_boulders_b"])
            d.prop(piece, (x, 0, wz), rnd.uniform(0, 360), rnd.uniform(0.8, 1.25))
    for cx, cz, yaw, sy, ln in ((-0.2, -58, 15, 7, 10), (-0.4, -90, -15, 7.6, 12)):
        x, wz = local((cx, cz), yaw, 0.2, ln / 2 - 0.2)
        d.prop("cliff_face_b", (x, 0, wz), yaw + 180, (0.28, sy / 10, 0.7))
    d.prop("cliff_face_a", (0, 0, 4.95), 0, (1.5, 0.9, 0.8))
    for side in (-1, 1):                                    # broken concrete ruin walls before the drop
        for i in range(6):
            d.prop("shaft_panel", (side * 5.02, 0, -124.2 - i * 4.3), 90 * side, (1.08, 0.71, 1))
        d.prop("rubble_cluster_a", (side * 4.4, 0, -126 - side * 4), 90, 0.6)

    # fence on the drop side, with the rock face and the dead fields below it
    parapets = [(9.2, -34, -15, 24), (13.5, -62, 0, 22), (13.5, -89, 0, 22), (9.8, -112, 18, 25)]
    for p, (cx, cz, yaw, length) in enumerate(parapets):
        n = round(length / 6)
        for i in range(n):
            z = -length / 2 + (i + 0.5) * length / n
            x, wz = local((cx, cz), yaw, 0.1, z)
            d.prop("fence_posts_run", (x, 0.95, wz), yaw, (1, 1, length / n / 6))
        for i in range(3):
            x, wz = local((cx, cz), yaw, 1.2, -length / 2 + (i + 0.5) * length / 3)
            d.prop("cliff_face_%s" % "ab"[(i + p) % 2], (x, -2.0, wz), yaw - 90, (length / 24, 0.2, 1.2))
        for i in range(int(length / 6)):
            x, wz = local((cx, cz), yaw, -0.95, -length / 2 + 2 + i * 6 + rnd.uniform(-1.5, 1.5))
            d.prop(rnd.choice(["dead_brush_b", "dead_brush_b", "ridge_boulders_b"]), (x, 0, wz),
                   rnd.uniform(0, 360), rnd.uniform(0.7, 1.05))

    for ix in range(5):
        for iz in range(12):
            d.prop("dead_field_tile", (19 + ix * 12, -1.1, -14 - iz * 12), 0, 1.0, outline=False)
    d.prop("wreck_pickup", (18.5, -1.0, -66), 150, 1.2)
    d.prop("wreck_hauler", (21, -1.0, -97), 200, 1.15)
    d.prop("wreck_pickup", (40, -1.0, -122), 170, 1.1)
    for x, z in ((17.5, -38), (36, -70), (21, -76), (48, -104), (18, -122), (33, -132), (58, -56)):
        d.prop("dead_tree_%s" % rnd.choice("ab"), (x, -1.1, z), rnd.uniform(0, 360), rnd.uniform(0.9, 1.4))
    for i in range(16):                                      # field boundary fences running off north
        d.prop("fence_posts_run", (25 if i < 8 else 49, -1.0, -26 - (i % 8) * 14), 0, (1.2, 1.2, 1.2))
    for x, z in ((16.5, -30), (17, -48), (16, -82), (17.5, -112)):
        d.prop("dead_tree_%s" % rnd.choice("ab"), (x, -1.1, z), rnd.uniform(0, 360), 1.3)

    # two wheel ruts along the route, toward the wreck
    route = [(0, -2), (0, -24), (6, -48), (8.5, -72), (6.5, -98), (1, -124), (0, -145)]
    for a, b in zip(route, route[1:]):
        for off in (-0.85, 0.85):
            d.strip(a, b, off, 0.36, "mat_skid")
    d.prop("rubble_cluster_b", (-6.4, -3.0, -156), 40, 0.8)
    d.prop("dead_brush_a", (6.5, -3.0, -151), 70, 0.9)
    d.save()


# ================================================================ C1B, the Siphon Culvert
def culvert():
    d = Dressing("l1_c1b_siphon_culvert.tscn")
    for mat, rgb, spec in (("mat_concrete_floor", "8a8174", 0.03), ("mat_sand_drift", "c1ac91", 0.0),
                           ("mat_tan", "b2956d", 0.05), ("mat_slate", "857d72", 0.06),
                           ("mat_slate_dark", "5f5b58", 0.06), ("mat_cable_black", "1d1a1f", 0.45),
                           ("mat_cable_clamp", "4a474d", 0.3), ("mat_copper_muted", "8c6a4e", 0.3),
                           ("mat_iron_ring", "252228", 0.35), ("mat_plaster_bulkhead", "d3c4a8", 0.0),
                           ("mat_crack_dark", "141012", 0.0), ("mat_dust_chalk", "e6dccb", 0.0)):
        d.comic(mat, rgb, spec, 0.5)

    # precast lining: (centre x, z), yaw, local z range of the run
    runs = [((0, -13), 0.0, 18, -18), ((-3, -47), 8.97, 20, -19), ((-3, -116), -14.04, 9, -13),
            ((0, -158), 0.0, 29, 17), ((0, -158), 0.0, 9, -31)]
    k = 0
    for center, yaw, z0, z1 in runs:
        length = z0 - z1
        n = max(1, round(length / 4))
        for i in range(n):
            x, z = local(center, yaw, 0, z0 - (i + 0.5) * length / n)
            d.prop("culvert_segment_%s" % ("b" if k % 4 == 2 else "a"), (x, 0, z), yaw + (180 if k % 8 == 6 else 0),
                   (1, 1, length / n / 4))
            k += 1
        for i in range(int(length / 9)):
            x, z = local(center, yaw, rnd.uniform(0.4, 1.8), z0 - 5 - i * 9)
            d.prop("silt_patch", (x, 0.0, z), rnd.uniform(0, 360), rnd.uniform(0.6, 1.0), outline=False)
    for z in (-143.0, -147.0):                              # east wall opposite the cracked bulkhead
        d.prop("shaft_panel", (3.2, 0, z), 90, (1.01, 0.51, 1))

    # skylight chamber: tall stained walls, broken road deck round the opening
    for i in range(10):
        z = -67.1 - i * 4.2
        d.prop("shaft_panel", (-11.9, 0, z), -90, (1.06, 1.55, 1))
        d.prop("shaft_panel", (-0.1, 0, z), 90, (1.06, 1.02, 1))
    for i in range(6):
        d.prop("road_deck_broken", (-11.9, 13.6, -69 - i * 6.8), -90, (1.1, 1, 1.0))
    for x in (-9.0, -3.0):
        d.prop("road_deck_broken", (x, 14.0, -66.7), 0, 1.0)
        d.prop("road_deck_broken", (x, 14.0, -105.3), 180, 1.0)
    for piece, x, z, yaw, s in (("rubble_cluster_b", -10.6, -72, 20, 1.0), ("rubble_cluster_a", -10.8, -99, 70, 1.1),
                                ("rubble_cluster_a", -1.4, -70, 150, 0.8), ("rubble_cluster_b", -1.5, -103, 200, 0.8),
                                ("dead_brush_a", -10.2, -84, 0, 1.0), ("dead_brush_b", -9.4, -91, 80, 1.0),
                                ("dead_brush_b", -1.2, -80, 10, 0.9)):
        d.prop(piece, (x, 0, z), yaw, s)
    for x, z, yaw in ((-8.5, -78, 0), (-4.0, -83, 60), (-7.0, -93, 140), (-2.6, -97, 20), (-9.5, -102, 90)):
        d.prop("silt_patch", (x, 0.04, z), yaw, 1.1, outline=False)

    # daylight grates: warm-white pulls the player on
    for x, z in ((0.6, -14), (0.4, -27), (-3.0, -47), (-5.0, -60), (-3.6, -113), (0.6, -130), (0.6, -163), (0.6, -180)):
        d.prop("light_grate", (x, 4.6, z), 0, 1.0, outline=False)
        d.light((x, 3.9, z), 0.55, 9.0)

    # survey ledge and the basin below
    for x, z in ((-4.5, -199), (4.2, -193)):
        d.prop("silt_patch", (x, 0.0, z), 30, 0.8, outline=False)
    d.prop("rubble_cluster_a", (5.4, 0, -200.8), 20, 0.7)
    d.prop("dead_brush_a", (-5.4, 0, -191), 0, 0.9)
    for ix in range(5):
        for iz in range(3):
            d.prop("dead_field_tile", (-24 + ix * 12, -4.0, -211 - iz * 12), 90 * (ix % 2), 1.0, outline=False)
    d.prop("wreck_pickup", (-11, -3.95, -219), 25, 1.0)
    d.prop("dead_tree_a", (9, -4.0, -214), 0, 1.3)
    d.prop("dead_tree_b", (16, -4.0, -228), 120, 1.4)
    d.prop("ridge_boulders_a", (-19, -4.0, -232), 10, 2.0)
    d.save()


ridge()
culvert()
