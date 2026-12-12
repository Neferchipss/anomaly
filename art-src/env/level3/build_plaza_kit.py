"""Overpass Plaza kit (#415, Level 3 arena 2): broken overpass decks and columns, concrete piers, the north tunnel
portal, crushed stalls and buses, the satchel ledges with their cracked "blast me" faces.
Reuses the Bazaar kit's helpers and palette (executes build_bazaar_kit.py up to its first piece), adds concrete
colours, and exports into game/art/env/level3/ next to the Bazaar pieces.

Run:  blender -b --python art-src/env/level3/build_plaza_kit.py
Godot coordinates (x right, y up, z toward the viewer), 1 unit = 1 m. Cover shells wrap the arena's collision boxes
(origin = box centre) and envelope them by 1-2 cm, tops 5-8 mm above, so the greybox never shows.
Wall pieces face +Z with the wall surface at z = 0. `_nl` materials are flat paint (no ink outline).
No amber, cyan, red or acid green; no black-and-bone chevrons (those are for locked exits only).
"""
import math
import os
import random
import sys
import traceback

_here = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_here, "build_bazaar_kit.py"), encoding="utf-8").read()
_src = _src.split("# ====================================================================== bus hulls")[0]
exec(compile(_src, "build_bazaar_kit_helpers", "exec"))  # noqa: S102 (same repo, same helpers: no copy to drift)

PLAZA_PALETTE = {
    "bz_conc": "8c7f70",
    "bz_conc_dark": "5e5348",
    "bz_conc_light": "b3a592",
    "bz_rebar": "4a3228",
}
for _name, _hex in PLAZA_PALETTE.items():
    _m = bpy.data.materials.new(_name)
    _m.use_nodes = True
    _b = _m.node_tree.nodes["Principled BSDF"]
    _b.inputs["Base Color"].default_value = tuple(lin(int(_hex[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)
    _b.inputs["Roughness"].default_value = 0.92
    MATS[_name] = _m


def rebar(p0, p1, r=0.028, mat="bz_rebar"):
    return tube(p0, p1, r, mat, sides=4)


def ray(c, ang, ln, w, mat, z, t=0.012):
    """Thin line of length ln from point c (in the XY plane) at angle ang (radians, 0 = +x)."""
    mid = (c[0] + math.cos(ang) * ln / 2, c[1] + math.sin(ang) * ln / 2, z)
    return rect(mid, ln, w, mat, t, rot=(0, 0, ang))


def ragged(cx, cy, rx, ry, z, mat, seed, n=11, t=0.02):
    """A jagged blob (spalled patch) facing +Z."""
    rnd = random.Random(seed)
    pts = []
    for i in range(n):
        a = math.tau * i / n
        k = rnd.uniform(0.62, 1.0)
        pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k, z))
    # fan triangulation as one polygon would be non-planar-safe: use a plate per triangle fan slice
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        plate([(cx, cy, z), a, b], t, mat)


# ====================================================================== overpass decks
def deck(w, d, breaks, seed):
    """Shell for a 0.8 m thick deck slab (origin = box centre). `breaks`: ends that are sheared (+x, -x)."""
    rnd = random.Random(seed)
    box((w + 0.04, 0.8 + 0.02 + 0.008, d + 0.04), (0, 0.004, 0), "bz_conc", bevel=0.03)
    # painted edge lines and a broken centre line on the road surface (flat paint)
    for sz in (-1, 1):
        rect((0, 0.41, sz * (d / 2 - 0.35)), w - 0.2, 0.14, "bz_bone_nl", 0.004, rot=(-math.pi / 2, 0, 0))
    n = int(w // 1.6)
    for i in range(n):
        if rnd.random() < 0.8:
            rect((-w / 2 + 0.9 + i * 1.6, 0.411, 0), 0.9, 0.12, "bz_bone_nl", 0.004, rot=(-math.pi / 2, 0, 0))
    # hairline cracks and scorch smears
    for i in range(7):
        x, z = rnd.uniform(-w / 2 + 0.6, w / 2 - 0.6), rnd.uniform(-d / 2 + 0.6, d / 2 - 0.6)
        rect((x, 0.411, z), rnd.uniform(0.7, 1.8), 0.05, "bz_scorch_nl", 0.004, rot=(-math.pi / 2, 0, rnd.uniform(0, 3.1)))
    # underside girders (dark, the deck is a shadow shape from the plaza)
    for z in (-d * 0.32, 0, d * 0.32):
        box((w - 0.2, 0.5, 0.4), (0, -0.62, z), "bz_conc_dark", bevel=0.02)
    for sgn in breaks:
        ex = sgn * (w / 2 + 0.02)
        # ragged lip: stepped teeth hang below the slab edge
        zs = [-d / 2 + d * (k + 0.5) / 7 for k in range(7)]
        for k, z in enumerate(zs):
            ln = rnd.uniform(0.3, 1.2)
            h = rnd.uniform(0.35, 0.9)
            box((ln, h, d / 7 * 0.92), (ex - sgn * ln * 0.3 + sgn * 0.05, -0.4 - h * 0.35, z), "bz_conc_dark",
                rot=(0, 0, sgn * rnd.uniform(-0.12, 0.12)))
        # a sheared tooth beyond the edge, and bare rebar fringes bending down
        for k in range(14):
            z = -d / 2 + 0.3 + (d - 0.6) * k / 13
            y = rnd.uniform(-0.25, 0.25)
            ln = rnd.uniform(0.7, 1.7)
            bend = rnd.uniform(0.15, 0.7)
            rebar((ex, y, z), (ex + sgn * ln * 0.7, y - 0.05, z))
            rebar((ex + sgn * ln * 0.7, y - 0.05, z), (ex + sgn * ln, y - bend, z + rnd.uniform(-0.1, 0.1)))
        # chunk of slab hanging by its rebar
        box((1.4, 0.5, d * 0.45), (ex + sgn * 0.5, -1.1, rnd.uniform(-d * 0.15, d * 0.15)), "bz_conc",
            rot=(0, 0, -sgn * 0.7), bevel=0.02)


for _name, (_w, _d, _br, _s) in {
        "l3_op_deck_span": (12.5, 5.0, (1,), 1),   # sheared at +x; the east span is yawed 180 deg
        "l3_op_deck_abut": (6.0, 5.0, (), 2),
        "l3_op_deck_bridge": (8.0, 2.8, (1, -1), 3)}.items():
    piece(_name)
    deck(_w, _d, _br, _s)


# ====================================================================== columns and piers
def column(seed):
    """Shell for a 1.6 x 5.7 x 2.2 overpass column (origin = box centre): spalled, rebar cage bared in two windows."""
    rnd = random.Random(seed)
    box((1.64, 5.72, 2.24), (0, 0, 0), "bz_conc", bevel=0.03)
    # capital and base flares
    box((1.9, 0.5, 2.5), (0, 2.5, 0), "bz_conc_dark", bevel=0.04)
    box((1.8, 0.4, 2.4), (0, -2.65, 0), "bz_conc_dark", bevel=0.04)
    # bare rebar cage window on each long face (+x / -x)
    for sx in (-1, 1):
        xf = sx * 0.821
        for k, y in enumerate((1.2, -0.6)):
            plate([(xf, y - 0.7, -0.7), (xf, y - 0.7, 0.7), (xf, y + 0.7, 0.55), (xf, y + 0.7, -0.6)] if sx > 0 else
                  [(xf, y - 0.7, 0.7), (xf, y - 0.7, -0.7), (xf, y + 0.7, -0.6), (xf, y + 0.7, 0.55)], 0.012, "bz_conc_dark")
            for z in (-0.5, -0.17, 0.17, 0.5):
                rebar((xf + sx * 0.03, y - 0.75, z), (xf + sx * 0.03, y + 0.75, z), 0.03)
            for yy in (y - 0.45, y, y + 0.45):
                rebar((xf + sx * 0.05, yy, -0.55), (xf + sx * 0.05, yy, 0.55), 0.022)
    # cracks and a painted height stripe
    for sx in (-1, 1):
        rect((sx * 0.822, -2.0, 0), 2.2, 0.3, "bz_bone_nl", 0.006, rot=(0, math.pi / 2 * sx, 0))
    # sheared stub of rebar poking out the top (the deck above is on a separate shell)
    for k in range(6):
        x, z = rnd.uniform(-0.6, 0.6), rnd.uniform(-0.9, 0.9)
        rebar((x, 2.86, z), (x + rnd.uniform(-0.1, 0.1), 2.86 + 0.0, z))


piece("l3_op_column")
column(7)


def pier(seed):
    """Shell for a 3.4 x 2.2 x 1.4 pier block (origin = box centre): broken jersey block, lane-number stencil."""
    rnd = random.Random(seed)
    box((3.44, 2.2 + 0.016, 1.44), (0, 0.004, 0), "bz_conc", bevel=0.05)
    box((3.5, 0.3, 1.5), (0, -0.95, 0), "bz_conc_dark", bevel=0.04)  # plinth
    for sz in (-1, 1):
        zf = sz * 0.722
        rot = (0, 0 if sz > 0 else math.pi, 0)
        rect((0, 0.45, zf), 2.6, 0.3, "bz_bone_nl", 0.006, rot=rot)
        for k in range(4):
            rect((-1.0 + k * 0.67, 0.05, zf), 0.34, 0.5, "bz_conc_dark" if k % 2 else "bz_scorch_nl", 0.006, rot=rot)
        ragged(rnd.uniform(-0.8, 0.8), -0.15, 0.35, 0.45, zf, "bz_conc_dark", seed + sz, t=0.01)
    # chipped top corner and short rebar stubs (under 0.15 m: the top is standable)
    for k in range(5):
        x = rnd.uniform(-1.4, 1.4)
        rebar((x, 1.108, rnd.uniform(-0.5, 0.5)), (x + 0.05, 1.23, rnd.uniform(-0.5, 0.5)), 0.022)
    box((0.7, 0.04, 0.5), (rnd.uniform(-1.2, 1.2), 1.11, 0.1), "bz_scorch_nl")


piece("l3_op_pier")
pier(11)


# ====================================================================== the satchel ledges
def ledge_deck():
    """Shell for a 7.6 x 0.8 x 5.6 satchel ledge slab (origin = box centre). Bone chalk edge on the south lip."""
    rnd = random.Random(21)
    box((7.64, 0.82 + 0.008, 5.64), (0, 0.004, 0), "bz_conc", bevel=0.03)
    # chalk lip along the plaza-facing (south, +z) edge: reads as "get up here", warm-white only
    rect((0, 0.411, 2.62), 7.4, 0.3, "bz_bone_nl", 0.004, rot=(-math.pi / 2, 0, 0))
    for k in range(7):
        rect((-3.3 + k * 1.1, 0.411, 2.2), 0.5, 0.12, "bz_bone_nl", 0.004, rot=(-math.pi / 2, 0, math.radians(35)))
    for i in range(5):
        rect((rnd.uniform(-3, 3), 0.411, rnd.uniform(-2, 1.5)), rnd.uniform(0.6, 1.4), 0.05, "bz_scorch_nl", 0.004,
             rot=(-math.pi / 2, 0, rnd.uniform(0, 3.1)))
    # sheared lip hanging under the south edge
    for k in range(8):
        box((rnd.uniform(0.4, 0.8), rnd.uniform(0.3, 0.7), 0.5), (-3.3 + k * 0.95, -0.5, 2.78), "bz_conc_dark",
            rot=(rnd.uniform(-0.1, 0.1), 0, rnd.uniform(-0.1, 0.1)))
    for k in range(10):
        x = -3.4 + k * 0.76
        rebar((x, -0.1, 2.82), (x, -0.2 - rnd.uniform(0, 0.3), 3.3 + rnd.uniform(0, 0.4)))


piece("l3_op_ledge")
ledge_deck()


def ledge_face(seed):
    """Shell for the 7.4 x 5.2 x 0.6 screen wall under a ledge (origin = box centre, front face at +z).
    A big spalled hole with bared rebar, bone-white fracture rays and a stencilled ring: 'blast me'."""
    rnd = random.Random(seed)
    zf = 0.32
    box((7.44, 5.24, 0.64), (0, 0, 0), "bz_conc", bevel=0.03)
    cx, cy = 0.0, -0.2
    ragged(cx, cy, 1.5, 1.15, zf + 0.003, "bz_conc_dark", seed, n=13, t=0.03)
    ragged(cx, cy, 0.95, 0.7, zf + 0.03, "bz_ink_nl", seed + 1, n=11, t=0.02)
    for k in range(7):  # bared rebar grid in the hole
        x = cx - 1.2 + k * 0.4
        rebar((x, cy - 1.0, zf + 0.06), (x, cy + 1.0, zf + 0.06), 0.03)
    for k in range(5):
        y = cy - 0.8 + k * 0.4
        rebar((cx - 1.3, y, zf + 0.09), (cx + 1.3, y, zf + 0.09), 0.026)
    # fracture rays from the hole, long and bright so the face reads from the other side of the plaza
    for k in range(12):
        a = math.tau * k / 12 + rnd.uniform(-0.12, 0.12)
        ln = rnd.uniform(1.4, 2.5)
        ray((cx + math.cos(a) * 1.3, cy + math.sin(a) * 1.0), a, ln, 0.07 if k % 2 else 0.05, "bz_bone_nl", zf + 0.005)
        if k % 3 == 0:  # a fork
            ex = cx + math.cos(a) * (1.3 + ln * 0.6)
            ey = cy + math.sin(a) * (1.0 + ln * 0.6)
            ray((ex, ey), a + 0.6, 0.7, 0.045, "bz_bone_nl", zf + 0.005)
    # stencilled ring around the hole (ticks in bone): a target, not a gameplay colour
    for k in range(24):
        a = math.tau * k / 24
        if k % 2 == 0:
            rect((cx + math.cos(a) * 2.15, cy + math.sin(a) * 1.7, zf + 0.004), 0.38, 0.09, "bz_bone_nl", 0.006,
                 rot=(0, 0, a + math.pi / 2))
    # soot above the hole, old patches elsewhere
    ragged(cx, cy + 1.55, 1.9, 0.5, zf + 0.004, "bz_scorch_nl", seed + 2, t=0.006)
    for k in range(3):
        ragged(rnd.choice((-2.9, 2.9)), rnd.uniform(-1.8, 1.6), 0.5, 0.6, zf + 0.002, "bz_conc_dark", seed + 5 + k, t=0.008)
    for sx in (-3.0, 3.0):  # horizontal formwork joints
        rect((sx, 0.9, zf + 0.002), 1.3, 0.03, "bz_conc_dark", 0.004)


piece("l3_op_ledge_face")
ledge_face(31)


# ====================================================================== the north tunnel portal
def portal():
    """Wall dressing around the north tunnel mouth: opening 3.8 wide x 4.2 high at x = 0 (floor y = 0), wall surface z = 0.
    Heavy stepped frame, scarred jambs, a broken lintel corner, a bone stencil."""
    rnd = random.Random(61)
    for sx in (-1, 1):
        box((1.3, 4.5, 0.7), (sx * 2.55, 2.25, 0.35), "bz_conc", bevel=0.05)
        box((0.5, 4.2, 0.9), (sx * 1.7, 2.1, 0.45), "bz_conc_dark", bevel=0.04)  # inner reveal, darker
        rect((sx * 2.6, 1.4, 0.71), 0.9, 2.2, "bz_scorch_nl", 0.004)  # tread burn on the jamb face
        for k in range(4):
            ray((sx * 2.2, 0.4 + k * 0.9), math.radians(80 + sx * 14), 0.7, 0.07, "bz_bone_nl", 0.713)
    box((7.4, 1.0, 0.8), (0, 4.8, 0.4), "bz_conc", bevel=0.05)  # lintel
    box((6.4, 0.5, 1.0), (0, 5.55, 0.5), "bz_conc_dark", bevel=0.04)  # upper step
    box((4.7, 0.5, 0.95), (0, 4.3, 0.47), "bz_conc_dark", bevel=0.03)  # drop beam that lowers the mouth
    # broken corner of the lintel and its rebar
    box((1.8, 0.8, 0.9), (2.9, 5.3, 0.5), "bz_conc_dark", rot=(0, 0, -0.35))
    for k in range(6):
        x = 2.9 + rnd.uniform(-0.4, 0.9)
        rebar((x, 4.6, 0.7 + rnd.uniform(-0.2, 0.1)), (x + rnd.uniform(0.1, 0.5), 4.1 - rnd.uniform(0, 0.5), 0.8))
    # bone stencil on the lintel: tunnel number blocks, big enough to read from the entry
    for k in range(5):
        rect((-1.6 + k * 0.8, 4.85, 0.805), 0.34, 0.55, "bz_bone_nl", 0.006)
    ray((-2.4, 4.85), 0, 0.45, 0.09, "bz_ink_nl", 0.81)
    # scarred scorch arch over the mouth (the Brute's gatling soot) and gouges in the road
    for k in range(7):
        a = math.radians(20 + k * 23)
        ray((math.cos(a) * 1.9, 4.2 + math.sin(a) * 0.5), a + math.pi / 2, 0.8, 0.12, "bz_scorch_nl", 0.955)
    rect((0, 0.012, 1.4), 3.0, 2.8, "bz_scorch_nl", 0.006, rot=(-math.pi / 2, 0, 0))


piece("l3_op_portal")
portal()


# ====================================================================== crushed stalls, barriers, buses
def stall_cover(seed):
    """Shell for a 1.1 x 1.1 x 3.6 cover box (origin = box centre) dressed as a crushed market stall. Nothing above 0.58."""
    rnd = random.Random(seed)
    box((1.14, 1.12, 3.64), (0, 0.005, 0), "bz_plank_dark", bevel=0.03)
    # counter planks on the long faces, a sagged canopy tarp laid over the top, collapsed poles
    for sx in (-1, 1):
        for y in (-0.38, -0.05, 0.28):
            box((0.03, 0.26, 3.5), (sx * 0.58, y, 0), "bz_plank", bevel=0.008)
    plate([(-0.6, 0.56, -1.8), (0.6, 0.56, -1.8), (0.6, 0.57, 1.8), (-0.6, 0.57, 1.8)], 0.015, "bz_tarp_ochre" if seed % 2 else "bz_tarp_teal")
    for k in range(5):
        z = -1.5 + k * 0.75
        box((1.2, 0.012, 0.18), (0, 0.575, z), "bz_cream" if k % 2 else "bz_rust", rot=(0, 0, 0))
    for k in range(4):
        z = rnd.uniform(-1.5, 1.5)
        tube((-0.55, 0.5, z), (0.7 + rnd.uniform(0, 0.4), 0.45, z + rnd.uniform(-0.6, 0.6)), 0.025, "bz_plank_dark", sides=5)
    # spilled crate and a few sacks flush on the top
    box((0.5, 0.2, 0.5), (0.0, 0.66, rnd.uniform(-1.2, 1.2)), "bz_plank", rot=(0, 0.5, 0.1), bevel=0.01)


piece("l3_op_stall_a")
stall_cover(1)
piece("l3_op_stall_b")
stall_cover(2)


def barrier():
    """Shell for a 3.6 x 1.1 x 0.65 deck cover (origin = box centre): broken jersey barrier."""
    box((3.64, 1.12, 0.69), (0, 0.005, 0), "bz_conc", bevel=0.04)
    box((3.7, 0.2, 0.76), (0, -0.5, 0), "bz_conc_dark", bevel=0.03)
    for sz in (-1, 1):
        rot = (0, 0 if sz > 0 else math.pi, 0)
        rect((0, 0.2, sz * 0.347), 3.2, 0.22, "bz_bone_nl", 0.006, rot=rot)
        ragged(0.9 * sz, -0.1, 0.5, 0.35, sz * 0.347, "bz_conc_dark", 70 + sz, t=0.01)
    for k in range(5):
        x = -1.4 + k * 0.7
        rebar((x, 0.56, 0.0), (x + 0.04, 0.68, 0.0), 0.024)


piece("l3_op_barrier")
barrier()


def bus_flat(variant):
    """A bus the Brute walked over: flattened to under 0.5 m, roof folded, wheels splayed. 2.6 x 9 m, long axis z, origin = floor centre."""
    rnd = random.Random(80 + variant)
    n = 9
    for k in range(n):
        z = -4.5 + (k + 0.5)
        h = rnd.uniform(0.2, 0.46)
        box((2.5, h, 0.99), (rnd.uniform(-0.05, 0.05), h / 2, z), "bz_rust" if k % 3 else "bz_corr_teal",
            rot=(rnd.uniform(-0.08, 0.08), 0, rnd.uniform(-0.1, 0.1)), bevel=0.02)
        rect((0, h + 0.012, z), 2.2, 0.22, "bz_cream", 0.006, rot=(-math.pi / 2, 0, 0))  # faded window belt
        if k % 2 == variant % 2:
            box((0.7, 0.06, 0.8), (rnd.uniform(-0.9, 0.9), h + 0.04, z), "bz_rust_dark", rot=(0, rnd.uniform(0, 3), 0))
    for sx in (-1, 1):
        for z in (-3.3, -1.1, 2.9):
            c = (sx * (1.4 + rnd.uniform(0, 0.25)), 0.2, z + rnd.uniform(-0.2, 0.2))
            tube((c[0] - sx * 0.2, c[1], c[2]), (c[0] + sx * 0.2, c[1], c[2]), 0.38, "bz_iron", sides=10)
    # the tread: two black bands straight down the bus (the centaur's tracks)
    for sx in (-1, 1):
        rect((sx * 0.62, 0.5, 0), 0.55, 8.6, "bz_scorch_nl", 0.004, rot=(-math.pi / 2, 0, 0))
    # torn flaps and a shredded corner
    for k in range(4):
        box((0.8, 0.04, 1.3), (rnd.uniform(-0.9, 0.9), 0.55, rnd.uniform(-4, 4)), "bz_rust_dark",
            rot=(0.2, rnd.uniform(0, 3), 0.15))


piece("l3_op_bus_flat_a")
bus_flat(0)
piece("l3_op_bus_flat_b")
bus_flat(1)


def stall_flat(variant):
    """A market stall pressed flat (under 0.4 m): planks, a torn tarp, spilled goods. 3 x 2 m, origin = floor centre."""
    rnd = random.Random(95 + variant)
    for k in range(9):
        box((rnd.uniform(1.0, 2.0), 0.05, 0.22), (rnd.uniform(-0.6, 0.6), 0.03 + 0.05 * (k % 3), -0.9 + k * 0.22),
            "bz_plank" if k % 2 else "bz_plank_dark", rot=(0, rnd.uniform(-0.3, 0.3), rnd.uniform(-0.05, 0.05)))
    plate([(-1.3, 0.26, -0.8), (0.9, 0.2, -1.0), (1.4, 0.12, 0.8), (-0.9, 0.18, 0.9)], 0.02,
          ("bz_tarp_ochre", "bz_tarp_teal", "bz_tarp")[variant % 3])
    for k in range(5):
        box((0.35, 0.3, 0.35), (rnd.uniform(-1.2, 1.2), 0.15, rnd.uniform(-0.9, 0.9)), "bz_sack", rot=(0, rnd.uniform(0, 3), 0), bevel=0.04)
    tube((-1.4, 0.05, -0.2), (1.2, 0.3, 0.6), 0.04, "bz_plank_dark", sides=5)


for _v in range(3):
    piece("l3_op_stall_flat_%s" % "abc"[_v])
    stall_flat(_v)


# ====================================================================== export
try:
    for name, objs in PIECES.items():
        if not name.startswith("l3_op_"):
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
        bpy.ops.object.convert(target="MESH")
        bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = name
        obj.data.name = name
        bpy.context.view_layer.update()
        assign_metric_uv(obj)
        obj.data.calc_loop_triangles()
        print("TRIS %s %d" % (name, len(obj.data.loop_triangles)))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                                  use_selection=True, export_apply=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "plaza_kit.blend"), compress=True)
except Exception:
    traceback.print_exc(file=sys.stdout)
    raise
