# Step 6, hair (Blender, optional): tube hair on bone chains (NEFER's rule for every character with hair).
#   1. guides: one centreline per lock from the character's layout file (hair.layout), sampled from a Bezier curve;
#   2. drape: a short verlet settle on the body, roots fixed, pulled back to the guide (drift <= hair.drape_max_m), so the
#      approved silhouette doesn't move;
#   3. clumps: each lock = 3-5 tapered 6-sided tube strands (parallel-transport frames, 1.4x root, +-4 % lumps fading
#      over the last third), fanned across the lock's petal width and GATHERED into one rounded tip from
#      hair.tip_gather_from. Ungathered tips splay apart ("electrocuted" tips in the first tube pass);
#   4. a per-clump inverted outline hull (<hair>_hull) for the Blender previews only - never exported; in game the
#      comic shader draws the outline;
#   5. bones: one 4-bone chain per lock along the draped guide (hair_NN_0..3), _0 rigid on the parent bone, smooth
#      weights between neighbours along the lock. Vertex colours: base with a root gradient (`Col`), root mask (`Root`).
# Run: blender -b <work>/<name>_controls.blend --python tools/rig/steps/hair.py -- <character.json>
# Out: <name>_hair.blend, hair_chains.json (chains for hair_bake.py and the Godot setup). Check: render it (render.py idle secondary) front, side, back, top.
import bpy, bmesh, math, json, os, sys
import numpy as np
from mathutils import Vector, Quaternion
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP

cfg = rigcfg.load(); HC = cfg['hair']
arm = MP.rig(cfg); body = MP.body(cfg); me = body.data
HEAD = cfg.part_ids(HC['head_parts'])
bm = bmesh.new(); bm.from_mesh(me); lay = bm.faces.layers.int['part']
bmb = bm.copy(); bvh_body = BVHTree.FromBMesh(bmb); bmb.free()
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] not in HEAD], context='FACES')
bvh_head = BVHTree.FromBMesh(bm); bm.free()
rng = np.random.default_rng(3)
HX = lambda h: tuple(int(h[k:k + 2], 16) / 255 for k in (1, 3, 5))
BASE, ROOT = HX(HC['colours']['base']), HX(HC['colours']['root'])
coll = bpy.context.scene.collection
# ---- layout
LOCKS = []; NS = {}


def surf(center, d, bvh):
    d = Vector(d).normalized(); hit = bvh.ray_cast(center + d * 0.6, -d)
    return (hit[0] if hit[0] else center + d * 0.12), d


def lock(rootdir, pts, W, sg, parent='head', center=None, bvh=None, cm=(0, -0.02, 1.60), role='crown'):
    LOCKS.append(dict(rootdir=rootdir, pts=pts, W=W, sg=sg, parent=parent, center=center or NS['C'], bvh=bvh or bvh_head,
                      cm=Vector(cm), role=role))


def swoop(U, Bk, L):
    """rise along U, sweep back along Bk, small upward flick at the tip."""
    U = Vector(U).normalized(); Bk = Vector(Bk).normalized()
    return [U * 0.0, U * 0.30 * L, U * 0.46 * L + Bk * 0.30 * L, U * 0.44 * L + Bk * 0.66 * L,
            U * 0.50 * L + Bk * 0.98 * L + Vector((0, 0, 0.04 * L))]


NS.update(lock=lock, swoop=swoop, Vector=Vector, bvh_body=bvh_body, bvh_head=bvh_head, cfg=cfg)
lp = cfg.local_path(HC['layout'])
exec(compile(open(lp, encoding='utf-8').read(), lp, 'exec'), NS)
print("locks", len(LOCKS))
# ---- 1. guides
G = []
for Lk in LOCKS:
    R, nrm = surf(Lk['center'], Lk['rootdir'], Lk['bvh'])
    P = [R - nrm * 0.06] + [R + nrm * (0.012 if k == 0 else 0.03) + o for k, o in enumerate(Lk['pts'])]
    cd = bpy.data.curves.new('g', 'CURVE'); cd.dimensions = '3D'; cd.resolution_u = 12
    sp = cd.splines.new('BEZIER'); sp.bezier_points.add(len(P) - 1)
    for bp, p in zip(sp.bezier_points, P): bp.co = p; bp.handle_left_type = bp.handle_right_type = 'AUTO'
    co = bpy.data.objects.new('g', cd); coll.objects.link(co)
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    cl = np.array([v.co[:] for v in co.evaluated_get(dg).to_mesh().vertices]); co.evaluated_get(dg).to_mesh_clear()
    bpy.data.objects.remove(co); bpy.data.curves.remove(cd)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(cl, axis=0), axis=1))]; s = np.linspace(0, d[-1], 25)
    G.append(np.stack([np.interp(s, d, cl[:, k]) for k in range(3)], 1))
# ---- 2. drape
DRIFT = HC.get('drape_max_m', 0.02)


def nearest_push(q, r):
    loc, nr, fi, dd = bvh_body.find_nearest(Vector(q))
    if loc is None: return q
    return np.array((loc + nr * r)[:]) if (Vector(q) - loc).dot(nr) < r else q


P = [g.copy() for g in G]; Pp = [g.copy() for g in G]
seglen = [np.linalg.norm(np.diff(g, axis=0), axis=1) for g in G]
grav = np.array([0, 0, -9.81]) * (1 / 60) ** 2
for it in range(60):
    for li in range(len(P)):
        S, g = P[li], G[li]
        v = (S - Pp[li]) * 0.85; Pp[li] = S.copy()
        S[3:] = S[3:] + v[3:] + grav + (g[3:] - S[3:]) * 0.25
        for _ in range(2):
            for k in range(3, len(S)):
                dd = S[k] - S[k - 1]; S[k] = S[k - 1] + dd / max(np.linalg.norm(dd), 1e-9) * seglen[li][k - 1]
            for k in range(3, len(S)): S[k] = nearest_push(S[k], 0.012)
            dv = S - g; dl = np.linalg.norm(dv, axis=1, keepdims=True)
            S[:] = np.where(dl > DRIFT, g + dv / np.maximum(dl, 1e-9) * DRIFT, S)
print("drape max drift per lock (cm)", [round(float(np.max(np.linalg.norm(P[i] - G[i], axis=1))) * 100, 1) for i in range(len(P))])
# ---- 3. clumps of tube strands
def noise1(s, seed, freq):
    r = np.random.default_rng(seed).random(512)
    x = s * freq; i = np.floor(x).astype(int); f = x - i; f = f * f * (3 - 2 * f)
    return r[i % 512] * (1 - f) + r[(i + 1) % 512] * f


NSTR = HC['strands_per_role']; SIDES, NR = HC.get('tube_sides', 6), HC.get('rings', 12)
TWIST = math.radians(HC.get('twist_deg', 20)); GATHER = HC.get('tip_gather_from', 0.70)
smooth = lambda x: x * x * (3 - 2 * x)
verts, faces, vt, vlock = [], [], [], []
LOCKSTR = {}
for n, Lk in enumerate(LOCKS):
    g = P[n]; d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(g, axis=0), axis=1))]; Ltot = d[-1]
    Cm = np.array(Lk['cm'][:]); W = Lk['W']; sg = Lk['sg']
    at = lambda t: np.array([np.interp(t * Ltot, d, g[:, k]) for k in range(3)])

    def frame(t):
        c = at(t); T = at(min(t + 0.02, 1)) - at(max(t - 0.02, 0)); T /= np.linalg.norm(T)
        Nn = c - Cm; Nn = Nn - T * (Nn @ T); Nn /= np.linalg.norm(Nn); Sd = np.cross(T, Nn)
        q = Quaternion(Vector(T), TWIST * sg * t)
        return c, T, np.array(q @ Vector(Sd)), np.array(q @ Vector(Nn))
    ns = NSTR.get(Lk['role'], 3)
    for j in range(ns):
        u = (j / (ns - 1) - 0.5) * 2 if ns > 1 else 0.0        # -1..1 across the lock's width
        lay_ = ((j % 2) - 0.5) * 0.9                             # alternate layers through the thickness
        tend = 1.0 - 0.03 * abs(u)                               # all end together
        cs = []
        for r_ in range(NR):
            t = tend * r_ / (NR - 1); c, T, Sd, Nn = frame(t)
            w = W * max(0.0, math.sin(math.pi * (0.14 + 0.86 * t))) ** 0.65; th = w / 2.6
            cv = 1.0 if t < GATHER else 1.0 - 0.85 * smooth((t - GATHER) / (1 - GATHER))   # gather the tips into one
            cs.append(c + (Sd * u * w * 0.62 + Nn * lay_ * th * 0.8) * cv)
        cs = np.array(cs); ds = np.r_[0, np.cumsum(np.linalg.norm(np.diff(cs, axis=0), axis=1))]; Ls = ds[-1]
        tt = np.linspace(0, tend, NR)
        wprof = np.array([W * max(0.0, math.sin(math.pi * (0.14 + 0.86 * t))) ** 0.65 for t in tt])
        r = np.maximum(wprof * 2 / ns * 0.62, 0.010)
        r *= 1 + 0.4 * (1 - np.clip(tt / 0.15, 0, 1))
        r *= 1 + 0.08 * (noise1(ds, 50 + 7 * n + j, 9.0) - 0.5) * np.clip((1 - tt) / 0.33, 0, 1)
        tip = np.clip((Ls - ds) / (0.30 * Ls), 0, 1); r *= 0.22 + 0.78 * np.sqrt(np.clip(tip, 0, 1) * (2 - tip))
        T = np.gradient(cs, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True)
        up = np.array([0, 0, 1.0]) if abs(T[0, 2]) < 0.9 else np.array([1.0, 0, 0])
        Nf = np.cross(T[0], up); Nf /= np.linalg.norm(Nf); rot0 = rng.uniform(0, 2 * np.pi)
        base = len(verts)
        for k in range(NR):
            if k: Nf = Nf - T[k] * (Nf @ T[k]); Nf /= np.linalg.norm(Nf)
            Bf = np.cross(T[k], Nf)
            for s_ in range(SIDES):
                a = rot0 + 2 * np.pi * s_ / SIDES
                verts.append(cs[k] + (Nf * math.cos(a) + Bf * math.sin(a) * 0.85) * r[k]); vt.append(tt[k]); vlock.append(n)
        for k in range(NR - 1):
            for s_ in range(SIDES):
                a0 = base + k * SIDES + s_; b0 = base + k * SIDES + (s_ + 1) % SIDES
                faces.append((a0, b0, b0 + SIDES, a0 + SIDES))
        tv = len(verts); verts.append(cs[-1] + T[-1] * r[-1] * 0.9); vt.append(tend); vlock.append(n)   # rounded cap
        last = base + (NR - 1) * SIDES
        for s_ in range(SIDES): faces.append((last + s_, last + (s_ + 1) % SIDES, tv))
        faces.append(tuple(base + s_ for s_ in reversed(range(SIDES))))
        LOCKSTR.setdefault(n, []).append((cs, r))
HNAME = HC.get('object', 'hair')
mh = bpy.data.meshes.new(HNAME); mh.from_pydata([tuple(v) for v in verts], [], faces); mh.update()
for f in mh.polygons: f.use_smooth = True
ca = mh.color_attributes.new('Col', 'BYTE_COLOR', 'POINT'); rm = mh.color_attributes.new('Root', 'BYTE_COLOR', 'POINT')
for v, t in enumerate(vt):
    f_ = max(0.0, min(1.0, 1 - t / 0.20)) ** 1.5
    ca.data[v].color = (*[ROOT[k] * f_ + BASE[k] * (1 - f_) for k in range(3)], 1.0); rm.data[v].color = (f_, f_, f_, 1)
mh.color_attributes.active_color = ca
hair = bpy.data.objects.new(HNAME, mh); coll.objects.link(hair)
print("HAIR strands", sum(len(x) for x in LOCKSTR.values()), "tris", MP.tris(mh))
# ---- 4. per-clump outline hull (preview only)
hv, hf, ht, hl = [], [], [], []
HS = 8
for n, Lk in enumerate(LOCKS):
    g = P[n]; d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(g, axis=0), axis=1))]; Ltot = d[-1]; Cm = np.array(Lk['cm'][:])
    ip = lambda t: np.array([np.interp(t * Ltot, d, g[:, q]) for q in range(3)])
    base = len(hv)
    for k in range(NR):
        t = k / (NR - 1); c = ip(t)
        T = ip(min(t + 0.02, 1)) - ip(max(t - 0.02, 0)); T /= np.linalg.norm(T)
        Nn = c - Cm; Nn = Nn - T * (Nn @ T); Nn /= np.linalg.norm(Nn); Sd = np.cross(T, Nn)
        pts = [(cs[k] - c) for cs, r in LOCKSTR[n]]; rs = [r[k] for cs, r in LOCKSTR[n]]
        xs = [p @ Sd for p in pts]; ys = [p @ Nn for p in pts]
        cx = (max(x + rr for x, rr in zip(xs, rs)) + min(x - rr for x, rr in zip(xs, rs))) / 2
        cy = (max(y + rr for y, rr in zip(ys, rs)) + min(y - rr for y, rr in zip(ys, rs))) / 2
        mg = 0.0055 * (1 - 0.55 * t)                    # rim 5.5 mm, thinner toward the tip
        a = max(abs(x - cx) + rr for x, rr in zip(xs, rs)) + mg; b = max(abs(y - cy) + rr for y, rr in zip(ys, rs)) + mg
        cc = c + Sd * cx + Nn * cy
        for q in range(HS):
            an = 2 * np.pi * q / HS
            hv.append(cc + Sd * math.cos(an) * a + Nn * math.sin(an) * b); ht.append(t); hl.append(n)
    for k in range(NR - 1):
        for q in range(HS):
            a0 = base + k * HS + q; b0 = base + k * HS + (q + 1) % HS
            hf.append((a0 + HS, b0 + HS, b0, a0))
    tv = len(hv); last = base + (NR - 1) * HS
    lastc = np.mean(hv[last:last + HS], axis=0); T_ = lastc - np.mean(hv[last - HS:last], axis=0); T_ /= np.linalg.norm(T_)
    hv.append(lastc + T_ * 0.02); ht.append(1.0); hl.append(n)
    for q in range(HS): hf.append((tv, last + (q + 1) % HS, last + q))
hm = bpy.data.meshes.new(HNAME + '_hull'); hm.from_pydata([tuple(v) for v in hv], [], hf); hm.update()
_b = bmesh.new(); _b.from_mesh(hm); bmesh.ops.recalc_face_normals(_b, faces=_b.faces)   # outward first ...
bmesh.ops.reverse_faces(_b, faces=_b.faces); _b.to_mesh(hm); _b.free()                  # ... then inverted: an outline hull
for f in hm.polygons: f.use_smooth = True
hull = bpy.data.objects.new(HNAME + '_hull', hm); coll.objects.link(hull)
# ---- 5. bone chains + weights
JT = HC.get('chain_joints', [0.0, 0.16, 0.42, 0.70, 1.0]); NB = len(JT) - 1
info = []
bpy.context.view_layer.objects.active = arm
for o in bpy.data.objects: o.select_set(o == arm)
bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for n, Lk in enumerate(LOCKS):
    g = P[n]; d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(g, axis=0), axis=1))]
    J = [Vector([np.interp(t * d[-1], d, g[:, k]) for k in range(3)]) for t in JT]
    prev = eb[Lk['parent']]
    for b in range(NB):
        bn = eb.new(f'hair_{n:02d}_{b}'); bn.head = J[b]; bn.tail = J[b + 1]; bn.parent = prev; bn.use_connect = b > 0
        bn.align_roll(Vector((0, 0, 1)) if abs((bn.tail - bn.head).normalized().z) < 0.9 else Vector((0, -1, 0)))
        prev = bn
    info.append(dict(n=n, joints=[list(j) for j in J], parent=Lk['parent'], role=Lk['role'], length=float(d[-1])))
bpy.ops.object.mode_set(mode='OBJECT')
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
cen = [(JT[b] + JT[b + 1]) / 2 for b in range(NB)]


def chain_weights(t):
    w = [0.0] * NB
    if t <= JT[1] - 0.03: w[0] = 1
    elif t <= cen[1]:
        a = (t - (JT[1] - 0.03)) / (cen[1] - (JT[1] - 0.03)); w[0], w[1] = 1 - a, a
    elif t >= cen[-1]: w[-1] = 1
    else:
        for b in range(1, NB - 1):
            if cen[b] <= t <= cen[b + 1]:
                a = (t - cen[b]) / (cen[b + 1] - cen[b]); w[b], w[b + 1] = 1 - a, a
    return w


for obj, tl, ll in ((hair, vt, vlock), (hull, ht, hl)):
    for n in range(len(LOCKS)):
        for b in range(NB): obj.vertex_groups.new(name=f'hair_{n:02d}_{b}')
    for v, (t, n) in enumerate(zip(tl, ll)):
        for b, w in enumerate(chain_weights(t)):
            if w > 0: obj.vertex_groups[f'hair_{n:02d}_{b}'].add([v], min(1.0, w), 'REPLACE')
    obj.parent = arm; obj.modifiers.new('Armature', 'ARMATURE').object = arm
json.dump(dict(chains=info), open(cfg.work('hair_chains.json'), 'w'), indent=1)
MP.save(cfg, 'hair')
