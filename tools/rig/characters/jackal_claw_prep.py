# Jackal Claw prep hook (run by steps/decimate.py with `cfg` and `ob` in scope): the held-claw grip.
# NEFER's rule: a held weapon grips its handle. Each open sculpted hand is curled into a fist around the gauntlet's
# grey handle peg; the claw prop (gauntlet, head, blades, peg) and the piston cylinder unit move rigidly so the peg
# sits across the palm and the gauntlet lies along the forearm (tonfa / katar). Writes landmarks.json for
# bone_cleanup.py (wrist, hand tail, piston sockets). Values are the Jackal's, measured on the 1.75 m mesh.
import bmesh, json, math
import numpy as np
from mathutils import Vector, Matrix

G = cfg['grip']
P = lambda key: cfg.part_ids(G[key])
CLAW, CYL, RODS = P('claw_parts'), P('cylinder_parts'), P('rod_parts')
PEG, GAUNT, HAND = P('peg_part'), P('gauntlet_part'), P('hand_part')
BLADES, BLOCKS = P('blade_parts'), P('block_parts')
GSIDE = G.get('peg_side', 1.0)
me = ob.data
bm = bmesh.new(); bm.from_mesh(me)
lay = bm.faces.layers.int['part']
bm.verts.ensure_lookup_table()
vpart = {}
for f in bm.faces:
    for v in f.verts: vpart[v.index] = f[lay]
def pv(parts, sg): return [v for v in bm.verts if vpart.get(v.index) in parts and v.co.x * sg > 0]
def cen(vs): return sum((v.co for v in vs), Vector()) / len(vs)
LM = {}
for sd, sg in (('L', -1), ('R', 1)):
    M = lambda v: Vector((v[0] * sg, v[1], v[2]))
    W = M(G['wrist_R']); tip = M(G['hand_tip_R'])           # measured on the right hand, mirrored for the left
    D = (tip - W).normalized()
    N = (Vector((-sg, 0, 0)) - D * Vector((-sg, 0, 0)).dot(D)).normalized()   # palm faces the body
    B = D.cross(N).normalized() * sg                                          # across the palm (mirror-consistent)
    # ---- the peg: principal axis, attached end (near the gauntlet) -> free end, radius
    peg = pv(PEG, sg); X = np.array([list(v.co) for v in peg]); c = X.mean(0)
    w_, V = np.linalg.eigh(np.cov((X - c).T)); ax = Vector(V[:, -1]); cpeg = Vector(c)
    proj = [(v.co - cpeg).dot(ax) for v in peg]
    e0, e1 = cpeg + ax * min(proj), cpeg + ax * max(proj)
    gcen = cen(pv(GAUNT, sg))
    if (e0 - gcen).length > (e1 - gcen).length: e0, e1 = e1, e0
    pax = (e1 - e0).normalized()
    rpeg = float(np.median(np.linalg.norm((X - c) - np.outer((X - c) @ np.array(ax), np.array(ax)), axis=1)))
    grip = e0.lerp(e1, 0.62)
    # ---- fist around a bar of radius rpeg at C (a scripted bend about the knuckle line)
    K = W + D * 0.062; Rb = rpeg + 0.013; C = K + N * Rb
    hand = [v for v in pv(HAND, sg) if (v.co - W).length < 0.24 and (v.co - W).dot(D) > -0.02]
    ts = 1.0 if B.y > 0 else -1.0                     # thumb side (thumb points forward in the A-pose)
    for v in hand:
        rel = v.co - K; u = rel.dot(D); lat0 = rel.dot(B) * ts
        if lat0 > 0.03 and u > -0.04:                 # splayed thumb/index: curl it further, as if longer
            u = u + 0.8 * (lat0 - 0.03); rel = rel - B * ts * 0.6 * (lat0 - 0.03)
        if u <= 0: continue
        w = rel.dot(N); lat = rel.dot(B)
        th = min(max(u, 0) / Rb, 4.2); r = max(Rb - w, 0.006)
        v.co = C + (-N * math.cos(th) + D * math.sin(th)) * r + B * lat
    # ---- the claw set moves rigidly: peg axis across the palm, gauntlet axis as close to the hand direction as it gets
    g = pv(GAUNT, sg); top = max(g, key=lambda v: v.co.z).co.z
    gtop = cen([v for v in g if v.co.z > top - 0.06])
    tips = cen(sorted(pv(BLADES, sg), key=lambda v: v.co.z)[:10])
    A = (tips - gtop).normalized()
    P2 = (pax - A * pax.dot(A)).normalized()
    S = Matrix((A, P2, A.cross(P2))).transposed()
    Bt = B * GSIDE; Dt = (D - Bt * D.dot(Bt)).normalized()
    Tg = Matrix((Dt, Bt, Dt.cross(Bt))).transposed()
    T = Matrix.Translation(C) @ (Tg @ S.transposed()).to_4x4() @ Matrix.Translation(-grip)
    rods = pv(RODS, sg); rz = max(v.co.z for v in rods); rzl = min(v.co.z for v in rods)
    rod_top = cen([v for v in rods if v.co.z > rz - 0.03]); rod_bot = cen([v for v in rods if v.co.z < rzl + 0.03])
    blocks = pv(BLOCKS, sg); bz = min(v.co.z for v in blocks); blk_bot = cen([v for v in blocks if v.co.z < bz + 0.04])
    for v in pv(CLAW | CYL, sg): v.co = T @ v.co
    LM[sd] = dict(W=list(W), D=list(D), N=list(N), B=list(B), C=list(C), hand_tail=list(C + D * 0.05),
                  claw_top=list(T @ gtop), claw_tip=list(T @ tips), pack_socket=list(rod_top), rod_bot=list(rod_bot),
                  cyl_socket=list(T @ blk_bot), cyl_mouth=list(T @ rod_bot), peg_r=rpeg)
    print("grip", sd, "peg r", round(rpeg, 3), "move", round((T @ grip - grip).length, 3))
bm.to_mesh(me); bm.free()
json.dump(LM, open(cfg.work('landmarks.json'), 'w'), indent=1)
