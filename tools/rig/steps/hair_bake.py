# Step 8, hair_bake (Blender): bakes the hair physics into each action for the PREVIEW (the baked GLB and the clips).
# The game runs the physics live (SpringBoneSimulator3D or godot/hair_chains.gd), so the runtime GLB drops these keys.
# Model: a Python port of the chain model in NEFER's engine (crates/sandbox/src/hair.rs). Per chain a point per joint
# plus the tip. Each point springs to its goal (hair_physics.root_hz at the root .. tip_hz at the tip, damping zeta),
# then `passes` x (lengths root->tip, a swing cap per segment, collisions: the anchor's skin plane, capsules, spheres).
# Velocity = the step without the collision pushes, nothing left heading into a collider, capped at max_speed.
# Footfalls jolt the points down. No extra gravity: the authored shape already hangs.
# Goals ride the skin: points within ride_dist of the body (not the head) are anchored to a 3-vertex skin frame, so
# nape hair follows a hunched back. A point is never pushed further out than its rest shape already sits.
# Loops: idle/run are simulated for sim_loops cycles and the last is kept (seamless); one-shots settle first.
# Run: blender -b <work>/<name>_actions.blend --python tools/rig/steps/hair_bake.py -- <character.json>
# Out: <name>_hair_baked.blend, hair_tuning.json. Prints the worst penetration (negative = inside a clearance).
import bpy, sys, math, json, os
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.kdtree import KDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP, anim_lib as A

cfg = rigcfg.load(); HP = cfg['hair_physics']
ROOT_HZ, TIP_HZ, ZETA = HP['root_hz'], HP['tip_hz'], HP['zeta']
MAX_SPEED, PASSES, SUB = HP['max_speed'], HP['passes'], HP['substeps']
H = 1.0 / (30 * SUB)
LOCK_R = HP['lock_radius']                 # clump half-thickness
PLANE_REACH, PLANE_DEPTH = 0.14, 0.08
RIDE_DIST = HP.get('ride_dist', 0.10)
MAXA = np.radians(HP['swing_cap_deg'])     # swing cap per segment vs its goal direction (a safety rail)
RIDE_MAX = HP.get('ride_max', {'head': 0.45, 'neck': 1.0})
KICK = HP['kick']                          # m/s per footfall
arm = MP.rig(cfg); body = MP.body(cfg); sc = bpy.context.scene
A.init(arm.name)
CH = json.load(open(cfg.work('hair_chains.json')))['chains']; C = len(CH); NJ = len(CH[0]['joints'])
NB = NJ - 1
bones = [[f"hair_{c['n']:02d}_{b}" for b in range(NB)] for c in CH]
PAR = [c['parent'] for c in CH]
REST = np.array([[c['joints'][k] for k in range(NJ)] for c in CH])
LEN = np.linalg.norm(np.diff(REST, axis=1), axis=2)
F = np.linspace(0, 1, NJ)
W = 2 * np.pi * (ROOT_HZ + (TIP_HZ - ROOT_HZ) * F)
def bone_rest(n): return arm.data.bones[n].matrix_local
def posed(n): return arm.matrix_world @ arm.pose.bones[n].matrix
# ---- head/neck-carried rest places
REST_LOCAL = [[bone_rest(PAR[c]).inverted() @ Vector(REST[c, k]) for k in range(NJ)] for c in range(C)]
# ---- skin anchors (nearest body vertex, head excluded), a 3-vertex frame per anchor
me = body.data
pa = me.attributes['part'].data
vpart = np.zeros(len(me.vertices), int)
for p in me.polygons:
    for v in p.vertices: vpart[v] = pa[p.index].value
HEAD = cfg.part_ids(cfg.sub('hair.head_parts', []))
VR = np.array([v.co[:] for v in me.vertices])
kd = KDTree(len(VR)); ok = []
for i, v in enumerate(VR):
    if vpart[i] not in HEAD: kd.insert(v, i)
kd.balance()
anchor = {}                    # (c,k) -> (i0,i1,i2, local offset, rest height, normal sign, ride)
def vframe(P0, P1, P2):
    e1 = (P1 - P0); e1 /= np.linalg.norm(e1); n = np.cross(e1, P2 - P0); n /= np.linalg.norm(n); e2 = np.cross(n, e1)
    return np.stack([e1, e2, n], 1)       # columns
for c in range(C):
    for k in range(1, NJ):
        q = REST[c, k]
        co, i0, d = kd.find(Vector(q))
        if d > RIDE_DIST: continue
        near = kd.find_n(Vector(q), 8)
        i1 = next(j for _, j, _ in near if j != i0 and np.linalg.norm(VR[j] - VR[i0]) > 0.004)
        i2 = next(j for _, j, _ in near if j not in (i0, i1) and np.linalg.norm(np.cross(VR[i1] - VR[i0], VR[j] - VR[i0])) > 1e-5)
        Mr = vframe(VR[i0], VR[i1], VR[i2]); loc = Mr.T @ (q - VR[i0])
        sgn = 1.0 if loc[2] >= 0 else -1.0
        ride = (1 - d / RIDE_DIST) * F[k] * RIDE_MAX[PAR[c]]
        anchor[(c, k)] = (i0, i1, i2, loc, abs(loc[2]), sgn, ride)
print("anchored points", len(anchor), "of", C * (NJ - 1))
AIDX = sorted({i for a in anchor.values() for i in a[:3]})
# ---- colliders (rest world, carried by a bone): spheres and capsules
def bh(n): return arm.data.bones[n].head_local[:]
def bt(n): return arm.data.bones[n].tail_local[:]
SPH = [(b, tuple(p), r) for b, p, r in HP['spheres']]
CAP = [(b, bh(b) if a == 'bone' else tuple(a), bt(b) if e == 'bone' else tuple(e), r) for b, a, e, r in HP['capsules']]
SPH_L = [(b, bone_rest(b).inverted() @ Vector(p), r) for b, p, r in SPH]
CAP_L = [(b, bone_rest(b).inverted() @ Vector(a), bone_rest(b).inverted() @ Vector(e), r) for b, a, e, r in CAP]
def colliders():
    S = []; K = []
    for b, p, r in SPH_L: S.append((np.array((posed(b) @ p)[:]), r))
    for b, a, e, r in CAP_L: K.append((np.array((posed(b) @ a)[:]), np.array((posed(b) @ e)[:]), r))
    return S, K
# rest clearance per point/collider: never push further than the rest shape already sits
def closest_cap(q, a, e):
    d = e - a; t = np.clip(((q - a) @ d) / max(d @ d, 1e-12), 0, 1); return a + d * t
S0, K0 = colliders() if False else ([(np.array(p[:]) if False else np.array((bone_rest(b) @ pl)[:]), r) for b, pl, r in SPH_L],
                                    [(np.array((bone_rest(b) @ a)[:]), np.array((bone_rest(b) @ e)[:]), r) for b, a, e, r in CAP_L])
def rest_clear():
    out = np.zeros((C, NJ, len(S0) + len(K0)))
    for c in range(C):
        for k in range(NJ):
            q = REST[c, k]
            for j, (cs, r) in enumerate(S0): out[c, k, j] = min(r + LOCK_R, np.linalg.norm(q - cs) - 0.003)
            for j, (a, e, r) in enumerate(K0): out[c, k, len(S0) + j] = min(r + LOCK_R, np.linalg.norm(q - closest_cap(q, a, e)) - 0.003)
    return out
RC = rest_clear()
# ---- state
X = REST.copy(); Vv = np.zeros_like(X)
def goals(Hm, VP):
    G = np.zeros((C, NJ, 3))
    for c in range(C):
        M = Hm[PAR[c]]
        for k in range(NJ):
            g = np.array((M @ REST_LOCAL[c][k])[:])
            a = anchor.get((c, k))
            if a:
                i0, i1, i2, loc, h0, sgn, ride = a
                Mp = vframe(VP[i0], VP[i1], VP[i2]); ga = VP[i0] + Mp @ loc
                g = g * (1 - ride) + ga * ride
            G[c, k] = g
    return G
def push(q, c, k, S, K, VP):
    q2 = q.copy()
    a = anchor.get((c, k))
    if a:                                         # the anchor's skin plane
        i0, i1, i2, loc, h0, sgn, ride = a
        Mp = vframe(VP[i0], VP[i1], VP[i2]); nrm = Mp[:, 2] * sgn
        e = q2 - VP[i0]; hh = e @ nrm; floor = min(h0 - 0.003, LOCK_R)
        if hh < floor and hh > -PLANE_DEPTH and np.linalg.norm(e - nrm * hh) < PLANE_REACH: q2 = q2 + nrm * (floor - hh)
    for j, (a_, e_, r) in enumerate(K):
        cc = closest_cap(q2, a_, e_); e = q2 - cc; el = np.linalg.norm(e); rr = RC[c, k, len(S) + j]
        if 1e-6 < el < rr: q2 = cc + e * (rr / el)
    for j, (cs, r) in enumerate(S):
        e = q2 - cs; el = np.linalg.norm(e); rr = RC[c, k, j]
        if 1e-6 < el < rr: q2 = cs + e * (rr / el)
    return q2 - q
def frame_data():
    Hm = {b: posed(b) for b in set(PAR)}
    dg = bpy.context.evaluated_depsgraph_get(); em = body.evaluated_get(dg).to_mesh()
    co = np.empty(len(em.vertices) * 3); em.vertices.foreach_get('co', co); body.evaluated_get(dg).to_mesh_clear()
    VP = (np.array(body.matrix_world) @ np.c_[co.reshape(-1, 3), np.ones(len(co) // 3)].T).T[:, :3]
    return Hm, VP
def step_frame(G0, G1, S, K, VP, moved, kick):
    global X, Vv
    X -= moved                                      # the figure travelled: points stay where they were
    if kick:
        Vv[:, 1:, 2] -= kick * (0.3 + 0.7 * F[1:])
    for s in range(1, SUB + 1):
        a = s / SUB; G = G0 * (1 - a) + G1 * a
        X[:, 0] = G[:, 0]
        prev = X.copy(); pushed = np.zeros_like(X)
        acc = (W[None, 1:, None] ** 2) * (G[:, 1:] - X[:, 1:]) - 2 * ZETA * W[None, 1:, None] * Vv[:, 1:]
        Vv[:, 1:] += acc * H; X[:, 1:] += Vv[:, 1:] * H
        for _ in range(PASSES):
            for k in range(1, NJ):
                d = X[:, k] - X[:, k - 1]; l = np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
                X[:, k] = X[:, k - 1] + d * (LEN[:, k - 1:k] / l)
            for k in range(1, NJ):                       # swing cap: rotate the segment back toward its goal direction
                d = X[:, k] - X[:, k - 1]; g = G[:, k] - G[:, k - 1]
                dn = d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9); gn = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
                ang = np.arccos(np.clip(np.sum(dn * gn, 1), -1, 1))
                for c in np.nonzero(ang > MAXA[k])[0]:
                    ax = np.cross(gn[c], dn[c]); al = np.linalg.norm(ax)
                    if al < 1e-6: continue
                    ax /= al; th = MAXA[k]
                    nd = gn[c] * np.cos(th) + np.cross(ax, gn[c]) * np.sin(th)
                    q = X[c, k - 1] + nd * LEN[c, k - 1]; pushed[c, k] += q - X[c, k]; X[c, k] = q
            for c in range(C):
                for k in range(1, NJ):
                    mid = (X[c, k - 1] + X[c, k]) * 0.5
                    dm = push(mid, c, k, S, K, VP) if False else 0
                    dp = push(X[c, k], c, k, S, K, VP)
                    X[c, k] += dp; pushed[c, k] += dp
        v = (X - prev - pushed) / H
        nrm = pushed / np.maximum(np.linalg.norm(pushed, axis=2, keepdims=True), 1e-9)
        into = np.sum(v * nrm, axis=2, keepdims=True)
        v = np.where((into < 0) & (np.linalg.norm(pushed, axis=2, keepdims=True) > 1e-9), v - nrm * into, v)
        sp = np.linalg.norm(v, axis=2, keepdims=True); v = np.where(sp > MAX_SPEED, v * (MAX_SPEED / np.maximum(sp, 1e-9)), v)
        Vv[:, 1:] = v[:, 1:]
# ---- bones from points (root first), computed without depsgraph updates
BR = {n: arm.data.bones[n].matrix_local.copy() for ch in bones for n in ch}
def chain_quats(Hm):
    out = {}
    for c in range(C):
        Mpar = Hm[PAR[c]]; par_rest = arm.data.bones[PAR[c]].matrix_local
        for b in range(NB):
            n = bones[c][b]
            M0 = Mpar @ par_rest.inverted() @ BR[n]
            y0 = M0.to_3x3().col[1].normalized()
            d = Vector(X[c, b + 1] - X[c, b]).normalized()
            q = y0.rotation_difference(d)
            R0 = M0.to_quaternion()
            basis = R0.inverted() @ q @ R0
            out[n] = basis
            Mw = M0 @ basis.to_matrix().to_4x4()
            Mpar = Mw; par_rest = BR[n]
    return out
PEN = [1.0]
def simulate(frames, moved_fn=lambda f: np.zeros(3), kick_frames=()):
    global X, Vv
    sc.frame_set(int(frames[0])); Hm, VP = frame_data()
    X = goals(Hm, VP); Vv = np.zeros_like(X)
    Gp = X.copy(); rec = []
    for i, f in enumerate(frames):
        sc.frame_set(int(f)); Hm, VP = frame_data(); S, K = colliders()
        G = goals(Hm, VP)
        step_frame(Gp, G, S, K, VP, moved_fn(f), KICK if (i > 0 and int(f) in kick_frames and frames[i - 1] != f) else 0.0)
        Gp = G
        rec.append(chain_quats(Hm))
        for j, (cs, r) in enumerate(S):
            dd = np.linalg.norm(X - cs, axis=2) - RC[:, :, j]; PEN[0] = min(PEN[0], dd[:, 1:].min())
        for j, (a_, e_, r) in enumerate(K):
            for c in range(C):
                for k in range(1, NJ):
                    PEN[0] = min(PEN[0], np.linalg.norm(X[c, k] - closest_cap(X[c, k], a_, e_)) - RC[c, k, len(S) + j])
    return rec
def bake(act, frames_out, rec, cyclic):
    a = bpy.data.actions[act]; arm.animation_data.action = a
    if arm.animation_data.action_slot is None and len(a.slots): arm.animation_data.action_slot = a.slots[0]
    for f, q in zip(frames_out, rec):
        for n, qq in q.items():
            pb = arm.pose.bones[n]; pb.rotation_quaternion = qq; pb.keyframe_insert('rotation_quaternion', frame=f, group=n)
    hf = [fc for fc in A.fcurves(a) if 'hair_' in fc.data_path]
    for fc in hf:
        for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
        if cyclic and not len(fc.modifiers): fc.modifiers.new('CYCLES')
    A.fix_quat_continuity(a)
    print("BAKED", act, len(frames_out), "frames", len(hf), "hair fcurves")
def use(act):
    a = bpy.data.actions[act]; arm.animation_data.action = a
    if arm.animation_data.action_slot is None and len(a.slots): arm.animation_data.action_slot = a.slots[0]
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
for a in cfg.sub('actions.list', []):
    name, L = a['name'], a['frames']
    use(name)
    if a.get('loop'):
        n = a.get('sim_loops', 3)
        spd = arm.get('run_speed_mps', a.get('travel_mps', 0.0)) / 30
        rec = simulate([f % L for f in range(n * L + 1)], lambda f: np.array((0, spd, 0)), kick_frames=tuple(a.get('footfalls', ())))
        bake(name, list(range(L + 1)), rec[(n - 1) * L:], True)
    else:
        s = a.get('settle_frames', 45)
        rec = simulate([0] * s + list(range(L + 1))); bake(name, list(range(L + 1)), rec[s:], False)
print('PENETRATION worst (m, negative = inside the clearance)', round(PEN[0], 4))
use(cfg.sub('actions.list')[0]['name'])
json.dump(dict(ROOT_HZ=ROOT_HZ, TIP_HZ=TIP_HZ, ZETA=ZETA, MAX_SPEED=MAX_SPEED, PASSES=PASSES, SUB=SUB, LOCK_R=LOCK_R, KICK=KICK,
               SPHERES=[(b, list(p), r) for b, p, r in SPH], CAPSULES=[(b, list(a), list(e), r) for b, a, e, r in CAP]),
          open(cfg.work('hair_tuning.json'), 'w'), indent=1)
MP.save(cfg, 'hair_baked')
