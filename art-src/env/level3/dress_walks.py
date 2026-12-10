"""Dresses the two Level 3 walk scenes (#486): the Shanty Overpass (C3A) and the Blast Breach (C3B).
Swaps the greybox materials for the Level 3 surface shader and appends a `Dressing` node of Level 3 kit
props (shanty stacks on both walls, hanging plank walkways, laundry canopy, billboard landmark, tread scars,
a rubble crown on the cracked barricade). No collision node's transform, size or shape is touched; the wreck
backdrop (no collision) is scaled up so it fills the sky slot.

Run once on the greybox scenes, from the repo root:  python art-src/env/level3/dress_walks.py
"""
import math
import os
import random
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
LEVELS = os.path.join(REPO, "game", "levels", "level3")
KIT = "res://art/env/level3/"
rnd = random.Random(486)


def srgb(h):
    return "Color(%s, 1)" % ", ".join("%.4f" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))


def surface(kind, base, accent, ink="3a2a20"):
    return ('shader = ExtResource("20_surface")\nshader_parameter/surface_kind = %d\n'
            'shader_parameter/albedo_color = %s\nshader_parameter/accent_color = %s\n'
            'shader_parameter/ink_color = %s\nshader_parameter/roughness_value = 0.95\n'
            'shader_parameter/specular_strength = 0.0\nshader_parameter/halftone_enabled = true\n'
            % (kind, srgb(base), srgb(accent), srgb(ink)))


# greybox material id -> comic surface (kinds: 0 asphalt, 1 stucco, 2 corrugated, 3 planks, 7 concrete)
MATERIALS = {
    "m_concrete": surface(7, "8c7f70", "5e5348", "2e2a24"),
    "m_ground": surface(0, "6a5d52", "b89c76", "2a201a"),
    "m_dark": surface(7, "54493f", "3a3028", "1c1612"),
    "m_rust": surface(1, "c9a57d", "a07a56"),
    "m_girder": surface(2, "7a5a3e", "5d7e7a"),
    "m_tin": surface(2, "8a6c52", "5d7e7a", "2a1e18"),
    "m_sheet": surface(2, "8a8272", "5d7e7a", "2a1e18"),
}

STACK = ("l3_stack_a", "l3_stack_b", "l3_stack_c")


def basis_rows(yaw=0.0, scale=(1, 1, 1)):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]


class Scene:
    def __init__(self, name, before):
        self.path = os.path.join(LEVELS, name)
        self.before = before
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
            if n != 1:
                print("note: %s has no %s" % (name, mat_id))

    def grow_wreck(self, k):
        """Scale the (non-collision) wreck backdrop about its base so it fills the sky slot."""
        pat = r'(\[node name="WreckSilhouette" type="Node3D" parent="Geometry/Backdrop"\]\ntransform = Transform3D\()[^)]*\)'
        m = re.search(pat, self.text)
        assert m, "wreck"
        old = [float(v) for v in re.search(r"\(([^)]*)\)", self.text[m.start():m.end()]).group(1).split(",")]
        rows = [old[0] * k, 0, 0, 0, old[4] * k, 0, 0, 0, old[8] * k]
        self.text = self.text[:m.start()] + m.group(1) + ", ".join("%g" % v for v in rows + old[9:]) + ")" + self.text[m.end():]

    def group(self, name, parent="Dressing"):
        self.nodes.append('[node name="%s" type="Node3D" parent="%s"]' % (name, parent))
        return parent + "/" + name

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

    def save(self):
        ext = ('[ext_resource type="Shader" path="%sbazaar_surface.gdshader" id="20_surface"]\n'
               '[ext_resource type="Script" path="%sbazaar_prop.gd" id="21_prop"]\n' % (KIT, KIT))
        self.text = self.text.replace("\n[sub_resource", ext + "\n[sub_resource", 1)
        self.text = self.text.replace('[node name="PathWaypoints" type="Node3D" parent="."]',
                                      "\n\n".join(self.nodes) + '\n\n[node name="PathWaypoints" type="Node3D" parent="."]', 1)
        count = len(re.findall(r"^\[(?:ext|sub)_resource", self.text, flags=re.M)) + 1
        self.text = re.sub(r"load_steps=\d+", "load_steps=%d" % count, self.text, count=1)
        open(self.path, "w", encoding="utf-8", newline="").write(self.text.replace("\n", self.eol))
        print(self.path, self.count, "kit props")


def wall_stacks(d, parent, z0, z1, tiers, step=6.0, skip=()):
    """Shanty stacks on both inner wall faces (x = +-15). `tiers` = list of (base_y, z_from, z_to, keep_ratio).
    Wall pieces face +Z with the wall at z = 0, so yaw +90 faces +X (west wall) and -90 faces -X (east wall)."""
    for side in (1, -1):
        for base, za, zb, keep in tiers:
            z = max(z0, za)
            while z > max(z1, zb):
                if rnd.random() <= keep and not any(a >= z >= b for a, b in skip):
                    d.prop(parent, rnd.choice(STACK), (-side * 14.99, base + rnd.uniform(-0.12, 0.12), z + rnd.uniform(-0.25, 0.25)),
                           90 * side, (1.45, rnd.uniform(0.97, 1.03), 1.0))
                z -= step


def lines(d, parent, pts, piece, scale_x, y, yaw=0.0):
    for z in pts:
        d.prop(parent, piece, (0, y + rnd.uniform(-0.4, 0.4), z), yaw, (scale_x, 1, 1))


# ================================================================ C3A, the Shanty Overpass
def overpass():
    d = Scene("l3_c3a_shanty_overpass.tscn", True)
    d.grow_wreck(2.5)
    stacks = d.group("WallStacks")
    wall_stacks(d, stacks, -2, -236, [
        (-12.3, -44, -192, 1.0),   # below the deck: the shanty rows go all the way down to the canyon street
        (-3.1, -2, -236, 1.0),
        (6.1, -2, -236, 1.0),
        (15.3, -2, -236, 0.55),
    ])
    # the landmark: a shanty tower either side of the deck mouth, taller than anything near it, and the wreck billboard
    tower = d.group("OverpassGate")
    for side in (1, -1):
        for k in range(2):
            d.prop(tower, STACK[(k + (side > 0)) % 3], (-side * 14.2, 15.3 + 9.0 * k, -72.0), 90 * side, (1.9, 1.0, 1.7))
        d.prop(tower, "l3_roof_litter_a", (-side * 12.3, 33.5, -72.0), 25 * side, 1.2)
    d.prop(tower, "l3_billboard_wreck", (13.7, 7.5, -40.0), -90, 2.2)
    d.prop(tower, "l3_billboard_wreck", (-13.7, 9.2, -134.0), 90, 1.7)
    # laundry canopy crossing the corridor above the deck
    laundry = d.group("LaundryCanopy")
    for z, y in ((-74.0, 12.5), (-94.0, 11.8), (-124.0, 12.4), (-144.0, 11.9), (-174.0, 9.6)):
        d.prop(laundry, "l3_laundry_10", (0, y, z), 0, (2.9, 1, 1))
        d.prop(laundry, "l3_laundry_10", (0, y + 3.6, z - 3.0), 0, (2.9, 1.1, 1))
    # hanging plank walkways: lean-to shanty floors built out from the walls beside the deck
    walks = d.group("HangingWalks")
    for side in (1, -1):
        for i in range(6):
            z = -86.0 - 11.2 * i
            d.prop(walks, "l3_plank_bridge", (side * 11.9, 4.1 + rnd.uniform(-0.1, 0.1), z), 90, (1.0, 1.0, 1.0))
            if i % 2 == 0:
                d.prop(walks, "l3_roof_litter_%s" % "ab"[i // 2 % 2], (side * 11.9, 4.3, z + 1.0), rnd.uniform(0, 180), 0.7)
            else:
                d.prop(walks, "l3_cart_%s" % "ab"[i % 2], (side * 12.2, 4.25, z), 90, 0.8)
            d.prop(walks, "l3_laundry_8", (side * 11.2, 8.2 + rnd.uniform(-0.3, 0.3), z), 90, (1, 1, 1))
    # the yard: carts and crates along the walls, tread scars leading to the ramp
    yard = d.group("Yard")
    for i in range(5):
        for side in (1, -1):
            d.prop(yard, "l3_cart_%s" % "ab"[(i + (side > 0)) % 2], (side * 13.5, 0.0, -6.0 - i * 7.5 + rnd.uniform(-0.8, 0.8)), 90 * side, 1.0)
            if i % 2 == 0:
                d.prop(yard, "l3_step_crate", (side * 12.4, 0.0, -9.0 - i * 7.5), rnd.uniform(-20, 20), 1.0)
    for z in (-6.0, -20.0, -34.0):
        d.prop(yard, "l3_tread_scar", (3.0, 0.02, z), 0)
    # wrecked buses wedged under the deck (visual-only boxes in the greybox)
    for n in ("BusHullW", "BusHullE"):
        d.prop("Geometry/Story/" + n, "l3_bus_hull_%s" % ("a" if n.endswith("W") else "b"), (0, -2.5, 0), 0, (1.45, 1.45, 1.45))
    # plaza edge barriers wear Jersey-barrier shells
    for n in ("PlazaBarrierW", "PlazaBarrierE"):
        d.prop("Geometry/Story/" + n, "l3_op_barrier", (0, 0.05, 0), 0, (6.0 / 3.7, 1.2 / 1.3, 1.0 / 0.8))
    d.save()


# ================================================================ C3B, the Blast Breach
def breach():
    d = Scene("l3_c3b_blast_breach.tscn", True)
    d.grow_wreck(2.5)
    stacks = d.group("WallStacks")
    wall_stacks(d, stacks, -2, -232, [
        (-0.1, -2, -232, 1.0),
        (9.1, -2, -232, 1.0),
        (18.3, -2, -232, 0.5),
    ])
    # landmark: the toppled-gate roadblock cluster under a wreck billboard and a shanty tower
    mark = d.group("RoadblockLandmark")
    for side in (1, -1):
        for k in range(2):
            d.prop(mark, STACK[(k + (side > 0)) % 3], (-side * 14.2, 18.3 + 9.0 * k, -30.0), 90 * side, (1.9, 1.0, 1.7))
    d.prop(mark, "l3_billboard_wreck", (-13.7, 10.2, -24.0), 90, 2.0)
    d.prop(mark, "l3_laundry_10", (0, 12.2, -28.0), 0, (2.9, 1, 1))
    d.prop(mark, "l3_laundry_10", (0, 11.6, -44.0), 0, (2.9, 1, 1))
    for n, scale in (("RoadblockSlabA", (6.0 / 3.7, 1.8 / 1.3, 1.4 / 0.8)),
                     ("RoadblockSlabB", (2.4 / 3.7, 1.0 / 1.3, 3.0 / 0.8)),
                     ("RoadblockSlabC", (3.0 / 3.7, 1.0 / 1.3, 1.4 / 0.8))):
        d.prop("Geometry/Story/" + n, "l3_op_barrier", (0, 0.05, 0), 0 if n != "RoadblockSlabB" else 0, scale)
    # tread scars lead the eye down the street to the barricade
    street = d.group("TreadTrail")
    for z in (-8.0, -22.0, -50.0, -64.0, -78.0, -92.0, -106.0):
        d.prop(street, "l3_tread_scar", (4.5, 0.02, z), 0)
    # carts and crates against the walls
    yard = d.group("StreetLitter")
    for i in range(7):
        for side in (1, -1):
            z = -48.0 - i * 10.5 + rnd.uniform(-1, 1)
            d.prop(yard, "l3_cart_%s" % "ab"[(i + (side > 0)) % 2], (side * 13.5, 0.0, z), 90 * side, 1.0)
            if i % 3 == 0:
                d.prop(yard, "l3_step_crate", (side * 12.4, 0.0, z - 3.0), rnd.uniform(-20, 20), 1.0)
    # laundry canopy over the stair and balcony
    lc = d.group("LaundryCanopy")
    for z, y in ((-96.0, 11.4), (-122.0, 12.4), (-146.0, 11.6), (-170.0, 12.0)):
        d.prop(lc, "l3_laundry_10", (0, y, z), 0, (2.9, 1, 1))
    # the barricade: a rubble crown of shanty floors and litter on top of the plates. Children of Panels, so the
    # whole crown disappears with the plates when the satchel opens the way.
    crown = d.group("Crown", "CrackedBarricade/Panels")
    for i, x in enumerate((-8.4, -4.2, 0.0, 4.2, 8.4)):
        d.prop(crown, STACK[i % 3], (x, 5.95, 0.05), 0, (1.0, 0.24, 0.55))
    for x, p in ((-7.0, "a"), (1.5, "b"), (7.5, "a")):
        d.prop(crown, "l3_roof_litter_" + p, (x, 7.4, 0.0), rnd.uniform(0, 180), 0.8)
    # the overlook billboard's greybox posts wear nothing extra; the posts and chalk face are surfaced by the material swap
    d.save()


overpass()
breach()
