"""Hanging Derrick kit (#414): builds the derrick crane, berm skins, Kite nests, siphon rigging and yard
dressing procedurally, saves derrick_kit.blend and exports one .glb per piece into game/art/env/level2/dd_*.glb.

Run:  blender -b --python art-src/env/level2/build_derrick_kit.py
Reuses the Crusher Pit kit's helpers (box, tube, prism, sag_points, palette, Godot-coordinate conversion) by
executing the top of build_crusher_kit.py, so both kits keep one look. Helpers take GODOT coordinates (x right,
y up, z towards the viewer); 1 unit = 1 m. Zone 2 palette; no reserved colours (amber, cyan, red, acid green).
"""
import math
import os
import random
import sys
import traceback

# ---- shared helpers + palette from the Crusher Pit kit (everything above its first piece)
_here = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_here, "build_crusher_kit.py"), encoding="utf-8").read()
exec(compile(_src.split("# ------------------------------------------------------------ shipping containers")[0],
             "build_crusher_kit_head", "exec"), globals())

ROOT = _here
OUT = os.path.join(REPO, "game", "art", "env", "level2")

EXTRA = {
    "dd_lattice": "7a4f39",        # rusted lattice chords
    "dd_lattice_dark": "3c2e2a",   # bracing
    "dd_tarp_rust": "9a5b3c",
    "dd_tarp_sand": "b9a27a",
    "dd_tarp_teal": "5f7b78",
    "dd_stick": "5a4636",
    "dd_ballast": "4b4642",        # counterweight slabs
    "dd_tire": "262021",
    "dd_car_a": "7c4a37",          # crushed car bodies
    "dd_car_b": "5d6e6a",
    "dd_car_c": "9a7a46",
}
for _name, _hex in EXTRA.items():
    _m = bpy.data.materials.new(_name)
    _m.use_nodes = True
    _b = _m.node_tree.nodes["Principled BSDF"]
    _b.inputs["Base Color"].default_value = tuple(lin(int(_hex[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)
    _b.inputs["Roughness"].default_value = 0.92
    MATS[_name] = _m


# ------------------------------------------------------------ helpers
def vec(p):
    return Vector(p)


def frame(p0, p1):
    """Right-handed frame (x, y, z) with z along p0 -> p1 and y as close to world up as possible."""
    z = (vec(p1) - vec(p0)).normalized()
    up = Vector((0, 1, 0)) if abs(z.y) < 0.95 else Vector((1, 0, 0))
    x = up.cross(z).normalized()
    y = z.cross(x)
    return x, y, z


def lattice(p0, p1, half, bays, mat_chord, mat_brace, taper=1.0, chord_r=0.07, brace_r=0.04, rings=True):
    """Square-section lattice beam from p0 to p1: four chords, a ring and an alternating X-brace per bay.
    half = half width at p0; at p1 it is half * taper."""
    p0, p1 = vec(p0), vec(p1)
    x, y, z = frame(p0, p1)

    def corner(i, sx, sy):
        t = i / bays
        h = half * (1 - (1 - taper) * t)
        return p0.lerp(p1, t) + x * (sx * h) + y * (sy * h)

    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for sx, sy in corners:
        tube(corner(0, sx, sy), corner(bays, sx, sy), chord_r, mat_chord, r1=chord_r * (0.7 + 0.3 * taper), sides=6)
    for i in range(bays):
        for k, (sx, sy) in enumerate(corners):
            nx, ny = corners[(k + 1) % 4]
            # diagonal on each face, direction alternates with the bay so the lacing zig-zags
            if (i + k) % 2:
                tube(corner(i, sx, sy), corner(i + 1, nx, ny), brace_r, mat_brace, sides=4)
            else:
                tube(corner(i, nx, ny), corner(i + 1, sx, sy), brace_r, mat_brace, sides=4)
        if rings and i > 0:
            for k, (sx, sy) in enumerate(corners):
                nx, ny = corners[(k + 1) % 4]
                tube(corner(i, sx, sy), corner(i, nx, ny), brace_r * 0.9, mat_brace, sides=4)


def disc(centre, axis, radius, thick, mat, sides=10):
    a = vec(axis).normalized()
    tube(vec(centre) - a * thick / 2, vec(centre) + a * thick / 2, radius, mat, sides=sides)


def tilted_box(size, loc, mat, rot):
    return box(size, loc, mat, rot=rot)


def rag(top, width, length, mat, sway=0.0, thick=0.03):
    """A torn cloth strip hanging from `top` (Godot point): a thin box with a stepped, ragged lower edge."""
    top = vec(top)
    box((width, length, thick), (top.x, top.y - length / 2, top.z), mat, rot=(0, 0, sway))
    box((width * 0.55, length * 0.3, thick), (top.x + width * 0.22, top.y - length - length * 0.12, top.z), mat,
        rot=(0, 0, sway * 1.3))


# ================================================================== crane mast (origin: ground at the mast axis)
# The greybox mast is a 1.4 m box from y 2.2 to 10; the head is a 2.2 x 1 x 2.2 box at y 8.5. The lattice wraps both.
piece("dd_mast")
lattice((0, 2.2, 0), (0, 8.0, 0), 0.63, 6, "dd_lattice", "dd_lattice_dark", taper=0.98, chord_r=0.075, brace_r=0.045)
# slew ring at the foot of the mast
tube((0, 2.2, 0), (0, 2.55, 0), 1.32, "cp_iron", r1=1.18, sides=12)
tube((0, 2.55, 0), (0, 2.75, 0), 1.0, "cp_rust_dark", sides=12)
# the mast head shell (2.2 x 1 x 2.2 collision box at y 8.5): iron body, hazard band, cab on the east side
box((2.26, 0.98, 2.26), (0, 8.5, 0), "cp_iron")
box((2.3, 0.2, 2.3), (0, 8.18, 0), "cp_hazard")
box((2.3, 0.06, 2.3), (0, 9.015, 0), "cp_rust_dark")
for sx in (-1, 1):
    for sz in (-1, 1):
        box((0.12, 0.12, 0.12), (sx * 1.0, 9.06, sz * 1.0), "cp_steel")
box((1.0, 1.15, 1.3), (1.55, 8.55, 0.2), "cp_rust")           # operator cab
box((0.04, 0.6, 0.9), (2.07, 8.7, 0.2), "cp_iron")             # dark window
box((1.06, 0.1, 1.36), (1.55, 9.17, 0.2), "cp_rust_dark")
tube((1.2, 9.2, -0.2), (1.2, 10.0, -0.2), 0.03, "cp_steel", sides=4)  # whip aerial
# pyramid gantry above the head: the pendant lines run from its peak to the jib tips
PEAK = (0, 13.1, 0)
for sx in (-1, 1):
    for sz in (-1, 1):
        tube((sx * 0.85, 9.05, sz * 0.85), (sx * 0.16, 13.0, sz * 0.16), 0.08, "dd_lattice", sides=6)
for y, h in ((10.2, 0.62), (11.4, 0.4)):
    for sx, sz, nx, nz in ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1)):
        tube((sx * h, y, sz * h), (nx * h, y, nz * h), 0.04, "dd_lattice_dark", sides=4)
        tube((sx * (h + 0.18), y - 1.2, sz * (h + 0.18)), (nx * h, y, nz * h), 0.035, "dd_lattice_dark", sides=4)
box((0.8, 0.3, 0.8), (0, 13.1, 0), "cp_iron")
disc((0, 13.3, 0), (1, 0, 0), 0.34, 0.14, "cp_steel")
box((0.14, 0.5, 0.14), (0, 13.55, 0), "cp_rust_dark")
# ladder up the south face (towards the entry)
for y in [2.4 + 0.32 * i for i in range(20)]:
    tube((-0.22, y, 0.745), (0.22, y, 0.745), 0.022, "cp_steel", sides=4)
for sx in (-0.22, 0.22):
    tube((sx, 2.3, 0.745), (sx, 8.0, 0.745), 0.03, "cp_steel", sides=4)
    for y in (2.6, 5.0, 7.4):
        tube((sx, y, 0.745), (sx, y, 0.66), 0.025, "cp_steel", sides=4)

# ================================================================== a jib: tapered lattice boom (origin at the root, +Z to the tip)
JIB_LEN = 11.52
piece("dd_jib")
lattice((0, 0, 0), (0, 0, JIB_LEN), 0.4, 12, "dd_lattice", "dd_lattice_dark", taper=0.55, chord_r=0.07, brace_r=0.042)
box((1.0, 1.0, 0.55), (0, 0, 0.3), "cp_iron")                  # root collar on the mast head
box((1.04, 1.04, 0.12), (0, 0, 0.62), "cp_hazard")
for z0 in (4.3, 8.6):                                           # hazard bands around the boom
    box((0.82, 0.82, 0.22), (0, 0, z0), "cp_hazard")
box((0.5, 0.55, 0.6), (0, 0.05, JIB_LEN - 0.1), "cp_iron")     # tip housing
disc((0, -0.12, JIB_LEN + 0.15), (1, 0, 0), 0.34, 0.14, "cp_steel")
for sx in (-0.12, 0.12):
    box((0.05, 0.62, 0.18), (sx * 1.7, -0.05, JIB_LEN + 0.12), "cp_rust_dark")
# pendant lug near the tip
box((0.12, 0.34, 0.12), (0, 0.58, JIB_LEN - 0.9), "cp_iron")

# ================================================================== hook drop (origin at the jib tip, hangs along -Y 1.25 m)
piece("dd_hook_drop")
tube((0, 0, 0), (0, -0.95, 0), 0.032, "cp_cable", sides=5)
tube((0.05, 0, 0.0), (0.05, -0.9, 0), 0.02, "cp_steel", sides=4)
box((0.2, 0.26, 0.16), (0, -1.05, 0), "cp_iron")
box((0.12, 0.2, 0.2), (0, -1.1, 0), "cp_steel")
tube((0, -1.2, 0), (0, -1.25, 0), 0.03, "cp_rust_dark", sides=5)

# ================================================================== pendant (origin one end, +Z 10 m, a hint of sag)
piece("dd_pendant")
pts = sag_points((0, 0, 0), (0, 0, 10), 0.12)
cable(pts, 0.04, "cp_cable", sides=4)
cable([p + Vector((0.07, 0.03, 0)) for p in pts], 0.025, "cp_cable", sides=4)
for t in (0.2, 0.5, 0.8):
    p = pts[int(t * 14)]
    box((0.22, 0.22, 0.12), (p.x, p.y, p.z), "cp_iron")

# ================================================================== crane carbody shell (5 x 2.2 x 5 cover box, origin bottom centre)
piece("dd_base_shell")
W = 5.04
box((W, 2.0, W), (0, 1.0, 0), "cp_rust")                                   # body
box((W + 0.02, 0.16, W + 0.02), (0, 2.1, 0), "cp_rust_dark")               # top lip (top at 2.18)
box((W - 0.2, 0.028, W - 0.2), (0, 2.194, 0), "cp_iron")                    # deck plate: top 8 mm above the box
# crawler tracks on the +-x faces: a dark belt, shoes, sprocket drums
for sx in (-1, 1):
    box((0.2, 0.95, W + 0.04), (sx * (W / 2 + 0.07), 0.55, 0), "cp_iron")
    for i in range(17):
        z = -W / 2 + 0.22 + i * (W - 0.44) / 16
        box((0.26, 1.02, 0.1), (sx * (W / 2 + 0.1), 0.56, z), "cp_rust_dark")
    for z in (-W / 2 + 0.55, W / 2 - 0.55):
        disc((sx * (W / 2 + 0.2), 0.62, z), (1, 0, 0), 0.5, 0.12, "cp_steel", sides=10)
    box((0.3, 0.08, W + 0.05), (sx * (W / 2 + 0.1), 1.07, 0), "cp_iron")
# engine hood on the south face with vent slats and hazard
box((3.0, 1.2, 0.14), (0, 1.0, W / 2 + 0.07), "cp_iron")
for i in range(6):
    box((2.6, 0.06, 0.06), (0, 0.55 + i * 0.16, W / 2 + 0.16), "cp_steel")
box((W + 0.02, 0.18, 0.1), (0, 0.22, W / 2 + 0.05), "cp_hazard")
# counterweight: three stacked ballast slabs on the north face (the D-003 "behind the counterweight" landmark)
for i, (w, y) in enumerate(((4.5, 0.4), (4.2, 1.02), (3.8, 1.64))):
    box((w, 0.56, 0.5), (0, y, -W / 2 - 0.24), "dd_ballast", rot=(0, 0, 0.0))
    box((w - 0.4, 0.1, 0.06), (0, y + 0.1, -W / 2 - 0.52), "cp_rust_dark")
    for sx in (-1, 1):
        box((0.16, 0.16, 0.12), (sx * (w / 2 - 0.3), y + 0.1, -W / 2 - 0.5), "cp_steel")
box((0.3, 2.0, 0.14), (-1.9, 1.0, -W / 2 - 0.55), "cp_rust_dark")          # rust run
# bone-white stencilled number bar on the south hood
box((1.2, 0.2, 0.05), (-0.9, 1.7, W / 2 + 0.04), "cp_bone")
box((0.5, 0.2, 0.05), (0.7, 1.7, W / 2 + 0.04), "cp_bone")

# ================================================================== scrap berm skin (6.5 x 2.4 x 7 box, origin bottom centre, front = +X)
# Stays within a few cm of the collision box: layered crushed-car slabs on the front and side faces, half-buried
# tyres, a flat top plate (top 8 mm above the box) with a bone-white tag line. Walking surfaces stay flat.
piece("dd_berm_skin")
rng = random.Random(414)
BW, BH, BD = 6.5, 2.4, 7.0
CARS = ["dd_car_a", "dd_car_b", "dd_car_c", "cp_rust", "cp_rust_dark"]


def face_slabs(origin, tangent, length, normal, layers=4):
    """Layered slabs along one face of the berm. origin = face start (Godot point at floor level), tangent runs
    along the face, normal points out of the berm."""
    o, t, n = vec(origin), vec(tangent).normalized(), vec(normal).normalized()
    for layer in range(layers):
        y0 = layer * BH / layers
        u = 0.0
        while u < length - 0.2:
            w = min(rng.uniform(1.0, 2.0), length - u)
            h = BH / layers * rng.uniform(0.82, 0.98)
            out = rng.uniform(0.04, 0.1)
            c = o + t * (u + w / 2) + n * (out / 2 + 0.02) + Vector((0, y0 + h / 2 + 0.03, 0))
            mat = CARS[rng.randrange(len(CARS))]
            # box() takes size in local axes: x along the face, z through it; use the face yaw
            yaw = math.atan2(-t.z, t.x) if abs(n.x) > 0.5 else math.atan2(-t.z, t.x)
            box((w - 0.03, h, 0.06 + out), (c.x, c.y, c.z), mat, rot=(0, yaw, rng.uniform(-0.04, 0.04)))
            if rng.random() < 0.55:       # window / dark hollow
                c2 = c + n * (out / 2 + 0.03)
                box((w * 0.45, h * 0.42, 0.04), (c2.x, c2.y + 0.04, c2.z), "dd_tire", rot=(0, yaw, 0))
            u += w


face_slabs((BW / 2, 0, -BD / 2), (0, 0, 1), BD, (1, 0, 0))           # front (arena side)
face_slabs((-BW / 2, 0, BD / 2), (1, 0, 0), BW, (0, 0, 1), layers=3)   # +z side
face_slabs((BW / 2, 0, -BD / 2), (-1, 0, 0), BW, (0, 0, -1), layers=3)  # -z side
for z in (-2.4, -0.2, 2.0):                                             # half-buried tyres on the front
    tube((BW / 2 + 0.02, 0.45, z), (BW / 2 + 0.3, 0.45, z), 0.45, "dd_tire", sides=10)
    tube((BW / 2 + 0.3, 0.45, z), (BW / 2 + 0.34, 0.45, z), 0.22, "cp_steel", sides=10)
tube((BW / 2 + 0.02, 1.35, 1.0), (BW / 2 + 0.28, 1.35, 1.0), 0.4, "dd_tire", sides=10)
tube((BW / 2 + 0.28, 1.35, 1.0), (BW / 2 + 0.31, 1.35, 1.0), 0.2, "cp_steel", sides=10)
box((BW + 0.03, 0.01, BD + 0.03), (0, BH + 0.003, 0), "cp_rust_dark")   # top plate, top at BH + 8 mm
box((0.1, 0.012, BD - 0.4), (BW / 2 - 0.28, BH + 0.01, 0), "cp_hazard")
box((0.1, 0.012, BD - 0.4), (-BW / 2 + 0.28, BH + 0.01, 0), "cp_hazard")
for z in (-3.0, -1.0, 1.2, 3.1):                                                 # flat scrap plates on top
    box((rng.uniform(0.7, 1.3), 0.02, rng.uniform(0.5, 0.9)), (rng.uniform(-1.8, 1.4), BH + 0.02, z), "dd_car_b",
        rot=(0, rng.uniform(-1, 1), 0))

# ================================================================== Kite nest (origin bottom centre, ~2 m wide, 0.8 high)
piece("dd_kite_nest")
rng = random.Random(77)
N = 26
for i in range(N):
    a = math.tau * i / N + rng.uniform(-0.1, 0.1)
    r0 = rng.uniform(0.35, 0.55)
    r1 = rng.uniform(0.85, 1.05)
    y1 = rng.uniform(0.5, 0.78)
    tube((math.cos(a) * r0, 0.02, math.sin(a) * r0), (math.cos(a + 0.35) * r1, y1, math.sin(a + 0.35) * r1),
         rng.uniform(0.028, 0.045), "dd_stick" if i % 3 else "cp_rust_dark", sides=4)
for i in range(12):                                                       # inner weave: tangent sticks
    a = math.tau * i / 12
    r, y = 0.78, 0.2 + (i % 3) * 0.12
    tube((math.cos(a) * r, y, math.sin(a) * r), (math.cos(a + 0.7) * r, y + 0.06, math.sin(a + 0.7) * r), 0.03,
         "dd_stick", sides=4)
tube((0, 0.0, 0), (0, 0.05, 0), 0.5, "cp_rust_dark", sides=10)           # packed floor
# bone ribs standing up out of the bowl (curved: two segments each)
for i, a in enumerate((0.3, 1.9, 3.3, 4.6, 5.5)):
    r = 0.95
    p0 = (math.cos(a) * r, 0.3, math.sin(a) * r)
    p1 = (math.cos(a) * (r + 0.1), 0.95, math.sin(a) * (r + 0.1))
    p2 = (math.cos(a) * (r - 0.35), 1.35, math.sin(a) * (r - 0.35))
    tube(p0, p1, 0.042, "cp_bone", r1=0.034, sides=5)
    tube(p1, p2, 0.034, "cp_bone", r1=0.018, sides=5)
# skull-ish bone block in the bowl
box((0.34, 0.2, 0.26), (0.1, 0.18, 0.05), "cp_bone", rot=(0, 0.5, 0.1))
# torn tarp thrown over the west rim and sagging into the bowl, two more flaps hanging out
box((1.3, 0.04, 0.95), (-0.55, 0.64, 0.1), "dd_tarp_rust", rot=(0, 0.2, 0.42))
box((0.8, 0.04, 0.7), (-0.2, 0.86, -0.15), "dd_tarp_sand", rot=(0.18, -0.4, 0.25))
box((0.04, 0.8, 0.5), (-1.12, 0.3, 0.4), "dd_tarp_rust", rot=(0, 0, 0.1))
box((0.04, 0.55, 0.35), (-1.08, 0.18, -0.2), "dd_tarp_teal", rot=(0, 0.2, -0.15))
box((0.5, 0.04, 0.4), (0.45, 0.55, -0.6), "dd_tarp_teal", rot=(0.2, 0.5, -0.2))

# ================================================================== hanging tarp flags for the jibs (origin = top rope, hangs -Y)
piece("dd_tarp_flag")
tube((-0.8, 0, 0), (0.8, 0, 0), 0.025, "dd_stick", sides=4)
for i, (x, ln, mat, sw) in enumerate(((-0.62, 1.4, "dd_tarp_rust", 0.04), (-0.2, 1.9, "dd_tarp_sand", -0.03),
                                      (0.22, 1.2, "dd_tarp_teal", 0.05), (0.62, 1.65, "dd_tarp_rust", -0.04))):
    rag((x, -0.02, 0), 0.34, ln, mat, sw)
    tube((x, 0.0, 0), (x + 0.04, -0.12, 0), 0.02, "dd_stick", sides=4)

# ================================================================== chute screen (origin at the SpawnChute marker, mouth towards -Z)
# A beam on brackets over the roof hood and hanging tarp strips on chains 0.7 m in front of the mouth. Visual only.
piece("dd_chute_screen")
Z0 = -0.75
box((3.2, 0.16, 0.16), (0, 3.2, Z0), "cp_iron")
for sx in (-1.4, 1.4):
    box((0.14, 0.14, 0.7), (sx, 3.1, Z0 + 0.4), "cp_iron")
rng = random.Random(9)
mats = ["dd_tarp_rust", "dd_tarp_sand", "dd_tarp_teal", "dd_tarp_rust"]
for i in range(9):
    x = -1.4 + i * 0.35
    ln = rng.uniform(1.55, 2.2)
    rag((x, 3.14, Z0 - 0.02 - (i % 2) * 0.06), 0.31, ln, mats[i % 4], rng.uniform(-0.05, 0.05))
    tube((x, 3.2, Z0), (x, 3.0, Z0 - 0.04), 0.018, "cp_steel", sides=4)
for x in (-1.2, 0.0, 1.25):
    tube((x, 3.12, Z0 - 0.1), (x + 0.05, 1.1, Z0 - 0.12), 0.022, "cp_steel", sides=4)  # chains
    box((0.18, 0.12, 0.1), (x + 0.05, 1.05, Z0 - 0.12), "cp_iron")

# ================================================================== wall crest (origin bottom centre on the wall top, 8 m along X)
piece("dd_wall_crest")
rng = random.Random(5)
for i in range(7):
    x = -3.6 + i * 1.2 + rng.uniform(-0.15, 0.15)
    h = rng.uniform(0.9, 1.9)
    mat = ("cp_rust", "cp_rust_dark", "dd_car_a", "dd_car_b")[i % 4]
    box((rng.uniform(0.9, 1.3), h, 0.1), (x, h / 2, rng.uniform(-0.25, 0.25)), mat,
        rot=(0, rng.uniform(-0.2, 0.2), rng.uniform(-0.12, 0.12)))
for x in (-3.9, -1.4, 1.5, 3.8):
    tube((x, 0.0, 0.0), (x + 0.12, 2.6 + rng.uniform(0, 0.8), 0.1), 0.06, "cp_iron", sides=5)
tube((-3.9, 2.3, 0.05), (3.8, 2.5, 0.1), 0.03, "cp_cable", sides=4)
tube((-3.9, 1.5, 0.05), (3.8, 1.7, 0.1), 0.03, "cp_cable", sides=4)
box((1.3, 0.04, 0.8), (0.4, 1.7, 0.2), "dd_tarp_sand", rot=(0.3, 0.1, 0.2))
box((0.9, 0.04, 0.6), (-2.4, 2.1, -0.1), "dd_tarp_rust", rot=(-0.3, 0.3, -0.2))

# ================================================================== rigger's cache (the D-003 secret placeholder, origin bottom centre)
piece("dd_rigger_cache")
box((1.1, 0.7, 0.8), (0, 0.35, 0), "cp_wood")
box((1.14, 0.1, 0.84), (0, 0.72, 0), "cp_rust_dark")
for sx in (-0.4, 0.4):
    box((0.08, 0.72, 0.84), (sx, 0.36, 0), "cp_iron")
box((1.3, 0.04, 0.9), (0.15, 0.82, 0.05), "dd_tarp_sand", rot=(0, 0.15, 0.1))
tube((-0.55, 0.5, 0.42), (-0.2, 0.25, 0.46), 0.03, "cp_steel", sides=4)    # chain and padlock
box((0.12, 0.14, 0.06), (-0.2, 0.2, 0.46), "cp_iron")
tube((0.58, 0.75, 0.2), (0.66, 0.3, 0.2), 0.012, "cp_steel", sides=4)       # bone tag on a string
box((0.14, 0.2, 0.025), (0.66, 0.2, 0.2), "cp_bone")
tube((-0.7, 0, -0.3), (-0.7, 1.7, -0.3), 0.035, "dd_stick", sides=4)       # tally pole
for i in range(5):
    box((0.18, 0.025, 0.025), (-0.7, 1.0 + i * 0.12, -0.27), "cp_bone", rot=(0, 0, 0.5 if i % 2 else -0.5))

# ================================================================== exit chevron plate (black and bone), origin = bottom centre, faces +Z
piece("dd_exit_chevron")
box((3.0, 0.5, 0.06), (0, 0.25, 0), "cp_iron")
for i in range(7):
    x = -1.2 + i * 0.4
    box((0.12, 0.34, 0.03), (x - 0.06, 0.25, 0.04), "cp_bone", rot=(0, 0, 0.7))
    box((0.12, 0.34, 0.03), (x + 0.06, 0.25, 0.04), "cp_bone", rot=(0, 0, -0.7))

# ================================================================== export
try:
    for name, objs in PIECES.items():
        if not name.startswith("dd_"):
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
        bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = name
        obj.data.name = name
        obj.data.calc_loop_triangles()
        assign_metric_uv(obj)  # #1029: after the triangle count, UVs only; the count does not change
        print("TRIS %s %d" % (name, len(obj.data.loop_triangles)))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                                  use_selection=True, export_apply=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "derrick_kit.blend"), compress=True)
except Exception:
    traceback.print_exc(file=sys.stdout)
    raise
