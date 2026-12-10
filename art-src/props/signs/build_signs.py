"""Generates the #659 sign + tableau scenes (D-006 proposal C section 5).

Run from the repo root:  python art-src/props/signs/build_signs.py
Writes game/art/props/signs/{mats/*.tres, sign_01..12.tscn, tableau_*.tscn, proof/signs_proof.tscn}.
sign_texts.gd and sign_text.gd are hand-written and never touched here (NEFER owns the text).
Primitives only: every piece is a BoxMesh or CylinderMesh sharing a few comic-surface materials.
No reserved colours (amber, cyan, red, acid green) anywhere.
"""
import math
import os

OUT = "game/art/props/signs"
SHADER = "res://shaders/comic/spatial_comic_surface.gdshader"

MATS = {
    "wood": "956544", "wood_dark": "5f4330", "concrete": "b9a98f", "metal": "5d6064",
    "tin": "8c8a82", "paint_light": "e8dcc0", "ink": "141012", "bone": "d8cdb0",
    "cloth": "6b6a4c", "husk": "4b5a58", "husk_trim": "3f8f8a", "brute": "5a3e3f",
}


def hex_col(h):
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return "Color(%.3f, %.3f, %.3f, 1)" % (r, g, b)


def write(path, s):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n") as f:
        f.write(s)


for k, h in MATS.items():
    write("%s/mats/sign_%s.tres" % (OUT, k),
          '[gd_resource type="ShaderMaterial" load_steps=2 format=3]\n\n'
          '[ext_resource type="Shader" path="%s" id="1"]\n\n[resource]\nshader = ExtResource("1")\n'
          'shader_parameter/albedo_color = %s\n' % (SHADER, hex_col(h)))


def xform(pos, rot=(0, 0, 0)):
    rx, ry, rz = (math.radians(a) for a in rot)
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    b = [
        [cy * cz + sy * sx * sz, -cy * sz + sy * sx * cz, sy * cx],
        [cx * sz, cx * cz, -sx],
        [-sy * cz + cy * sx * sz, sy * sz + cy * sx * cz, cy * cx],
    ]
    v = [b[0][0], b[1][0], b[2][0], b[0][1], b[1][1], b[2][1], b[0][2], b[1][2], b[2][2]]
    return "Transform3D(" + ", ".join("%.4f" % x for x in v) + ", %.3f, %.3f, %.3f)" % pos


class Scene:
    def __init__(self, name):
        self.name, self.parts, self.labels, self.tris = name, [], [], 0
        self.mats = {}

    def mat(self, m):
        self.mats.setdefault(m, len(self.mats) + 1)

    def box(self, name, size, pos, mat, rot=(0, 0, 0)):
        self.parts.append(("box", name, size, pos, mat, rot))
        self.mat(mat)
        self.tris += 12

    def cyl(self, name, r, h, pos, mat, rot=(0, 0, 0), seg=8):
        self.parts.append(("cyl", name, (r, h, seg), pos, mat, rot))
        self.mat(mat)
        self.tris += seg * 4

    def label(self, key, pos, rot=(0, 0, 0), width=520, size=84, color="141012", name="Text"):
        self.labels.append((key, name, pos, rot, width, size, color))

    def render(self):
        ext = []
        for m, i in self.mats.items():
            ext.append('[ext_resource type="Material" path="res://art/props/signs/mats/sign_%s.tres" id="m%d"]' % (m, i))
        if self.labels:
            ext.append('[ext_resource type="Script" path="res://art/props/signs/sign_text.gd" id="txt"]')
        subs, nodes = [], []
        for n, (kind, name, size, pos, mat, rot) in enumerate(self.parts):
            mid = self.mats[mat]
            if kind == "box":
                subs.append('[sub_resource type="BoxMesh" id="s%d"]\nmaterial = ExtResource("m%d")\n'
                            'size = Vector3(%.3f, %.3f, %.3f)\n' % (n, mid, size[0], size[1], size[2]))
            else:
                r, h, seg = size
                subs.append('[sub_resource type="CylinderMesh" id="s%d"]\nmaterial = ExtResource("m%d")\n'
                            'top_radius = %.3f\nbottom_radius = %.3f\nheight = %.3f\n'
                            'radial_segments = %d\nrings = 1\n' % (n, mid, r, r, h, seg))
            nodes.append('[node name="%s" type="MeshInstance3D" parent="."]\ntransform = %s\nmesh = SubResource("s%d")\n'
                         % (name, xform(pos, rot), n))
        for key, name, pos, rot, width, size, color in self.labels:
            nodes.append(
                '[node name="%s" type="Label3D" parent="."]\ntransform = %s\n'
                'pixel_size = 0.0025\nmodulate = %s\noutline_modulate = %s\n'
                'outline_size = 0\nshaded = false\nfont_size = %d\n'
                'autowrap_mode = 3\nwidth = %d.0\nhorizontal_alignment = 1\nline_spacing = -6.0\n'
                'script = ExtResource("txt")\ntext_key = "%s"\n'
                % (name, xform(pos, rot), hex_col(color), hex_col("e8dcc0"), size, width, key))
        head = '[gd_scene load_steps=%d format=3]\n\n' % (len(ext) + len(subs) + 1)
        return head + "\n".join(ext) + "\n\n" + "\n".join(subs) + '\n[node name="%s" type="Node3D"]\n\n' % self.name + "\n".join(nodes)

    def save(self, fname):
        write("%s/%s" % (OUT, fname), self.render())
        return self.tris


def build_signs():
    tr = {}
    # 01 nailed board on two posts
    s = Scene("Sign01")
    s.box("PostL", (0.12, 1.75, 0.12), (-0.65, 0.875, 0), "wood_dark")
    s.box("PostR", (0.12, 1.0, 0.12), (0.65, 0.5, 0), "wood_dark")
    s.box("Board", (1.5, 0.9, 0.07), (0, 1.3, 0.1), "wood")
    s.box("Strip", (1.6, 0.08, 0.04), (0, 0.95, 0.16), "wood_dark")
    s.box("NailA", (0.05, 0.05, 0.03), (-0.67, 1.65, 0.15), "metal")
    s.box("NailB", (0.05, 0.05, 0.03), (0.67, 1.65, 0.15), "metal")
    s.label("sign_01", (0, 1.35, 0.14), width=520)
    tr["sign_01"] = s.save("sign_01.tscn")
    # 02 board hanging crooked on one nail
    s = Scene("Sign02")
    s.box("Post", (0.14, 2.0, 0.14), (0, 1.0, 0), "wood_dark")
    s.box("Arm", (1.0, 0.1, 0.1), (0.45, 1.95, 0), "wood_dark")
    s.box("Board", (1.3, 0.8, 0.06), (0.55, 1.4, 0.1), "wood", rot=(0, 0, 14))
    s.box("Nail", (0.06, 0.06, 0.04), (0.2, 1.75, 0.15), "metal")
    s.label("sign_02", (0.55, 1.4, 0.14), rot=(0, 0, 14), width=440)
    tr["sign_02"] = s.save("sign_02.tscn")
    # 03 spray-stencilled concrete slab
    s = Scene("Sign03")
    s.box("Slab", (1.8, 1.2, 0.2), (0, 0.6, 0), "concrete")
    s.box("Foot", (2.0, 0.12, 0.45), (0, 0.06, 0.1), "concrete")
    s.box("Stripe", (1.7, 0.08, 0.02), (0, 1.05, 0.11), "ink")
    s.label("sign_03", (0, 0.58, 0.115), width=640, size=90)
    tr["sign_03"] = s.save("sign_03.tscn")
    # 04 day tally that stops mid-line (no text)
    s = Scene("Sign04")
    s.box("Wall", (2.4, 1.5, 0.2), (0, 0.75, 0), "concrete")
    for row in range(2):
        full = 4 if row == 0 else 2
        y = 1.05 - row * 0.5
        for g in range(full):
            gx = -1.0 + g * 0.5
            for t in range(4):
                s.box("Tally%d_%d_%d" % (row, g, t), (0.025, 0.28, 0.015), (gx + t * 0.07, y, 0.108), "ink")
            s.box("Slash%d_%d" % (row, g), (0.3, 0.025, 0.015), (gx + 0.105, y, 0.116), "ink", rot=(0, 0, 55))
    s.box("TallyLast0", (0.025, 0.28, 0.015), (0.0, 0.55, 0.108), "ink")
    s.box("TallyLast1", (0.025, 0.28, 0.015), (0.07, 0.55, 0.108), "ink")
    s.box("TallyLast2", (0.025, 0.12, 0.015), (0.14, 0.48, 0.108), "ink")
    tr["sign_04"] = s.save("sign_04.tscn")
    # 05 barricade of warning signs
    s = Scene("Sign05")
    s.box("Frame", (2.0, 0.12, 0.3), (0, 0.06, 0), "wood_dark")
    plates = [(-0.7, 0.55, -8), (0.0, 0.62, 5), (0.7, 0.5, -3), (-0.35, 1.2, 10), (0.35, 1.15, -12)]
    for i, (x, y, r) in enumerate(plates):
        s.box("Plate%d" % i, (0.7, 0.55, 0.04), (x, y, 0.1 + 0.01 * i), "tin" if i % 2 else "paint_light", rot=(0, 0, r))
        s.box("Mark%d" % i, (0.5, 0.06, 0.02), (x, y, 0.14 + 0.01 * i), "ink", rot=(0, 0, r))
    s.box("Top", (1.4, 0.5, 0.05), (0, 1.85, 0.08), "paint_light")
    s.box("TopPost", (0.1, 0.9, 0.1), (0, 1.5, 0.0), "wood_dark")
    s.label("sign_05", (0, 1.85, 0.11), width=540, size=72)
    tr["sign_05"] = s.save("sign_05.tscn")
    # 06 plank pile + arrow board
    s = Scene("Sign06")
    for i in range(4):
        s.box("Plank%d" % i, (1.6, 0.06, 0.2), (0.0, 0.05 + i * 0.07, 0.02 * i), "wood" if i % 2 else "wood_dark", rot=(0, 4 * i - 6, 0))
    s.box("Pole", (0.1, 1.3, 0.1), (-0.7, 0.95, 0), "wood_dark")
    s.box("Board", (1.2, 0.5, 0.05), (0, 1.5, 0.08), "wood", rot=(0, 0, -4))
    s.label("sign_06", (0, 1.5, 0.11), rot=(0, 0, -4), width=440)
    tr["sign_06"] = s.save("sign_06.tscn")
    # 07 concrete barrier with stencil
    s = Scene("Sign07")
    s.box("Barrier", (2.2, 0.8, 0.5), (0, 0.4, 0), "concrete")
    s.box("Cap", (2.2, 0.15, 0.3), (0, 0.87, 0), "concrete")
    s.box("Band", (2.1, 0.5, 0.02), (0, 0.4, 0.26), "paint_light")
    s.label("sign_07", (0, 0.4, 0.275), width=760, size=80)
    tr["sign_07"] = s.save("sign_07.tscn")
    # 08 oil drum with painted board
    s = Scene("Sign08")
    s.cyl("Drum", 0.3, 0.9, (0, 0.45, 0), "metal", seg=10)
    s.cyl("Rim", 0.31, 0.06, (0, 0.88, 0), "tin", seg=10)
    s.box("Board", (1.0, 0.7, 0.05), (0, 1.3, 0.0), "paint_light")
    s.box("Stake", (0.06, 0.5, 0.06), (0, 0.95, -0.02), "wood_dark")
    s.label("sign_08", (0, 1.3, 0.03), width=360, size=80)
    tr["sign_08"] = s.save("sign_08.tscn")
    # 09 door slab with scratched text
    s = Scene("Sign09")
    s.box("Door", (1.0, 2.2, 0.08), (0, 1.1, 0), "wood", rot=(0, 0, 3))
    s.box("Brace", (0.9, 0.12, 0.05), (0, 1.0, 0.06), "wood_dark", rot=(0, 0, 3))
    s.box("Brace2", (0.9, 0.12, 0.05), (0, 1.6, 0.06), "wood_dark", rot=(0, 0, 3))
    s.label("sign_09", (0, 1.3, 0.055), rot=(0, 0, 3), width=300, size=80)
    tr["sign_09"] = s.save("sign_09.tscn")
    # 10 pole with two arrow boards
    s = Scene("Sign10")
    s.box("Pole", (0.12, 2.6, 0.12), (0, 1.3, 0), "wood_dark")
    s.box("BoardA", (1.3, 0.45, 0.05), (0.5, 2.1, 0.1), "wood", rot=(0, 0, 5))
    s.box("BoardB", (1.1, 0.45, 0.05), (-0.45, 1.5, 0.1), "tin", rot=(0, 0, -6))
    s.label("sign_10", (0.5, 2.1, 0.13), rot=(0, 0, 5), width=480, size=70)
    tr["sign_10"] = s.save("sign_10.tscn")
    # 11 tin sheet leaned on crates
    s = Scene("Sign11")
    s.box("CrateL", (0.6, 0.6, 0.6), (-0.7, 0.3, 0), "wood_dark")
    s.box("CrateR", (0.6, 0.6, 0.6), (0.7, 0.3, 0), "wood_dark")
    s.box("Tin", (1.9, 1.0, 0.04), (0, 0.95, 0.2), "tin", rot=(-12, 0, 0))
    s.label("sign_11", (0, 0.95, 0.23), rot=(-12, 0, 0), width=640, size=80)
    tr["sign_11"] = s.save("sign_11.tscn")
    # 12 low stencilled wall
    s = Scene("Sign12")
    s.box("Wall", (2.6, 1.0, 0.25), (0, 0.5, 0), "concrete")
    s.box("Chip", (0.5, 0.3, 0.26), (1.0, 0.95, 0), "concrete", rot=(0, 0, 20))
    s.box("Bar", (2.4, 0.05, 0.02), (0, 0.9, 0.13), "ink")
    s.label("sign_12", (0, 0.5, 0.135), width=860, size=84)
    tr["sign_12"] = s.save("sign_12.tscn")
    return tr


def chair(s, n, x, z, rot_y, fallen=False):
    if fallen:
        s.box(n + "Seat", (0.4, 0.05, 0.4), (x, 0.22, z), "wood_dark", rot=(-70, rot_y, 0))
        s.box(n + "Back", (0.4, 0.45, 0.04), (x, 0.08, z + 0.35), "wood_dark", rot=(-5, rot_y, 0))
        return
    s.box(n + "Seat", (0.4, 0.05, 0.4), (x, 0.45, z), "wood_dark", rot=(0, rot_y, 0))
    bx = x - math.sin(math.radians(rot_y)) * 0.2
    bz = z - math.cos(math.radians(rot_y)) * 0.2
    s.box(n + "Back", (0.4, 0.45, 0.04), (bx, 0.7, bz), "wood_dark", rot=(0, rot_y, 0))
    s.box(n + "Legs", (0.3, 0.45, 0.3), (x, 0.22, z), "wood_dark", rot=(0, rot_y, 0))


def build_tableaus():
    tr = {}
    s = Scene("DinnerTable")
    s.box("Top", (2.6, 0.08, 1.0), (0, 0.78, 0), "wood")
    s.box("LegA", (0.1, 0.74, 0.8), (-1.1, 0.37, 0), "wood_dark")
    s.box("LegB", (0.1, 0.74, 0.8), (1.1, 0.37, 0), "wood_dark")
    s.box("Cloth", (0.9, 0.02, 1.02), (0.1, 0.83, 0), "cloth")
    for i, x in enumerate((-0.8, 0.0, 0.8)):
        for j, z in enumerate((-0.28, 0.28)):
            s.cyl("Plate%d%d" % (i, j), 0.1, 0.02, (x, 0.84, z), "paint_light", seg=8)
    for n, x in (("ChairA", -0.8), ("ChairB", 0.0), ("ChairC", 0.8)):
        chair(s, n, x, -0.75, 0)
    chair(s, "ChairD", -0.8, 0.75, 180)
    chair(s, "ChairE", 0.8, 0.75, 180)
    chair(s, "ChairKnocked", 0.0, 1.0, 180, fallen=True)
    tr["dinner_table"] = s.save("tableau_dinner_table.tscn")

    s = Scene("SignBarricade")
    s.box("Base", (3.0, 0.2, 0.5), (0, 0.1, 0), "wood_dark")
    for r, (y, n) in enumerate([(0.5, 5), (1.05, 4), (1.6, 3)]):
        for i in range(n):
            x = (i - (n - 1) / 2) * 0.62
            z = 0.05 * ((i + r) % 2)
            ang = ((i * 7 + r * 5) % 13) - 6
            s.box("P%d%d" % (r, i), (0.6, 0.5, 0.05), (x, y, z), "tin" if (i + r) % 2 else "paint_light", rot=(0, 0, ang))
            s.box("M%d%d" % (r, i), (0.42, 0.05, 0.02), (x, y, z + 0.035), "ink", rot=(0, 0, ang))
    for i, x in enumerate((-1.4, 0.0, 1.4)):
        s.box("Brace%d" % i, (0.1, 2.1, 0.1), (x, 1.05, -0.3), "wood_dark")
    tr["sign_barricade"] = s.save("tableau_sign_barricade.tscn")

    s = Scene("PosedJackalShell")
    s.box("Crate", (0.8, 0.5, 0.8), (0, 0.25, 0), "wood_dark")
    s.box("Torso", (0.6, 0.7, 0.4), (0, 0.85, 0), "husk", rot=(8, 0, 0))
    s.box("Plate", (0.5, 0.3, 0.05), (0, 0.95, 0.22), "husk_trim", rot=(8, 0, 0))
    s.box("Legs", (0.55, 0.2, 0.5), (0, 0.55, 0.3), "husk")
    s.box("Head", (0.36, 0.34, 0.34), (0.02, 1.4, 0.06), "husk", rot=(0, 0, 8))
    s.box("Mask", (0.4, 0.4, 0.06), (0.02, 1.4, 0.26), "husk_trim", rot=(0, 0, 8))
    s.box("Eye", (0.22, 0.05, 0.02), (0.02, 1.43, 0.3), "ink", rot=(0, 0, 8))
    s.box("ArmL", (0.14, 0.5, 0.14), (-0.4, 0.85, 0.15), "husk", rot=(-30, 0, 5))
    s.box("ArmR", (0.14, 0.5, 0.14), (0.4, 1.0, 0.3), "husk", rot=(-70, 0, -5))
    s.box("Bone", (0.07, 0.07, 0.5), (0.4, 1.08, 0.55), "bone")
    s.box("BoneEndA", (0.14, 0.1, 0.1), (0.4, 1.08, 0.82), "bone")
    s.box("BoneEndB", (0.14, 0.1, 0.1), (0.4, 1.08, 0.28), "bone")
    tr["posed_jackal_shell"] = s.save("tableau_posed_jackal_shell.tscn")

    s = Scene("BruteOven")
    s.box("Body", (1.8, 1.0, 2.4), (0, 0.9, 0), "brute")
    s.box("Hump", (1.4, 0.7, 1.2), (0, 1.7, -0.4), "husk")
    for i, (x, z) in enumerate(((-0.7, -0.95), (0.7, -0.95), (-0.7, 0.95), (0.7, 0.95))):
        s.box("Leg%d" % i, (0.3, 0.4, 0.3), (x, 0.2, z), "brute")
    s.box("Door", (0.9, 0.7, 0.08), (0, 0.9, 1.23), "metal")
    s.box("Opening", (0.7, 0.5, 0.02), (0, 0.9, 1.275), "ink")
    s.cyl("Chimney", 0.15, 1.1, (0.35, 2.5, -0.6), "metal", seg=8)
    s.box("Rack", (0.8, 0.04, 0.5), (0, 0.15, 1.5), "tin")
    s.box("Barrel", (0.6, 0.12, 0.12), (-1.0, 1.1, 0.4), "metal", rot=(0, 0, 20))
    tr["brute_oven"] = s.save("tableau_brute_oven.tscn")
    return tr


PROOF_HEAD = """[gd_scene load_steps=12 format=3]

%s

[sub_resource type="ProceduralSkyMaterial" id="skym"]
sky_top_color = Color(0.2235, 0.4902, 0.5412, 1)
sky_horizon_color = Color(0.851, 0.4039, 0.2627, 1)
ground_bottom_color = Color(0.7569, 0.6745, 0.5686, 1)
ground_horizon_color = Color(0.851, 0.4039, 0.2627, 1)

[sub_resource type="Sky" id="sky"]
sky_material = SubResource("skym")

[sub_resource type="Environment" id="env"]
background_mode = 2
sky = SubResource("sky")
ambient_light_source = 2
ambient_light_color = Color(0.84, 0.74, 0.66, 1)
ambient_light_energy = 0.5

[sub_resource type="PlaneMesh" id="gm"]
material = ExtResource("ground")
size = Vector2(60, 40)

[node name="SignsProof" type="Node3D"]

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("env")
compositor = ExtResource("comic")

[node name="Sun" type="DirectionalLight3D" parent="."]
transform = Transform3D(0.866025, -0.25, 0.433013, 0, 0.866025, 0.5, -0.5, -0.433013, 0.75, 0, 20, 0)
light_color = Color(1, 0.92, 0.82, 1)
light_energy = 1.25

[node name="Ground" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 16.5, 0, -4)
mesh = SubResource("gm")
"""


def build_proof():
    items = [("Sign%02d" % i, "sign_%02d.tscn" % i) for i in range(1, 13)]
    items += [("Tableau_" + t, "tableau_%s.tscn" % t) for t in ("dinner_table", "sign_barricade", "posed_jackal_shell", "brute_oven")]
    ext = ['[ext_resource type="Compositor" path="res://shaders/comic/comic_compositor.tres" id="comic"]',
           '[ext_resource type="Material" path="res://art/props/signs/mats/sign_concrete.tres" id="ground"]']
    for i, (n, f) in enumerate(items):
        ext.append('[ext_resource type="PackedScene" path="res://art/props/signs/%s" id="p%d"]' % (f, i))
    out = PROOF_HEAD % "\n".join(ext)
    for i, (n, f) in enumerate(items):
        if i < 12:
            x, z = i * 3.0, 0.0       # signs: one row, 3 m apart
        else:
            x, z = (i - 12) * 5.5 + 2.0, -9.0   # tableaus: second row
        out += '\n[node name="%s" parent="." instance=ExtResource("p%d")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %.2f, 0, %.2f)\n' % (n, i, x, z)
    write("%s/proof/signs_proof.tscn" % OUT, out)


if __name__ == "__main__":
    t1, t2 = build_signs(), build_tableaus()
    build_proof()
    print({**t1, **t2})
