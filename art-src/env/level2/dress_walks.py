"""Dresses the two Level 2 walk scenes (#485): the Rigger's Gap and the Cable Catwalk.
Swaps greybox materials for the crusher surface shader and appends a `Dressing` node of Level 2 kit props.
No collision node's transform, size or shape is touched; only the visual-only crane arm boxes are hidden.

Run once on the greybox scenes, from the repo root:  python art-src/env/level2/dress_walks.py
"""
import math
import os
import random
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
LEVELS = os.path.join(REPO, "game", "levels", "level2")
KIT = "res://art/env/level2/"
rnd = random.Random(485)

CONT = ("cp_container_rust", "cp_container_teal", "cp_container_ochre")


def srgb(h):
    return "Color(%s, 1)" % ", ".join("%.4f" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))


def surface(kind, base, accent, ink="2f2422"):
    return ('shader = ExtResource("20_surface")\nshader_parameter/surface_kind = %d\n'
            'shader_parameter/albedo_color = %s\nshader_parameter/accent_color = %s\n'
            'shader_parameter/ink_color = %s\nshader_parameter/roughness_value = 0.95\n'
            'shader_parameter/specular_strength = 0.0\n') % (kind, srgb(base), srgb(accent), srgb(ink))


MATERIALS = {
    "m_rust": surface(1, "8a6249", "5f4a46"),
    "m_tin": surface(2, "7d6a58", "5a4a3e"),
    "m_dark": surface(0, "4a403c", "6a4030"),
    "m_ground": surface(0, "6a5b52", "86503a"),
    "m_cable": surface(3, "1d1819", "2b2426"),
    "m_chalk": surface(3, "ddd2b8", "b8ad94"),
    "m_girder": surface(3, "5d4a42", "7a4b36"),
}


def basis_rows(yaw=0.0, scale=(1, 1, 1)):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]


class Scene:
    def __init__(self, name):
        self.path = os.path.join(LEVELS, name)
        raw = open(self.path, encoding="utf-8", newline="").read()
        self.eol = "\r\n" if "\r\n" in raw else "\n"
        self.text = raw.replace("\r\n", "\n")
        assert 'name="Dressing"' not in self.text, "already dressed"
        self.nodes = ['[node name="Dressing" type="Node3D" parent="."]']
        self.count = 0
        for mat_id, body in MATERIALS.items():
            pattern = r'\[sub_resource type="StandardMaterial3D" id="%s"\]\n.*?\n\n' % mat_id
            self.text, n = re.subn(pattern, lambda _m, i=mat_id, b=body: '[sub_resource type="ShaderMaterial" id="%s"]\n%s\n' % (i, b),
                                   self.text, count=1, flags=re.S)
            assert n == 1, mat_id

    def grow_wreck(self, k):
        """Scale the (non-collision) wreck backdrop about its base so it fills ~30% of the sky slot."""
        pat = r'(\[node name="WreckSilhouette" type="Node3D" parent="Geometry/Backdrop"\]\ntransform = Transform3D\()[^)]*\)'
        m = re.search(pat, self.text)
        assert m, "wreck"
        old = [float(v) for v in re.search(r"\(([^)]*)\)", self.text[m.start():m.end()]).group(1).split(",")]
        rows = [old[0] * k, 0, 0, 0, old[4] * k, 0, 0, 0, old[8] * k]
        self.text = self.text[:m.start()] + m.group(1) + ", ".join("%g" % v for v in rows + old[9:]) + ")" + self.text[m.end():]

    def group(self, name):
        self.nodes.append('[node name="%s" type="Node3D" parent="Dressing"]' % name)
        return "Dressing/" + name

    def raw(self, parent, piece, rows, pos):
        self.count += 1
        nums = ", ".join("%g" % round(v, 5) for v in list(rows) + list(pos))
        self.nodes.append('[node name="%s_%03d" type="Node3D" parent="%s"]\ntransform = Transform3D(%s)\n'
                          'script = ExtResource("21_prop")\nglb_path = "%s%s.glb"'
                          % (piece.split("_", 1)[1], self.count, parent, nums, KIT, piece))

    def prop(self, parent, piece, pos, yaw=0.0, scale=1.0):
        if not isinstance(scale, (tuple, list)):
            scale = (scale, scale, scale)
        self.raw(parent, piece, basis_rows(yaw, scale), pos)

    def span(self, parent, p0, p1, sag=1.0):
        """cp_cable_span (10 m along +Z, sags 0.8 m) stretched from p0 to p1; `sag` scales the sag."""
        d = [p1[i] - p0[i] for i in range(3)]
        ln = math.sqrt(sum(v * v for v in d))
        z = [v / ln for v in d]
        x = [z[2], 0.0, -z[0]]
        xl = math.sqrt(x[0] ** 2 + x[2] ** 2)
        x = [v / xl for v in x]
        y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]]
        cols = [x, [v * sag for v in y], [v * ln / 10.0 for v in z]]
        self.raw(parent, "cp_cable_span", [cols[c][r] for r in range(3) for c in range(3)], p0)

    def hide(self, node_name):
        self.text, n = re.subn(r'(\[node name="%s" [^\n]*\]\n)' % node_name, r"\1visible = false\n", self.text)
        assert n == 1, node_name

    def light(self, parent, name, pos, energy, rng):
        self.nodes.append('[node name="%s" type="OmniLight3D" parent="%s"]\n'
                          'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %g, %g, %g)\n'
                          'light_color = Color(1, 0.9569, 0.8784, 1)\nlight_energy = %g\nomni_range = %g'
                          % (name, parent, pos[0], pos[1], pos[2], energy, rng))

    def save(self):
        ext = ('[ext_resource type="Shader" path="%scrusher_surface.gdshader" id="20_surface"]\n'
               '[ext_resource type="Script" path="%scrusher_pit_prop.gd" id="21_prop"]\n' % (KIT, KIT))
        self.text = self.text.replace("\n[sub_resource", ext + "\n[sub_resource", 1)
        self.text = self.text.replace('[node name="GrapplePoints" type="Node3D" parent="."]',
                                      "\n\n".join(self.nodes) + '\n\n[node name="GrapplePoints" type="Node3D" parent="."]', 1)
        count = len(re.findall(r"^\[(?:ext|sub)_resource", self.text, flags=re.M)) + 1
        self.text = re.sub(r"load_steps=\d+", "load_steps=%d" % count, self.text, count=1)
        open(self.path, "w", encoding="utf-8", newline="").write(self.text.replace("\n", self.eol))
        print(self.path, self.count, "kit props")


def stack_row(d, parent, side, z0, z1, wall_x, depth_scale=0.5, skip=(), step=6.4, tall=3):
    """Containers stacked against a wall, 1..tall high; `skip` = list of (z_from, z_to) gaps."""
    z = z0
    cx = side * (wall_x - 2.8 * depth_scale)
    while z > z1:
        if not any(a >= z >= b for a, b in skip):
            h = rnd.choice([1, 2, 2, 3, tall][:tall + 1])
            piece = rnd.choice(CONT)
            for k in range(h):
                d.prop(parent, piece if k == 0 else rnd.choice(CONT),
                       (cx + rnd.uniform(-0.12, 0.12), 2.7 * k, z + rnd.uniform(-0.15, 0.15)),
                       rnd.choice((0, 180)) + rnd.uniform(-3, 3), (depth_scale, 1.0, 1.0))
        z -= step


# ================================================================ C2A, the Rigger's Gap
def gap():
    d = Scene("l2_c2a_riggers_gap.tscn")
    d.grow_wreck(1.9)
    stacks = d.group("ScrapStacks")
    # yard run: both walls, gaps at the tally wall (west) and the rigger's perch (west)
    stack_row(d, stacks, -1, -4, -104, 15, skip=[(-33, -47), (-60, -84)])
    stack_row(d, stacks, 1, -4, -104, 15)
    # the landing: lower, sparser rows leading to the exit frame
    stack_row(d, stacks, -1, -154, -190, 15, step=9, tall=2)
    stack_row(d, stacks, 1, -158, -190, 15, step=9, tall=2)
    piles = d.group("ScrapPiles")
    for i in range(10):
        side = -1 if i % 2 else 1
        z = -8 - i * 10 + rnd.uniform(-2, 2)
        if side == -1 and (-33 >= z >= -47 or -60 >= z >= -84):
            continue
        s = rnd.uniform(0.5, 0.7)
        d.prop(piles, "cp_scrap_pile_" + rnd.choice("ab"), (side * 11.0, 0, z), rnd.choice((0, 90, 180, 270)), s)
    for z in (-37, -41, -45):
        d.prop(piles, "cp_scrap_pile_b", (-13.4, 0, z), 90, 0.4)
    # trench: wrecked containers and heaps on the floor, platen faces on the cut walls
    trench = d.group("Trench")
    d.prop(trench, "cp_crusher_wall", (-6.5, -11.0, -147.45), 0, (17.0 / 16.0, 1.05, 1.0))
    d.prop(trench, "cp_crusher_wall", (13.5, -11.0, -147.45), 0, (3.0 / 16.0, 1.05, 1.0))
    d.prop(trench, "cp_crusher_wall", (0, -11.0, -114.0), 180, (30.0 / 16.0, 1.0, 1.0))
    d.prop(trench, "cp_container_rust", (-9.5, -11.0, -124), 25)
    d.prop(trench, "cp_container_teal", (9.0, -11.0, -136), -18)
    d.prop(trench, "cp_container_ochre", (-4.0, -11.0, -141), 70)
    for i, (x, z) in enumerate(((-12, -118), (11.5, -121), (2, -127), (-10, -134), (12, -144), (-1, -118))):
        d.prop(trench, "cp_scrap_pile_" + "ab"[i % 2], (x, -11.0, z), rnd.uniform(0, 360), rnd.uniform(0.9, 1.3))
    # the abandoned crane rig that bridges the gap: two lattice masts at the lip, a cross beam,
    # jibs reaching out over the trench, pendants and drop hooks, snapped siphon cables hanging down
    rig = d.group("CraneRig")
    for side in (-1, 1):
        d.prop(rig, "dd_mast", (side * 12.0, -2.2 * 2.0, -104.5), 0, (2.0, 2.0, 2.0))
        d.prop(rig, "cp_container_rust" if side < 0 else "cp_container_teal", (side * 12.0, 0, -104.5), 0, (0.9, 1.0, 0.9))
        d.prop(rig, "cp_container_teal" if side < 0 else "cp_container_ochre", (side * 12.0, 2.7, -104.5), 90, (0.9, 1.0, 0.9))
        d.prop(rig, "dd_jib", (side * 12.0, 24.6, -105.5), 180, (1.6, 1.6, 2.2))
        d.prop(rig, "dd_hook_drop", (side * 12.0, 24.6, -131.9), 0, 3.0)
        d.span(rig, (side * 12.0, 25.0, -104.5), (side * 3.0, 11.0, -130.0), 1.8)
        d.span(rig, (side * 12.0, 25.6, -104.5), (side * 1.0, 8.5, -148.0), 2.4)
    d.prop(rig, "dd_jib", (-13.2, 25.2, -104.5), -90, (1.2, 1.4, 2.3))
    d.span(rig, (-12.0, 24.0, -131.9), (12.0, 24.0, -131.9), 3.0)
    d.span(rig, (-12.0, 24.0, -131.9), (0.0, 7.4, -130.0), 1.0)
    d.span(rig, (12.0, 24.0, -131.9), (0.0, 7.4, -130.0), 1.0)
    # pylon wraps (Pylon1 at z -130 is 16 m tall, Pylon2 at z -148 is 14 m, both 1.2 m wide)
    d.prop(rig, "cp_cage_half", (0, 8.0, -130.0), 0, (0.6, 0.5, 0.7))
    # cable hooks on the grapple pylons read as rigging plates
    d.prop(rig, "cp_hook_plate", (0.6, 6.4, -130.0), 20, 1.0)
    d.prop(rig, "cp_hook_plate", (0.6, 7.4, -148.0), -25, 1.0)
    # siphon cables running overhead toward the wreck
    cables = d.group("Cables")
    for i, x in enumerate((-9.0, -3.5, 3.0, 9.5)):
        d.span(cables, (x, 17.0 + i * 0.7, -8.0), (x + 2, 21.0, -58.0), 2.5)
        d.span(cables, (x + 2, 21.0, -58.0), (x - 1, 17.5, -108.0), 2.5)
    d.span(cables, (-5.0, 15.0, -150.0), (5.0, 17.5, -190.0), 2.0)
    # warm-white exit frame stays the only guide: dress it with chevrons on the wall
    d.prop(d.group("Exit"), "dd_exit_chevron", (0, 0.0, -196.95), 0, (2.0, 2.2, 1.0))
    d.save()


# ================================================================ C2B, the Cable Catwalk
def catwalk():
    d = Scene("l2_c2b_cable_catwalk.tscn")
    d.grow_wreck(1.9)
    for n in ("DeadCraneArm", "ArmLattice", "SnappedCableA", "SnappedCableB"):
        d.hide(n)
    stacks = d.group("ScrapStacks")
    stack_row(d, stacks, -1, -4, -92, 12, skip=[(-90, -104)])
    stack_row(d, stacks, 1, -4, -118, 12)
    # under the catwalk: stacks seen from above
    stack_row(d, stacks, -1, -138, -212, 12, step=7.5, tall=3)
    stack_row(d, stacks, 1, -138, -212, 12, step=7.5, tall=3)
    piles = d.group("ScrapPiles")
    for i in range(10):
        side = -1 if i % 2 else 1
        z = -10 - i * 11 + rnd.uniform(-2, 2)
        d.prop(piles, "cp_scrap_pile_" + rnd.choice("ab"), (side * 8.6, 0, z), rnd.choice((0, 90, 180, 270)), rnd.uniform(0.5, 0.7))
    # the crane: tower of stacked containers topped by a slew mast, the lattice arm rising to the catwalk
    crane = d.group("Crane")
    for k in range(5):
        d.prop(crane, CONT[k % 3], (-8.0, 2.7 * k, -98.0), 0 if k % 2 == 0 else 180, (1.09, 14.0 / 13.5, 0.98))
    d.prop(crane, "dd_mast", (-8.0, 11.0, -98.0), 0, (1.4, 1.0, 1.4))
    d.prop(crane, "cp_container_rust", (0.0, 0.0, -100.0), 0, (0.45, 1.12, 0.4))
    # arm: same axis as the greybox arm; origin at the tip (0, 19, -132), runs 36 m back down to (0, 2, -100)
    arm_rows = [1, 0, 0, 0, 0.88312, -0.46916, 0, 0.46916, 0.88312]
    d.raw(crane, "dd_jib", [arm_rows[0], 0, 0, 0, arm_rows[4] * 2.0, arm_rows[5] * 3.0, 0, arm_rows[7] * 2.0, arm_rows[8] * 3.0], (0, 19.0, -132.0))
    d.span(crane, (2.5, 18.0, -131.0), (2.5, 6.0, -112.0), 1.0)
    d.span(crane, (-2.5, 18.0, -131.0), (-3.5, 4.0, -118.0), 1.0)
    # catwalk: trusses and support cables under the deck, post-and-cable railing, siphon bundles overhead
    walk = d.group("Catwalk")
    for side in (-1, 1):
        for i in range(7):
            z = -138.0 - i * 10.5
            d.span(walk, (side * 3.3, 15.0, z), (side * 3.3, 15.0, z - 10.5), 1.0)
            d.prop(walk, "cp_ladder", (side * 3.2, 14.4, z), 90 * side, (1, 0.2, 1))
        d.prop(walk, "dd_jib", (side * 2.6, 14.1, -138.0), 180, (1.0, 0.8, 6.0))
    for i in range(10):
        z = -141.0 - i * 7.5
        d.span(walk, (-12.2, 12.0 - rnd.uniform(0, 1), z), (-3.2, 14.9, z), 1.4)
        d.span(walk, (12.2, 12.0 - rnd.uniform(0, 1), z + 3), (3.2, 14.9, z + 3), 1.4)
    bundle = d.group("Cables")
    for i, x in enumerate((-9.0, -3.0, 4.5, 10.0)):
        d.span(bundle, (x, 22.0 + i * 0.6, -20.0), (x * 0.3, 24.0, -70.0), 2.6)
        d.span(bundle, (x * 0.3, 24.0, -70.0), (x * 0.2, 22.0, -120.0), 2.6)
    for i in range(4):
        z0 = -142.0 - i * 18.0
        d.span(bundle, (-2.4, 19.0, z0), (2.4, 19.4, z0 - 6.0), 0.5)
    d.span(bundle, (-2.4, 20.3, -136.0), (-2.4, 20.3, -209.0), 1.0)
    d.span(bundle, (2.4, 20.3, -136.0), (2.4, 20.3, -209.0), 1.0)
    d.prop(d.group("Exit"), "dd_exit_chevron", (11.8, 15.0, -196.0), 90, (1.2, 2.0, 1.0))
    d.save()


gap()
catwalk()
