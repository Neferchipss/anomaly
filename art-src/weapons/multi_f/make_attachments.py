"""Builds the attachments of #2028 into multi_f.blend and re-exports multi_f.glb.

Adds `rifle_magazine` (curved, top fed), `volley_block` (2x2 short barrels) and `volley_magazine`
(wide). All use the gun's one material: each face is mapped onto a flat patch of its albedo,
picked from an existing part of the wanted colour. Gun forward is +Y, up is +Z.
Run: node scripts/agent-tools.mjs blender (with .swarm/blender.json pointing here).
"""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector

NEW = ('rifle_magazine', 'volley_block', 'volley_magazine')
for n in NEW:
    if n in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects[n], do_unlink=True)

mat = bpy.data.materials['mat_multi_f']
img = next(n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image.name.startswith('multi_f_albedo'))
W, H = img.size
pix = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)


def patch(uv):
    x, y = int(uv[0] % 1.0 * W), int(uv[1] % 1.0 * H)
    return pix[max(y - 3, 0):y + 4, max(x - 3, 0):x + 4, :3]


def pick(source, want):
    """UV of a face of `source` whose texels are flat and closest to colour `want` (sRGB)."""
    me = bpy.data.objects[source].data
    uvs = me.uv_layers.active.data
    best, best_score = None, 1e9
    for p in me.polygons:
        if p.area < 2e-5:
            continue
        uv = sum((uvs[i].uv for i in p.loop_indices), Vector((0, 0))) / p.loop_total
        t = patch(uv)
        if t.size == 0:
            continue
        score = float(np.linalg.norm(t.mean(axis=(0, 1)) - np.array(want))) + float(t.std(axis=(0, 1)).sum()) * 2.0
        if score < best_score:
            best, best_score = uv.copy(), score
    print('COLOUR', source, want, '->', [round(float(v), 2) for v in patch(best).mean(axis=(0, 1))])
    return best


RED = pick('forend', (0.80, 0.22, 0.12))
CREAM = pick('barrel', (0.85, 0.77, 0.60))
OLIVE = pick('body', (0.45, 0.40, 0.29))
DARK = pick('magazine', (0.28, 0.25, 0.18))


class Part:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new('UVMap')

    def paint(self, faces, colour, smooth=False):
        for f in faces:
            f.smooth = smooth
            for i, loop in enumerate(f.loops):
                a = i * math.tau / len(f.loops)
                loop[self.uv].uv = colour + Vector((math.cos(a), math.sin(a))) * 0.0015

    def hull(self, corners, colour, bevel=0.0025):
        """A closed box from 8 corners (bottom ring then top ring), edges bevelled."""
        tmp = bmesh.new()
        v = [tmp.verts.new(c) for c in corners]
        for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            tmp.faces.new([v[i] for i in q])
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        if bevel > 0:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=1, affect='EDGES', profile=0.5)
        out = {a: self.bm.verts.new(a.co) for a in tmp.verts}
        self.paint([self.bm.faces.new([out[a] for a in f.verts]) for f in tmp.faces], colour)
        tmp.free()

    def box(self, x0, x1, y0, y1, z0, z1, colour, bevel=0.0025):
        self.hull([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], colour, bevel)

    def tube(self, x, z, y0, y1, outer, inner, colour, bore, sides=14):
        """A barrel along +Y with a visible bore."""
        ring = lambda y, r: [self.bm.verts.new((x + r * math.cos(i * math.tau / sides), y,
                                                z + r * math.sin(i * math.tau / sides))) for i in range(sides)]
        a, b, c, d = ring(y0, outer), ring(y1, outer), ring(y1, inner), ring(y1 - 0.035, inner)
        strip = lambda p, q: [self.bm.faces.new((p[i], p[(i + 1) % sides], q[(i + 1) % sides], q[i])) for i in range(sides)]
        side, lip, hole = strip(b, a), strip(c, b), strip(d, c)
        back = [self.bm.faces.new(d)]
        self.paint(side, colour, True)
        self.paint(lip, colour)
        self.paint(hole + back, bore)

    def finish(self, name):
        bmesh.ops.recalc_face_normals(self.bm, faces=[f for f in self.bm.faces])
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = bpy.data.objects['multi_f']
        me.calc_loop_triangles()
        print('PART', name, 'tris', len(me.loop_triangles))


# --- curved top-fed rifle magazine: stands on the upper receiver, curves towards the muzzle
mag = Part()
R, SWEEP, STEPS = 0.17, math.radians(52), 7


def arc(a, ahead, half_x):
    """Corners across the magazine at arc angle `a`: centre line point +/- half depth and width."""
    cy, cz = 0.315 + R * (1 - math.cos(a)), 0.158 + R * math.sin(a)
    n = Vector((0, math.cos(a), -math.sin(a)))
    c = Vector((0, cy, cz))
    lo, hi = c - n * ahead, c + n * ahead
    return lo, hi, half_x


def segment(a0, a1, depth, half_x, colour, bevel=0.0018):
    l0, h0, _ = arc(a0, depth, half_x)
    l1, h1, _ = arc(a1, depth, half_x)
    X = Vector((half_x, 0, 0))
    mag.hull([l0 - X, l0 + X, h0 + X, h0 - X, l1 - X, l1 + X, h1 + X, h1 - X], colour, bevel)


for i in range(STEPS):
    segment(SWEEP * i / STEPS, SWEEP * (i + 1) / STEPS, 0.026, 0.0125, OLIVE)
for i in (2, 4, 6):  # ribs
    a = SWEEP * i / STEPS
    segment(a - 0.03, a + 0.03, 0.029, 0.0150, DARK, 0.001)
segment(SWEEP - 0.01, SWEEP + 0.075, 0.029, 0.0155, CREAM)
# the red clamp that grips the receiver
mag.box(-0.026, 0.026, 0.278, 0.352, 0.140, 0.168, RED, 0.004)
mag.box(-0.030, 0.030, 0.292, 0.306, 0.128, 0.174, DARK, 0.002)
mag.box(-0.030, 0.030, 0.326, 0.340, 0.128, 0.174, DARK, 0.002)
mag.finish('rifle_magazine')

# --- volley block: a red clamp housing with four short barrels
vb = Part()
vb.hull([(-0.040, 0.395, 0.030), (0.040, 0.395, 0.030), (0.040, 0.495, 0.040), (-0.040, 0.495, 0.040),
         (-0.040, 0.395, 0.140), (0.040, 0.395, 0.140), (0.040, 0.495, 0.126), (-0.040, 0.495, 0.126)], RED, 0.008)
vb.box(-0.020, 0.020, 0.388, 0.470, 0.136, 0.152, CREAM, 0.004)  # top cap
vb.box(-0.030, 0.030, 0.400, 0.490, 0.018, 0.036, OLIVE, 0.003)  # belly rail
for s in (-1, 1):
    for k in range(3):  # the gun's chevron ridges on both flanks
        y = 0.405 + 0.028 * k
        for z0, z1, lean in ((0.052, 0.085, 0.014), (0.085, 0.118, -0.014)):
            x0, x1 = sorted((s * 0.038, s * 0.045))
            vb.hull([(x0, y, z0), (x1, y, z0), (x1, y + 0.011, z0), (x0, y + 0.011, z0),
                     (x0, y + lean, z1), (x1, y + lean, z1), (x1, y + lean + 0.011, z1), (x0, y + lean + 0.011, z1)], DARK, 0.001)
for x in (-0.0235, 0.0235):
    for z in (0.0575, 0.1045):
        vb.tube(x, z, 0.485, 0.600, 0.0215, 0.0135, CREAM, DARK)
        vb.tube(x, z, 0.492, 0.512, 0.0235, 0.0214, OLIVE, DARK)  # collar
vb.finish('volley_block')

# --- wide magazine under the magwell: three fat cells
vm = Part()
for k in range(3):
    y = 0.333 + 0.0245 * k
    vm.box(-0.029, 0.029, y, y + 0.022, -0.098, 0.008, OLIVE if k != 1 else DARK, 0.004)
vm.box(-0.033, 0.033, 0.329, 0.410, -0.112, -0.096, DARK, 0.004)  # floor plate
vm.box(-0.032, 0.032, 0.328, 0.411, -0.006, 0.016, RED, 0.003)  # clamp band
vm.finish('volley_magazine')

root = os.path.abspath(os.path.join(os.path.dirname(bpy.data.filepath), '..', '..', '..'))
bpy.ops.wm.save_mainfile()
bpy.ops.export_scene.gltf(filepath=os.path.join(root, 'game', 'art', 'weapons', 'multi_f.glb'),
                          export_format='GLB', export_apply=True, export_yup=True)
print('DONE')
