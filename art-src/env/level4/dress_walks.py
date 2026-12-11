"""Dresses Level 4's three walks with the team's base08 bunker kit (#451): the Perimeter Trench, the Armory Gallery and
the Checkpoint Rampart (A1). Same approach as `dress_killing_yard.py` (#604): the greybox collision is never touched.
Each scene gets (1) its concrete / steel materials re-skinned onto the kit's weathered trim shader (same colours, world-space
rust and grime) and (2) ONE `Dressing` node of collision-free base08 kit pieces (`game/art/env/level4/yard_prop.gd`), plus the
few pieces the kit lacks (sandbags, dragon's teeth, floodlights) as small procedural props from the same script.

Kit pieces are fitted to the greybox boxes they wrap (`fit`): the piece's size comes from the table in
`game/art/env/kit_base08/README.md`, so a layout nudge only has to change a number here.

Triangle budget: Level 4 as a whole sits a few thousand triangles under the 400,000 of `test_perf_budget.gd` (the Killing Yard
alone is 290,000), so the pieces are chosen by triangles per metre covered: long flat wall plates (152 tris for 50 m2),
76-triangle chamfered blocks, the 132-triangle gate hall; nothing over 210 triangles.

Run once on the greybox scenes:  python art-src/env/level4/dress_walks.py
"""
import math
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
LEVELS = os.path.join(REPO, "game", "levels", "level4")
README = os.path.join(REPO, "game", "art", "env", "kit_base08", "README.md")
GRID = 1.28

# ---------------------------------------------------------------- kit sizes: piece -> (x wide, height, depth) in metres
NATIVE = {}
for line in open(README, encoding="utf-8"):
    m = re.match(r"\| `(b08_[^`]+)` \| ([\d.]+) x ([\d.]+) x ([\d.]+) \|", line)
    if m:
        gx, gy, gz = (float(m.group(i)) * GRID for i in (2, 3, 4))
        NATIVE[m.group(1)] = (gx, gz, gy)  # grid (x wide, y deep, z high) -> (x, height, depth)

PLATE = "b08_wall_6p125x0p125x5p25"          # flat wall plate 7.85 w x 6.66 h x 0.10 thick, 152 tris
SLAB = "b08_bunker_block_4p75x2p875x0p25"    # wall slab 0.35 thick x 6.0 long x 3.6 h, 208 tris
POST = "b08_support_post"                    # revetment post 0.45 x 2.4 x 0.45, 170 tris
BLOCK = "b08_block_3x2p625x1p125_c"          # chamfered bunker block 1.42 w x 3.29 h x 3.84 deep, 76 tris
CRATE = "b08_block_1x0p625x1"                # crate 1.28 x 0.82 x 1.28, 126 tris
GATE = "b08_gate_arch_hall"                  # the gate arch (hall): 3.2 thick x 7.0 h x 8.96 span, 132 tris


def xf(pos, yaw=0.0, scale=(1, 1, 1)):
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    basis = [c * scale[0], 0, s * scale[2], 0, scale[1], 0, -s * scale[0], 0, c * scale[2]]
    return "Transform3D(%s)" % ", ".join("%g" % round(v, 5) for v in basis + list(pos))


class Scene:
    def __init__(self, filename):
        self.path = os.path.join(LEVELS, filename)
        text = open(self.path, encoding="utf-8", newline="").read()
        self.eol = "\r\n" if "\r\n" in text else "\n"
        self.text = text.replace("\r\n", "\n")
        assert 'name="Dressing"' not in self.text, "already dressed"
        self.nodes = []
        self.boxes = {}
        box_re = re.compile(r'\[node name="([^"]+)" type="CSGBox3D" parent="([^"]+)"\]\ntransform = Transform3D\(([^)]*)\)\n'
                            r'(?:use_collision = true\n)?size = Vector3\(([^)]*)\)')
        for m in box_re.finditer(self.text):
            v = [float(x) for x in m.group(3).split(",")]
            self.boxes[m.group(1)] = {"basis": v[:9], "pos": tuple(v[9:12]), "size": tuple(float(x) for x in m.group(4).split(","))}
        self.counts = {}
        self.nodes.append('[node name="Dressing" type="Node3D" parent="."]')

    # -------------------------------------------------------------- nodes
    def group(self, name, parent="Dressing"):
        self.nodes.append('[node name="%s" type="Node3D" parent="%s"]' % (name, parent))

    def add(self, parent, name, transform, kit=None, kind=None, size=None):
        body = '[node name="%s" type="Node3D" parent="%s"]\ntransform = %s\nscript = ExtResource("prop_script")\n' % (name, parent, transform)
        if kit:
            # kit pieces never cast: the greybox wall or block behind them already does
            body += 'kit = "%s"\nno_shadow = true\n' % kit
            self.counts[kit] = self.counts.get(kit, 0) + 1
        if kind:
            body += 'kind = "%s"\nsize = Vector3(%g, %g, %g)\n' % ((kind,) + tuple(size))
            self.counts[kind] = self.counts.get(kind, 0) + 1
        self.nodes.append(body.rstrip("\n"))

    def fit(self, parent, name, kit, base, ext, yaw=0.0):
        """Stretches `kit` to a world-space extent `ext` = (x, height, z); `base` is the bottom centre. yaw 90 turns the
        piece's width onto the world Z axis (its depth onto X)."""
        nx, nh, nd = NATIVE[kit]
        if yaw % 180 == 0:
            scale = (ext[0] / nx, ext[1] / nh, ext[2] / nd)
        else:
            scale = (ext[2] / nx, ext[1] / nh, ext[0] / nd)
        self.add(parent, name, xf(base, yaw=yaw, scale=scale), kit=kit)

    def wrap(self, group, name, kind):
        b = self.boxes[name]
        self.add("Dressing/" + group, name, "Transform3D(%s)" % ", ".join("%g" % v for v in b["basis"] + list(b["pos"])),
                 kind=kind, size=b["size"])

    def slab_run(self, group, name, box, max_piece=6.5):
        """A kit wall slab along (and wrapping, +1.5 cm) a thin box such as a parapet."""
        cx, cy, cz = self.boxes[box]["pos"]
        sx, sy, sz = self.boxes[box]["size"]
        along_x = sx > sz
        length = sx if along_x else sz
        n = max(1, int(math.ceil(length / max_piece)))
        piece = length / n
        for i in range(n):
            off = -length / 2 + piece * (i + 0.5)
            if along_x:
                self.fit("Dressing/" + group, "%s_%d" % (name, i), SLAB, (cx + off, cy - sy / 2, cz), (piece, sy + 0.015, sz + 0.03), yaw=90)
            else:
                self.fit("Dressing/" + group, "%s_%d" % (name, i), SLAB, (cx, cy - sy / 2, cz + off), (sx + 0.03, sy + 0.015, piece))

    # -------------------------------------------------------------- materials
    def add_resources(self):
        first = re.search(r"^\[ext_resource[^\n]*\n", self.text, re.M)
        add = ('[ext_resource type="Script" path="res://art/env/level4/yard_prop.gd" id="prop_script"]\n'
               '[ext_resource type="Shader" path="res://art/env/kit_base08/b08_trim.gdshader" id="b08_trim"]\n')
        self.text = self.text[:first.start()] + add + self.text[first.start():]

    def reskin(self, weather, comic_id=None, standard=()):
        """weather: id -> (rust_amount, grime_amount, rust_height_m). `comic_id` names the greybox's comic-shader ext
        resource (materials already on it keep their numbers); `standard` lists StandardMaterial3D ids to convert."""
        def body(mat_id, albedo, rough, spec):
            rust, grime, rust_h = weather[mat_id]
            return ('[sub_resource type="ShaderMaterial" id="%s"]\nshader = ExtResource("b08_trim")\n'
                    'shader_parameter/albedo_color = %s\nshader_parameter/roughness_value = %s\n'
                    'shader_parameter/specular_strength = %s\nshader_parameter/normal_strength = 0.0\n'
                    'shader_parameter/rust_amount = %s\nshader_parameter/grime_amount = %s\n'
                    'shader_parameter/rust_height_m = %s\n' % (mat_id, albedo, rough, spec, rust, grime, rust_h))
        for mat_id in weather:
            if mat_id in standard:
                m = re.search(r'\[sub_resource type="StandardMaterial3D" id="%s"\]\nalbedo_color = (Color\([^)]*\))\nroughness = ([\d.]+)\n' % mat_id, self.text)
                assert m, mat_id
                self.text = self.text.replace(m.group(0), body(mat_id, m.group(1), m.group(2), 0.08) + "\n")
            else:
                m = re.search(r'\[sub_resource type="ShaderMaterial" id="%s"\]\nshader = ExtResource\("%s"\)\n'
                              r'shader_parameter/albedo_color = (Color\([^)]*\))\nshader_parameter/roughness_value = ([\d.]+)\n'
                              r'shader_parameter/specular_strength = ([\d.]+)\n' % (mat_id, comic_id), self.text)
                assert m, mat_id
                self.text = self.text.replace(m.group(0), body(mat_id, m.group(1), m.group(2), m.group(3)))

    def save(self):
        self.add_resources()
        subs = len(re.findall(r"^\[(?:ext|sub)_resource", self.text, re.M))
        self.text = re.sub(r"load_steps=\d+", "load_steps=%d" % (subs + 1), self.text, count=1)
        text = self.text.rstrip("\n") + "\n\n" + "\n\n".join(self.nodes) + "\n"
        open(self.path, "w", encoding="utf-8", newline="").write(text.replace("\n", self.eol))
        print("%s: %d dressing nodes %s" % (os.path.basename(self.path), len(self.nodes), self.counts))


# =========================================================================================== A1: Checkpoint Rampart
def dress_a1():
    s = Scene("l4_a1_checkpoint_rampart.tscn")
    weather = {"m_floor": (0.0, 0.2, 0.6), "m_wallLo": (0.27, 0.44, 3.0), "m_wallHi": (0.21, 0.4, 3.0), "m_lip": (0.12, 0.24, 1.0),
               "m_bunker": (0.24, 0.4, 3.0), "m_bunkerT": (0.18, 0.28, 1.0), "m_bridge": (0.18, 0.28, 1.0), "m_rail": (0.24, 0.24, 1.0),
               "m_cover": (0.18, 0.32, 1.4), "m_trap": (0.18, 0.32, 2.0), "m_alcove": (0.18, 0.32, 2.0), "m_sandbag": (0.1, 0.2, 0.6)}
    s.reskin(weather, comic_id="17_comic")
    for g in ("Walls", "Gatehouse", "Bunkers", "Cover", "Lights"):
        s.group(g)
    # wall plates, 2 cm proud of the inner faces. The spawn chutes (west z -10 and -2, east z -10 and 2) stay clear.
    for tag, side, spans in (("W", -1, ((-0.8, 12.5), (-8.7, -3.2))), ("E", 1, ((-8.7, 0.8), (3.2, 12.5)))):
        for i, (z0, z1) in enumerate(spans):
            s.fit("Dressing/Walls", "Plate%s%d" % (tag, i), PLATE, (side * 16.03, 0, (z0 + z1) / 2), (0.1, 6.66, z1 - z0), yaw=90)
    for sgn, tag in ((-1, "W"), (1, "E")):
        s.fit("Dressing/Walls", "PlateN%s" % tag, PLATE, (sgn * 9.45, 0, -13.03), (12.9, 6.66, 0.1))
        s.fit("Dressing/Walls", "PlateS%s" % tag, PLATE, (sgn * 10.5, 0, 13.03), (10.8, 6.66, 0.1))
    # the gate arch is the Checkpoint Rampart's gatehouse: a wide one in the entry wall, a narrow one over the exit portal
    s.fit("Dressing/Gatehouse", "GatehouseSouth", GATE, (0, 0, 13.6), (9.2, 6.6, 1.24), yaw=90)
    s.fit("Dressing/Gatehouse", "GatehouseNorth", GATE, (0, 0, -13.6), (5.8, 5.5, 1.24), yaw=90)
    # bunker faces toward the side lanes and the south ends (the north ends carry the spawn chutes)
    for side, tag in ((-1, "W"), (1, "E")):
        s.fit("Dressing/Bunkers", "Outer%s" % tag, PLATE, (side * 12.97, 0, 0), (0.1, 6.0, 13.5), yaw=90)
    # the 1.1 m parapets on the watch-bridge and the outer roof edges in kit slabs
    for name in ("Parapet_Bridge_S", "Parapet_Bridge_N"):
        s.slab_run("Cover", name, name, max_piece=16.5)
    for name in ("Sandbags_SW", "Sandbags_SE", "Sandbags_NW", "Sandbags_NE"):
        s.wrap("Cover", name, "sandbags")
    for name in ("TankTrap_CW", "TankTrap_CE", "TankTrap_SW", "TankTrap_NE"):
        s.wrap("Cover", name, "dragon_teeth")
    # floodlight rigs on the two south roof corners, aimed into the yard (-Z)
    s.add("Dressing/Lights", "FloodRoofW", xf((-12.2, 6.0, 6.3)), kind="floodlight", size=(1, 2.4, 1))
    s.add("Dressing/Lights", "FloodRoofE", xf((12.2, 6.0, 6.3)), kind="floodlight", size=(1, 2.4, 1))
    s.save()


# =========================================================================================== C4A: Perimeter Trench
def dress_c4a():
    s = Scene("l4_c4a_perimeter_trench.tscn")
    weather = {"m_concrete": (0.21, 0.36, 2.0), "m_concrete_dk": (0.06, 0.44, 3.0), "m_gunmetal": (0.33, 0.24, 3.0),
               "m_sand": (0.1, 0.2, 0.6), "m_ground": (0.0, 0.2, 0.6), "m_olive": (0.18, 0.32, 1.0)}
    s.reskin(weather, standard=set(weather))
    for g in ("Walls", "Gate", "Trench", "Emplacements"):
        s.group(g)
    # long wall plates along both perimeter walls (z +4.5 .. -229), 2 cm proud of the inner faces (x = +-15.5)
    run = 5
    length = 233.0 / run
    for side, tag in ((-1, "W"), (1, "E")):
        for i in range(run):
            s.fit("Dressing/Walls", "Plate%s%d" % (tag, i), PLATE, (side * 15.53, 0, 4.5 - length * (i + 0.5)), (0.1, 6.66, length), yaw=90)
    # Outpost 2's gate frame: kit plates over the posts, the lintel and the wing walls (front face z = -229.72)
    for side, tag in ((-1, "W"), (1, "E")):
        s.fit("Dressing/Gate", "Post%s" % tag, PLATE, (side * 7.68, 3.84, -229.69), (2.56, 10.24, 0.1))
        s.fit("Dressing/Gate", "Wall%s" % tag, PLATE, (side * 12.8, 3.84, -229.69), (5.12, 5.12, 0.1))
    s.fit("Dressing/Gate", "Lintel", PLATE, (0, 12.8, -229.69), (17.9, 1.28, 0.1))
    # trench revetment: plates over the bank faces and posts holding them (trench floor 1.28 m, bank top 3.84 m, bank face x = +-4.2)
    for side, tag in ((-1, "W"), (1, "E")):
        for i in range(4):
            s.fit("Dressing/Trench", "Revet%s%d" % (tag, i), PLATE, (side * 4.17, 1.28, -102.0 - 21.5 * (i + 0.5)), (0.1, 2.56, 21.5), yaw=90)
    for i in range(4):
        s.wrap("Trench", "TrenchSandbags_%d" % i, "sandbags")
    # gun emplacements: chamfered bunker blocks (their front lip is left bare for the greybox slit)
    for i in range(8):
        cx, cy, cz = s.boxes["Bunker_%d" % i]["pos"]
        s.fit("Dressing/Emplacements", "Block%d" % i, BLOCK, (cx, cy - 0.96, cz + 0.0675), (5.15, 1.935, 3.735))
    s.save()


# =========================================================================================== C4B: Armory Gallery
def dress_c4b():
    s = Scene("l4_c4b_armory_gallery.tscn")
    weather = {"m_concrete": (0.21, 0.36, 2.0), "m_concrete_dk": (0.06, 0.44, 3.0), "m_gunmetal": (0.33, 0.24, 3.0),
               "m_sand": (0.1, 0.2, 0.6), "m_ground": (0.0, 0.2, 0.6), "m_olive": (0.18, 0.32, 1.0)}
    s.reskin(weather, standard=set(weather))
    for g in ("Walls", "Hall", "Gallery"):
        s.group(g)
    # long wall plates: the hall's west wall (x = -16, z +4.5 .. -94.5) and the east wall up to the gallery deck (x = 15.5, to z -130)
    for i in range(3):
        s.fit("Dressing/Walls", "PlateW%d" % i, PLATE, (-16.03, 0, 4.5 - 33.0 * (i + 0.5)), (0.1, 6.66, 33.0), yaw=90)
    for i in range(4):
        s.fit("Dressing/Walls", "PlateE%d" % i, PLATE, (15.53, 0, 4.5 - 33.5 * (i + 0.5)), (0.1, 6.66, 33.5), yaw=90)
    # armoury: a chamfered kit block on each weapon rack
    for i in range(5):
        cx, cy, cz = s.boxes["WeaponRack_%d" % i]["pos"]
        s.fit("Dressing/Hall", "Rack%d" % i, BLOCK, (cx, 0, cz), (1.3, 1.8, 3.86))
    # gallery parapet in kit slabs (the long run; the short blasted stub keeps its greybox)
    s.slab_run("Gallery", "ParapetA", "ParapetA", max_piece=21.5)
    s.save()


if __name__ == "__main__":
    dress_a1()
    dress_c4a()
    dress_c4b()
