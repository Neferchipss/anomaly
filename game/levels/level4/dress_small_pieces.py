"""Places the base08 kit's small pieces (greebles, trim, ducts, windows, locker, pylons) on Level 4's trench, gallery
and rampart (#858). Writes ONE `SmallPieces` node per scene with one `yard_prop.gd` child per kind (a MultiMesh), and
replaces that node on every re-run, so the layout is edited here, not in the .tscn.

Run:  python game/levels/level4/dress_small_pieces.py

Pieces are small clusters on faces the player passes close to; Level 4 has about 3,000 spare triangles, so most are the
8-46 triangle ones. Nothing has collision, so nothing protrudes more than 0.4 m from a surface.
"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))

# piece -> (front axis, distance from the mesh origin back to its rear face), measured from the .glb meshes
PIECES = {
    "b08_greeble_0p125x0p125x0p25": ("-z", 0.01),
    "b08_greeble_0p125x0p375x0p25": ("+z", 0.0),
    "b08_greeble_0p125x0p125x0p125_b": ("+x", 0.01),
    "b08_greeble_0p125x0p125x0p125_c": ("+x", 0.0),
    "b08_greeble_0p125x0p25x0p25_a": ("+z", 0.1),
    "b08_greeble_0p125x0p25x0p25_b": ("-z", 0.115),
    "b08_greeble_0p375x0p375x0p25": ("+x", 0.14),
    "b08_greeble_0p25x0p125x0p25_a": ("+y", 0.0),
    "b08_greeble_0p25x0p125x0p25_c": ("+y", 0.0),
    "b08_greeble_0p25x0p125x0p25_e": ("+y", 0.0),
    "b08_greeble_0p125x0p25x0p125_a": ("+z", 0.07),
    "b08_greeble_0p125x0p25x0p125_b": ("-z", 0.1),
    "b08_greeble_0p25x0p25x0p375": ("+x", 0.1),
    "b08_trim_strip_0p875x0p125x0p125": ("+x", 0.0),
    "b08_trim_plate_0p125x0p875x0p125_a": ("+x", 0.0),
    "b08_trim_plate_0p125x0p875x0p125_b": ("+x", 0.0),
    "b08_trim_plate_1p375x0p125x0p125": ("+x", 0.0),
    "b08_trim_plate_1p5x0p125x0p125": ("+x", 0.07),
    "b08_trim_plate_0p5x0p125x0p125": ("+y", 0.0),
    "b08_duct_1p125x0p25x0p125": ("+x", 0.1),
    "b08_duct_1p125x0p375x0p25": ("+x", 0.1),
    "b08_duct_1x0p25x0p375": ("+x", 0.16),
    "b08_duct_1x0p625x0p5": ("+x", 0.18),
    "b08_duct_1x0p625x0p125_b": ("+x", 0.11),
    "b08_window_frame_square": ("+x", 0.04),
    "b08_locker_tower": ("+z", -0.37),
}
LITE = {"b08_window_frame_square", "b08_pylon_post"}
# Slate only: in these shaded yards the orange kit material reads red, which is a reserved colour.

G = "b08_greeble_"
T = "b08_trim_plate_"
D = "b08_duct_"
STRIP = "b08_trim_strip_0p875x0p125x0p125"

# a cluster is a list of (piece, metres along the face, metres above the cluster's base)
CLUSTERS = {
    "conduit": [(D + "1p125x0p25x0p125", 0.0, 1.55), (G + "0p25x0p25x0p375", -0.9, 1.45),
                (G + "0p125x0p25x0p125_a", 0.85, 1.5), (T + "0p125x0p875x0p125_a", -0.9, 0.35)],
    "vent": [(D + "1x0p625x0p125_b", 0.0, 0.5), (T + "1p375x0p125x0p125", 0.0, 1.45),
             (G + "0p125x0p125x0p25", -0.95, 1.1), (G + "0p125x0p125x0p25", 0.95, 1.1)],
    "hatch": [(G + "0p25x0p125x0p25_c", -0.3, 1.2), (G + "0p25x0p125x0p25_e", 0.3, 1.2),
              (T + "1p5x0p125x0p125", 0.0, 1.65), (G + "0p125x0p375x0p25", 0.95, 0.95), (STRIP, 0.0, 2.3)],
    "service": [(D + "1x0p625x0p5", 0.0, 0.0), (D + "1p125x0p375x0p25", 0.0, 1.05),
                (G + "0p125x0p25x0p25_a", -0.95, 1.0), (G + "0p125x0p25x0p25_b", 0.95, 1.0),
                (G + "0p375x0p375x0p25", -0.95, 0.35)],
    "rivets": [(T + "0p5x0p125x0p125", -0.55, 1.75), (T + "0p5x0p125x0p125", 0.55, 1.75),
               (G + "0p125x0p125x0p125_b", -0.5, 1.35), (G + "0p125x0p125x0p125_c", 0.0, 1.3),
               (T + "0p125x0p875x0p125_b", 0.8, 0.5), (G + "0p125x0p25x0p125_b", -0.9, 0.8),
               (G + "0p25x0p125x0p25_a", 0.2, 0.8), (D + "1x0p25x0p375", 0.0, 0.1)],
}

UP = (0.0, 1.0, 0.0)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def neg(a):
    return tuple(-v for v in a)


def transform(columns, origin):
    # .tscn Transform3D takes the basis row by row; `columns` are where local X, Y and Z end up
    nums = [columns[c][r] for r in range(3) for c in range(3)] + list(origin)
    return "Transform3D(%s)" % ", ".join("%g" % (round(v, 4) + 0.0) for v in nums)


class Layout:
    def __init__(self):
        self.kinds = {}

    def mount(self, piece, point, normal):
        """`piece` with its back on the surface at `point`, facing along the horizontal `normal`."""
        front, back = PIECES[piece]
        if front == "+x":
            cols = (normal, UP, cross(normal, UP))
        elif front == "+z":
            cols = (cross(UP, normal), UP, normal)
        elif front == "-z":
            cols = (cross(UP, neg(normal)), UP, neg(normal))
        else:  # "+y": a flat part lying on the wall
            cols = (cross(normal, UP), normal, UP)
        origin = tuple(point[i] + normal[i] * (back + 0.004) for i in range(3))
        self.kinds.setdefault(piece, []).append(transform(cols, origin))

    def cluster(self, name, base, normal):
        along = cross(normal, UP)
        for piece, u, v in CLUSTERS[name]:
            self.mount(piece, tuple(base[i] + along[i] * u + UP[i] * v for i in range(3)), normal)

    def stand(self, piece, point):
        self.kinds.setdefault(piece, []).append(transform(((1, 0, 0), UP, (0, 0, 1)), point))

    def write(self, filename):
        path = os.path.join(HERE, filename)
        text = open(path, encoding="utf-8", newline="").read()
        eol = "\r\n" if "\r\n" in text else "\n"
        text = text.replace("\r\n", "\n")
        text = re.split(r'\n\[node name="SmallPieces" type="Node3D" parent="\."\]', text)[0].rstrip("\n")
        nodes = ['[node name="SmallPieces" type="Node3D" parent="."]']
        for piece in sorted(self.kinds):
            node = ('[node name="%s" type="Node3D" parent="SmallPieces"]\nscript = ExtResource("prop_script")\n'
                    'kit = "%s"\ninstances = Array[Transform3D]([%s])' % (piece, piece, ", ".join(self.kinds[piece])))
            if piece in LITE:
                node += "\nlite = true"
            nodes.append(node)
        text += "\n\n" + "\n\n".join(nodes) + "\n"
        open(path, "w", encoding="utf-8", newline="").write(text.replace("\n", eol))
        print("%s: %d kinds, %d pieces" % (filename, len(self.kinds), sum(len(v) for v in self.kinds.values())))


E, W, S = (1.0, 0.0, 0.0), (-1.0, 0.0, 0.0), (0.0, 0.0, 1.0)  # face normals (S looks back at the arriving player)


def rampart():
    a = Layout()
    # bunker faces toward the yard (x = +-8), between the door, the firing slit and the bridge
    for x, n, zs in ((-8.0, E, (-6.0, -0.4, 6.0)), (8.0, W, (6.0, 0.4, -6.0))):
        for name, z in zip(("service" if x < 0 else "conduit", "conduit", "rivets" if x < 0 else "hatch"), zs):
            a.cluster(name, (x, 0.0, z), n)
        a.mount("b08_window_frame_square", (x, 2.9, zs[0]), n)
        a.mount("b08_trim_plate_1p375x0p125x0p125", (x, 4.7, zs[0]), n)
    # wall tops: posts on the roofs' inner parapets, seen from the entry
    for p in ((-8.15, 7.1, 6.8), (8.15, 7.1, 6.8)):
        a.stand("b08_pylon_post", p)
    a.write("l4_a1_checkpoint_rampart.tscn")


def trench():
    a = Layout()
    # emplacements: the face beside the road
    names = ("conduit", "service", "rivets", "conduit", "conduit", "conduit", "hatch")
    blocks = ((-9, -124), (9, -134), (-9, -150), (9, -158), (-9, -176), (9, -184), (-11.5, -78))
    for name, (x, z) in zip(names, blocks):
        inward = E if x < 0 else W
        a.cluster(name, (x + inward[0] * 2.575, 3.84, z + 0.07), inward)
    # trench revetment (bank faces x = +-4.12, floor 1.28)
    for name, x, z in (("hatch", -4.12, -122.0), ("conduit", -4.12, -146.0), ("conduit", 4.12, -149.0)):
        a.cluster(name, (x, 1.28, z), E if x < 0 else W)
    # Outpost 2's gate wings
    a.cluster("vent", (-12.8, 3.84, -229.64), S)
    a.write("l4_c4a_perimeter_trench.tscn")


def gallery():
    a = Layout()
    # armoury: the rack faces and the hall walls behind them
    for name, x, z in (("hatch", -12.35, -15.0), ("conduit", 12.35, -30.0)):
        a.cluster(name, (x, 0.0, z), E if x < 0 else W)
    a.mount("b08_locker_tower", (-15.98, 0.0, -24.0), E)
    a.cluster("service", (-15.98, 0.0, -27.0), E)
    # gallery: the east wall between the wayfinding bands
    for name, z in (("conduit", -137.0), ("conduit", -163.0), ("hatch", -188.0)):
        a.cluster(name, (15.5, 7.68, z), W)
    a.write("l4_c4b_armory_gallery.tscn")


if __name__ == "__main__":
    rampart()
    trench()
    gallery()
