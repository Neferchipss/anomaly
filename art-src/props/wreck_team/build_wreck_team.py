"""Builds the horizon wreck from the team's robot in art-src/concept/environment/NewConcept.fbx (#947).

Run from the repo root:
    blender -b --factory-startup --python art-src/props/wreck_team/build_wreck_team.py
Writes art-src/props/wreck_team/wreck_team.blend and game/art/props/wreck_backdrop/wreck_backdrop.glb.

Steps: import the FBX (Cycles disabled first: Blender 5.1 crashes on the FBX lights otherwise), keep the robot
parts, split them into zones (hull / ink cables / core / ember cable ends), decimate each part to a share of the
horizon budget, pose the fallen machine (#2065, `pose`), add the black cables, join per zone, give the wreck
materials, scale so the BODY is MODEL_HEIGHT_M tall above the ground (not the arm), origin on the ground at
the body's axis, +Y up in the glb. Nothing is scaled or deleted: the pose only moves and turns whole parts.
"""
import math
import os
import random

import addon_utils
import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
FBX = os.path.join(ROOT, "art-src", "concept", "environment", "NewConcept.fbx")
BLEND = os.path.join(ROOT, "art-src", "props", "wreck_team", "wreck_team.blend")
GLB = os.path.join(ROOT, "game", "art", "props", "wreck_backdrop", "wreck_backdrop.glb")
MODEL_HEIGHT_M = 100.0
TARGET_TRIS = 30000
MATS = {"hull": ("wreck_hull", 0x472221), "ink": ("wreck_ink", 0x1A1113),
        "core": ("wreck_core", 0xFFB21F), "ember": ("wreck_ember", 0xD96743),
        "cable": ("wreck_cable", 0x0B080A)}
# Zones by object name (the FBX has no usable materials on the robot).
CORE = {"Cylinder.106", "Cylinder.107", "Cylinder.111", "Cylinder.126", "Sphere",
        "Cylinder.103", "Cube.177"}
EMBER = {"BézierCurve.024", "BézierCurve.025", "BézierCurve.053", "BézierCurve.056"}
# The body's vertical axis in the FBX (the broken arm floats off to +Y).
BODY_X, BODY_Y = -5.0, 245.0


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    lin = tuple(srgb_to_linear(((rgb >> s) & 255) / 255.0) for s in (16, 8, 0)) + (1.0,)
    bsdf.inputs["Base Color"].default_value = lin
    m.diffuse_color = lin
    bsdf.inputs["Roughness"].default_value = 1.0
    return m


def robot_parts():
    out = []
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        c = sum((o.matrix_world @ Vector(v) for v in o.bound_box), Vector()) / 8
        if c.z > 60 and max(o.dimensions) < 250 and -120 < c.x < 130:
            if any(m is not None for m in o.data.materials):
                continue  # the 'Rock' debris on the ground is scenery, not the robot
            out.append(o)
    return out


def zone_of(o):
    if o.name in CORE:
        return "core"
    if o.name in EMBER:
        return "ember"
    if o.name.startswith("BézierCurve") or min(o.dimensions) < 1.0:
        return "ink"
    return "hull"


def share_ratio(tris, budget):
    """Per-part keep ratio r: each part keeps max(min(t, 24), t * r) tris, summing to budget."""
    lo, hi = 0.0, 1.0
    for _ in range(40):
        r = (lo + hi) / 2
        if sum(max(min(t, 24), t * r) for t in tris) > budget:
            hi = r
        else:
            lo = r
    return lo


# Pose (#2065), in the placed frame: +z up, -y towards the player, units of the original build (arm = 100 tall).
# Leg object -> (knee radius, knee height, knee bend in degrees (+ buckles, - reaches), extra yaw in degrees).
LEGS = {"Cylinder.002": (26.0, 33.0, -16.0, -22.0), "Cylinder.004": (29.0, 23.0, 40.0, 0.0),
        "Cylinder.005": (26.0, 33.0, 52.0, 6.0), "Cylinder.006": (26.0, 33.0, 46.0, -6.0)}
HIP = (6.0, 18.0)  # radius, height
LEAN_FORWARD, LEAN_SIDE, BODY_DROP = 8.0, 8.0, -9.0
MODEL_YAW = 24.0  # turns the lean and the reaching leg into the player's view
GROUND_SINK = 2.0
TOUCH = 1.2  # parts closer than this count as attached
# The torn arm: two struts meeting at a raised joint. (from, to) points before and after, in the placed frame.
ARM_SPLIT_X = 66.0
ARM_INNER = ((36.0, 0.0, 57.0), (57.0, 0.0, 68.0), (27.0, -6.0, -1.0), (46.0, -10.0, 17.0))
ARM_OUTER = ((72.0, 0.0, 68.0), (123.0, 0.0, 64.0), (45.0, -10.0, 16.0), (97.0, -22.0, 0.0))
CABLES = 5
CABLE_RADIUS = 2.4


def centre(o):
    return sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices)


def low(objs):
    return min(v.co.z for o in objs for v in o.data.vertices)


def islands(o):
    """Vertex index lists of the connected pieces of a mesh."""
    me = o.data
    par = list(range(len(me.vertices)))

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a

    for e in me.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        if a != b:
            par[a] = b
    out = {}
    for i in range(len(me.vertices)):
        out.setdefault(find(i), []).append(i)
    return list(out.values())


def trees(objs):
    return {o.name: BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices],
                                         [list(p.vertices) for p in o.data.polygons]) for o in objs}


def touches(o, tree, limit=TOUCH):
    return any(tree.find_nearest(v.co, limit)[0] is not None for v in o.data.vertices)


def clusters(objs):
    """Groups of parts that hang together."""
    tr = trees(objs)
    box = {o.name: ([min(v.co[i] for v in o.data.vertices) - TOUCH for i in range(3)],
                    [max(v.co[i] for v in o.data.vertices) + TOUCH for i in range(3)]) for o in objs}
    par = {o.name: o.name for o in objs}

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a

    for i, a in enumerate(objs):
        for b in objs[i + 1:]:
            (alo, ahi), (blo, bhi) = box[a.name], box[b.name]
            if any(alo[k] > bhi[k] or blo[k] > ahi[k] for k in range(3)) or find(a.name) == find(b.name):
                continue
            if touches(a, tr[b.name]) or touches(b, tr[a.name]):
                par[find(a.name)] = find(b.name)
    out = {}
    for o in objs:
        out.setdefault(find(o.name), []).append(o)
    return list(out.values())


def frame(a, b):
    """Rigid frame along a->b with the up side kept up."""
    x = (b - a).normalized()
    z = (Vector((0, 0, 1)) - x * x.z).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = a
    return m


def lean_matrix():
    pivot = Vector((0.0, 0.0, HIP[1]))
    turn = (Matrix.Rotation(math.radians(LEAN_SIDE), 4, "Y")
            @ Matrix.Rotation(math.radians(LEAN_FORWARD), 4, "X"))
    return Matrix.Translation(pivot - Vector((0, 0, BODY_DROP))) @ turn @ Matrix.Translation(-pivot)


def pose_leg(leg, followers, lean):
    """Bends the knee, carries the hip with the leaning torso, then swings the whole leg until it stands."""
    knee_r, knee_z, bend, yaw = LEGS[leg.name]
    far = max((v.co for v in leg.data.vertices), key=lambda p: math.hypot(p.x, p.y))
    out = Vector((far.x, far.y, 0.0)).normalized()
    side = out.cross(Vector((0, 0, 1)))  # turning about this by +a drops the tip

    def about(point, degrees, axis):
        return Matrix.Translation(point) @ Matrix.Rotation(math.radians(degrees), 4, axis) @ Matrix.Translation(-point)

    drop_sign = 1.0 if (about(Vector(), 1.0, side) @ out).z < 0.0 else -1.0
    knee = out * knee_r + Vector((0, 0, knee_z))
    hip = out * HIP[0] + Vector((0, 0, HIP[1]))
    group = [leg] + followers
    for o in group:
        for piece in islands(o):
            c = sum((o.data.vertices[i].co for i in piece), Vector()) / len(piece)
            if c.dot(out) > knee_r - 2.0:
                m = about(knee, bend * drop_sign, side)
                for i in piece:
                    o.data.vertices[i].co = m @ o.data.vertices[i].co
    moved = lean @ hip - hip
    rest = [[v.co.copy() for v in o.data.vertices] for o in group]

    def place(pitch):
        m = Matrix.Translation(moved) @ about(hip, yaw, "Z") @ about(hip, pitch * drop_sign, side)
        for o, cos in zip(group, rest):
            for v, co in zip(o.data.vertices, cos):
                v.co = m @ co

    lo, hi = -45.0, 70.0
    for _ in range(30):
        mid = (lo + hi) / 2
        place(mid)
        if low([leg]) > -GROUND_SINK:
            lo = mid
        else:
            hi = mid
    place(lo)
    print("leg", leg.name, "swung", round(lo, 1), "lowest", round(low([leg]), 2))


def pose(parts):
    """Returns the parts of the standing body (torso and legs); the rest is the arm and the loose parts."""
    random.seed(2065)
    names = {o.name: o for o in parts}
    legs = [names[n] for n in LEGS]
    groups = clusters(parts)
    body = next(g for g in groups if names["Cylinder.102"] in g)
    loose = [g for g in groups if g is not body]
    arm = [o for g in loose if sum(centre(o).x for o in g) / len(g) > 33.0 for o in g if centre(o).z < 90.0]
    debris = [g for g in ([o for o in g if o not in arm] for g in loose) if g]
    print("body", len(body), "arm", len(arm), "loose clusters", len(debris))

    # What hangs on a leg moves with it.
    leg_trees = trees(legs)
    followers = {o.name: [] for o in legs}
    torso = []
    for o in body:
        if o in legs:
            continue
        c = centre(o)
        near = [leg for leg in legs if math.hypot(c.x, c.y) > 14.0 and touches(o, leg_trees[leg.name])]
        (followers[near[0].name] if near else torso).append(o)
    lean = lean_matrix()
    for o in torso:
        o.data.transform(lean)
    for leg in legs:
        pose_leg(leg, followers[leg.name], lean)

    for o in arm:
        a0, a1, b0, b1 = (Vector(p) for p in (ARM_INNER if centre(o).x < ARM_SPLIT_X else ARM_OUTER))
        o.data.transform(frame(b0, b1) @ frame(a0, a1).inverted())

    # Loose parts lie round the feet, tipped over and part sunk in the sand.
    for i, group in enumerate(sorted(debris, key=lambda g: -sum(len(o.data.polygons) for o in g))):
        angle = math.radians(-150.0 + (i * 137.5) % 300.0)  # keeps clear of the back
        reach = 24.0 + (i % 4) * 9.0
        spot = Vector((math.sin(angle) * reach * 1.15, -math.cos(angle) * reach, 0.0))
        pts = [v.co for o in group for v in o.data.vertices]
        c = sum(pts, Vector()) / len(pts)
        size = [max(p[k] for p in pts) - min(p[k] for p in pts) for k in range(3)]
        flat = Matrix.Identity(4)
        if size[2] > max(size[0], size[1]):
            flat = Matrix.Rotation(math.radians(78.0), 4, "Y")
        turn = (Matrix.Rotation(random.uniform(0, math.tau), 4, "Z")
                @ Matrix.Rotation(math.radians(random.uniform(-18, 18)), 4, "X") @ flat)
        for o in group:
            o.data.transform(Matrix.Translation(spot) @ turn @ Matrix.Translation(-c))
        height = max(v.co.z for o in group for v in o.data.vertices) - low(group)
        lift = -low(group) - height * 0.35
        for o in group:
            o.data.transform(Matrix.Translation((0, 0, lift)))

    settle(parts)
    yaw = Matrix.Rotation(math.radians(MODEL_YAW), 4, "Z")
    for o in parts:
        o.data.transform(yaw)
    return body


def settle(parts):
    """Nothing floats and nothing is lost underground: a group touching nothing grounded sinks to the sand."""
    for o in parts:
        if low([o]) < -7.0:
            o.data.transform(Matrix.Translation((0, 0, -4.0 - low([o]))))
    for group in clusters(parts):
        if low(group) > 0.0:
            print("settle", [o.name for o in group][:6], "from", round(low(group), 1))
            drop = -1.5 - low(group)
            for o in group:
                o.data.transform(Matrix.Translation((0, 0, drop)))


def make_cables(ground_to):
    """Thick black cables from the belly down to the sand and out towards the player (-y), in final units."""
    objs = []
    for n in range(CABLES):
        t = n / (CABLES - 1) * 2.0 - 1.0  # -1 .. 1 across the front
        path = [Vector((t * 7.0, -4.0, 24.0)), Vector((t * 15.0, -20.0, 10.0)), Vector((t * 24.0, -36.0, 1.2))]
        steps = 9
        for k in range(1, steps + 1):
            f = k / steps
            y = -36.0 - (ground_to - 36.0) * f
            x = t * (24.0 + 62.0 * f) + 7.0 * math.sin(f * 9.0 + n * 2.1) * f
            path.append(Vector((x, y, 1.2)))
        curve = bpy.data.curves.new("cable%d" % n, "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = CABLE_RADIUS * (1.0 if n % 2 == 0 else 0.75)
        curve.bevel_resolution = 1
        curve.resolution_u = 3
        curve.use_fill_caps = True
        spline = curve.splines.new("BEZIER")
        spline.bezier_points.add(len(path) - 1)
        for point, co in zip(spline.bezier_points, path):
            point.co = co
            point.handle_left_type = point.handle_right_type = "AUTO"
        o = bpy.data.objects.new("cable%d" % n, curve)
        bpy.context.scene.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.convert(target="MESH")
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
        objs.append(o)
    return objs


def main():
    addon_utils.disable("cycles")
    bpy.ops.import_scene.fbx(filepath=FBX)
    parts = robot_parts()
    keep = set(parts)
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o)
    print("robot parts", len(parts))
    bpy.ops.object.select_all(action="DESELECT")

    # world transform into the mesh, triangulate
    zones = {k: [] for k in MATS}
    for o in parts:
        zones[zone_of(o)].append(o)
        me = o.data
        me.transform(o.matrix_world)
        o.parent = None
        o.matrix_world.identity()
    for o in parts:
        bpy.context.view_layer.objects.active = o
        mod = o.modifiers.new("tri", "TRIANGULATE")
        bpy.ops.object.modifier_apply(modifier=mod.name)
    tris = [len(o.data.polygons) for o in parts]
    print("source tris", sum(tris))
    r = share_ratio(tris, TARGET_TRIS * 0.97)
    for o, t in zip(parts, tris):
        want = max(min(t, 24), t * r)
        if want < t:
            bpy.context.view_layer.objects.active = o
            mod = o.modifiers.new("dec", "DECIMATE")
            mod.ratio = max(want / t, 0.001)
            bpy.ops.object.modifier_apply(modifier=mod.name)

    # placed frame: ground contact at z=0, body axis at the origin, +X (the side with the arm) faces the viewer
    zmin = min(v.co.z for o in parts for v in o.data.vertices)
    zmax = max(v.co.z for o in parts for v in o.data.vertices)
    scale = 100.0 / (zmax - zmin)
    for o in parts:
        for v in o.data.vertices:
            p = v.co - Vector((BODY_X, BODY_Y, zmin))
            v.co = Vector((p.y, -p.x, p.z)) * scale  # rotate -90 deg about Z: +X -> -Y (towards the glb +Z)
    body = pose(parts)

    # the body, not the arm, sets the height
    scale = MODEL_HEIGHT_M / max(v.co.z for o in body for v in o.data.vertices)
    for o in parts:
        o.data.transform(Matrix.Scale(scale, 4))
    zones["cable"] = make_cables(170.0)

    # join per zone
    joined = []
    for zone, objs in zones.items():
        if not objs:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        j = bpy.context.view_layer.objects.active
        j.name = "wreck_" + zone
        j.data.name = "wreck_" + zone
        j.data.materials.clear()
        j.data.materials.append(make_mat(*MATS[zone]))
        j.data.update()
        j.data.validate(verbose=False)
        joined.append(j)
    body_v = [v.co for j in joined if j.name != "wreck_cable" for v in j.data.vertices]
    print("extent x", min(p.x for p in body_v), max(p.x for p in body_v),
          "y", min(p.y for p in body_v), max(p.y for p in body_v), "z", min(p.z for p in body_v), max(p.z for p in body_v))
    core = next(j for j in joined if j.name == "wreck_core")
    cc = sum((v.co for v in core.data.vertices), Vector()) / len(core.data.vertices)
    print("core centre (glb x, y, z)", cc.x, cc.z, -cc.y)
    bpy.ops.object.select_all(action="DESELECT")
    print("final tris", sum(len(j.data.polygons) for j in joined), "scale", scale)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)

    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True, export_yup=True,
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("exported", GLB)


if __name__ == "__main__":
    main()
