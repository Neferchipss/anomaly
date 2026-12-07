"""Wrap route, step 1 (Blender): bring the template close to the target, then export both as OBJ.

    blender -b --factory-startup -P wrap_prefit.py -- TEMPLATE[::OBJ] TARGET[::OBJ] --out DIR
        [--target-rig RIGGED[::OBJ]] [--no-rotate head,...]   a rig already fitted to the target (MetaHuman conform,
                                       auto-rig, ...): the template skeleton is posed onto it bone by
                                       bone, which takes care of limb lengths and pose differences
        (no rig)                       uniform scale to height + centre on feet (needs same pose
                                       and facing; Topo Transfer does the rest, landmarks help)

Writes DIR/template.obj (prefitted, vertex order unchanged), DIR/target.obj, DIR/prefit.json.
OBJ positions are world space, metres, Blender axes; wrap_h22.py reads them in hython.
"""
import bpy, os, sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({})
a = _lib.args()
OUT = _lib.outdir(kw["out"])
_lib.clear_scene()
tpl = _lib.load(a[0]); tpl.name = "TEMPLATE"
tgt = _lib.load(a[1]); tgt.name = "TARGET"
info = {"mode": "scale"}


def bbox(o):
    c = np.array([o.matrix_world @ v.co for v in o.data.vertices])
    return c.min(0), c.max(0)


if kw.get("target_rig"):
    rig_ob = _lib.load(kw["target_rig"])
    ta, sa = _lib.armature_of(tpl), _lib.armature_of(rig_ob)
    if not ta or not sa:
        sys.exit("both the template and --target-rig need armatures")
    shared = [b.name for b in ta.data.bones if b.name in sa.data.bones]
    # rest-pose retarget: per bone M = Tgt_rest @ S(length ratio along bone Y) @ inv(Tpl_rest),
    # blended by the template's own skin weights (linear blend skinning of the rest pose)
    TA, SA = np.array(ta.matrix_world), np.array(sa.matrix_world)
    gidx = {g.index: g.name for g in tpl.vertex_groups}
    # Per shared bone: head -> head, bone direction -> bone direction (minimal rotation, so the two
    # rigs' bone ROLLS never matter - auto-rigs give arbitrary rolls), rigid (Topo Transfer fits lengths). Unshared template bones (extra spine/neck segments, fingers) follow their
    # nearest shared ancestor; without that their vertices stay behind and tear the prefit.
    # Bone segment = head -> head of the next SHARED bone down the chain (FBX-imported rigs, e.g.
    # MetaHuman, carry stub tails, so tails are not usable). Leaves (hand, ball, head): continue the
    # parent segment's direction, half its length - the same rule on both rigs keeps them comparable.
    sh_set = set(shared)
    def ends(arm_ob, M, b):
        def H(x): return M[:3, :3] @ np.array(x.head_local) + M[:3, 3]
        q = list(b.children)
        while q:
            c = q.pop(0)
            if c.name in sh_set: return H(b), H(c)
            q += list(c.children)
        p = b.parent
        while p is not None and p.name not in sh_set: p = p.parent
        if p is None: return H(b), H(b) + np.array([0, 0, 0.1])
        return H(b), H(b) + 0.5 * (H(b) - H(p))
    def rot_between(u, v):
        u = u / np.linalg.norm(u); v = v / np.linalg.norm(v); c = float(u @ v); ax = np.cross(u, v); s = np.linalg.norm(ax)
        if s < 1e-9: return np.eye(3) if c > 0 else -np.eye(3)
        k = ax / s; K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
        return np.eye(3) + s * K + (1 - c) * K @ K
    NO_ROT = set(x for x in str(kw.get("no_rotate", "")).split(",") if x)   # e.g. head: a creature's head
    mats = {}                                                         # bone can point along a muzzle
    for n in shared:
        ht, tt = ends(ta, TA, ta.data.bones[n]); hs, ts = ends(sa, SA, sa.data.bones[n])
        dt, ds = tt - ht, ts - hs
        R = np.eye(3) if n in NO_ROT else rot_between(dt, ds); u = dt / np.linalg.norm(dt)
        A = np.eye(3)        # no stretch: segment ratios explode on short template bones (pelvis)
        L = R @ A; M = np.eye(4); M[:3, :3] = L; M[:3, 3] = hs - L @ ht
        mats[n] = M
    root_shared = next((n for n in ("pelvis", "spine_01", "root") if n in mats), shared[0])
    for b in ta.data.bones:
        if b.name in mats: continue
        p = b.parent
        while p is not None and p.name not in mats: p = p.parent
        mats[b.name] = mats[p.name] if p is not None else mats[root_shared]
    Wt = np.array(tpl.matrix_world)
    co = np.array([v.co for v in tpl.data.vertices]) @ Wt[:3, :3].T + Wt[:3, 3]
    out = np.zeros_like(co); wsum = np.zeros(len(co))
    for v in tpl.data.vertices:
        for g in v.groups:
            M = mats.get(gidx[g.group])
            if M is None or g.weight <= 0: continue
            out[v.index] += g.weight * (M[:3, :3] @ co[v.index] + M[:3, 3]); wsum[v.index] += g.weight
    miss = wsum < 1e-6
    out[~miss] /= wsum[~miss, None]
    Mr = mats[root_shared]; out[miss] = co[miss] @ Mr[:3, :3].T + Mr[:3, 3]
    for mod in list(tpl.modifiers): tpl.modifiers.remove(mod)
    tpl.matrix_world.identity()
    tpl.data.vertices.foreach_set("co", out.ravel())
    info = {"mode": "rig", "shared_bones": len(shared)}
    bpy.data.objects.remove(rig_ob)
else:
    lo_t, hi_t = bbox(tpl); lo_g, hi_g = bbox(tgt)
    s = (hi_g[2] - lo_g[2]) / (hi_t[2] - lo_t[2])
    ct = np.array([(lo_t[0] + hi_t[0]) / 2, (lo_t[1] + hi_t[1]) / 2, lo_t[2]])
    cg = np.array([(lo_g[0] + hi_g[0]) / 2, (lo_g[1] + hi_g[1]) / 2, lo_g[2]])
    Wt = np.array(tpl.matrix_world)
    co = np.array([v.co for v in tpl.data.vertices]) @ Wt[:3, :3].T + Wt[:3, 3]
    co = (co - ct) * s + cg
    tpl.matrix_world.identity()
    for mod in list(tpl.modifiers): tpl.modifiers.remove(mod)
    tpl.data.vertices.foreach_set("co", co.ravel())
    info.update(scale=float(s))

for o, n in ((tpl, "template.obj"), (tgt, "target.obj")):
    _lib.select_only(o)
    bpy.ops.wm.obj_export(filepath=os.path.join(OUT, n), export_selected_objects=True, apply_modifiers=True,
                          export_uv=False, export_normals=False, export_materials=False,
                          forward_axis='Y', up_axis='Z')
_lib.dump(os.path.join(OUT, "prefit.json"), info)
print(f"PREFIT {info} -> {OUT}")
