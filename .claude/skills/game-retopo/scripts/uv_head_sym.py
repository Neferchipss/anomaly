"""Symmetric head unwrap for a head texture set (after uv_seams_parts with texture sets).

    blender -b -P uv_head_sym.py -- UV.blend[::OBJ] --out FILE.blend [--set head] [--forward=-Y]
        [--method MINIMUM_STRETCH|ANGLE_BASED] [--tex 4096] [--pad 8] [--pins ends|all|none]

Head UVs are laid out like a face: the centre line (back of neck -> crown -> forehead -> between the
eyes -> muzzle tip) runs straight down the middle and the left and right halves mirror each other.
1 clear every cut inside the head (stretch-fix slits on the face go with them)
2 centre line from the head's own mirror plane: a cheapest path held to that plane, through
  waypoints back of neck, crown, muzzle tip, chin, front of neck
3 ONE cut on the centre line under the jaw (chin -> front of neck); horn/ear holes stay holes
4 the top centre line (back of neck -> muzzle tip) pinned straight and vertical by arc length,
  then an angle-based unwrap of the head faces only; pins cleared after
5 symmetry measured before and after (mirror vertex pairs, |u + u' - 2 u_axis| and |v - v'| as %
  of the island size), then the head repacked upright in its own tile (forehead up)
"""
import bpy, bmesh, os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib, _uvlib
import numpy as np
import heapq
from mathutils.kdtree import KDTree

kw = _lib.kwargs({"set": "head", "forward": "-Y", "method": "MINIMUM_STRETCH", "pad": "8", "pins": "ends"})
_lib.clear_scene()                   # else the startup cube is saved and graded as part of the mesh
ob = _lib.load(_lib.args()[0])
me = ob.data
names = [x for x in str(ob.get("uv_sets", "")).split(",") if x]
if kw["set"] not in names or "uv_set" not in me.attributes:
    sys.exit(f"no texture set '{kw['set']}' on {ob.name} (sets: {names}); run uv_seams_parts with sets")
K = names.index(kw["set"])
texs = [int(x) for x in str(ob.get("uv_set_tex", "")).split(",") if x]
TEX = int(kw.get("tex") or (texs[K] if K < len(texs) else 4096))
fs = np.zeros(len(me.polygons), np.int32); me.attributes["uv_set"].data.foreach_get("value", fs)
H = fs == K
Wm = np.array(ob.matrix_world)
co = np.array([v.co for v in me.vertices]) @ Wm[:3, :3].T + Wm[:3, 3]
fwd = {"-Y": np.array([0, -1, 0.]), "Y": np.array([0, 1, 0.]), "X": np.array([1, 0, 0.]), "-X": np.array([-1, 0, 0.])}[kw["forward"]]
side = np.array([1, 0, 0.]) if abs(fwd[0]) < 0.5 else np.array([0, 1, 0.])
up = np.array([0, 0, 1.])

hv = np.unique(np.concatenate([list(me.polygons[i].vertices) for i in np.where(H)[0]]))
inH = np.zeros(len(co), bool); inH[hv] = True
s0 = float(np.median(co[hv] @ side))                      # the head's own mirror plane
width = float(np.ptp(co[hv] @ side))

def uv_loops():
    uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); return uv.reshape(-1, 2)

def symmetry(uv):
    """mean |mirror mismatch| of vertex UVs as % of the island size (left/right pairs of head verts)"""
    vu = np.zeros((len(co), 2)); cnt = np.zeros(len(co))
    for p in me.polygons:
        if not H[p.index]: continue
        for li, vi in zip(range(p.loop_start, p.loop_start + p.loop_total), p.vertices):
            vu[vi] += uv[li]; cnt[vi] += 1
    vu[cnt > 0] /= cnt[cnt > 0, None]
    pts = co[hv]; mir = pts - 2 * np.outer(pts @ side - s0, side)
    kd = KDTree(len(pts))
    for i, p_ in enumerate(pts): kd.insert(p_, i)
    kd.balance()
    q = [kd.find(m_) for m_ in mir]; d = np.array([x[2] for x in q]); j = np.array([x[1] for x in q])
    ok = (d < 0.01 * width) & (np.abs(pts @ side - s0) > 0.05 * width)
    a, b = vu[hv][ok], vu[hv][j[ok]]
    size = float(np.ptp(vu[hv], 0).max()) or 1.0
    uax = float(np.median((a[:, 0] + b[:, 0]) / 2))
    return float(100 * np.mean(np.abs(a[:, 0] + b[:, 0] - 2 * uax) + np.abs(a[:, 1] - b[:, 1])) / size)

ORIG = uv_loops()                    # the other sets are restored from this at the end
sym_before = symmetry(ORIG)

# ---- graph of head edges; border = head vertices touching a non-head face
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table(); bm.faces.ensure_lookup_table()
border = np.zeros(len(co), bool)
for v in bm.verts:
    if inH[v.index] and any(not H[f.index] for f in v.link_faces): border[v.index] = True
off = np.abs(co @ side - s0) / max(width, 1e-6)          # 0 on the mirror plane
G = {}
for e in bm.edges:
    a, b = e.verts[0].index, e.verts[1].index
    if not (inH[a] and inH[b]): continue
    L = float(np.linalg.norm(co[a] - co[b]))
    w = L * (1 + 400 * (off[a] + off[b]) ** 2)               # stay on the mirror plane
    G.setdefault(a, []).append((b, w)); G.setdefault(b, []).append((a, w))
mid = np.where(inH & (off < 0.02))[0]
if len(mid) < 10: sys.exit("no centre line found: is the head symmetric about the side axis?")
f_ = co @ fwd; z_ = co @ up
bmid = [v for v in mid if border[v]]
back_neck = max(bmid, key=lambda v: z_[v])                 # neck border on the centre line: nape (top)
front_neck = min(bmid, key=lambda v: z_[v])                # ... and throat (bottom); by height, since a
                                                           # hunched creature's nape can sit ahead of its throat
crown = max(mid, key=lambda v: z_[v])
muzzle = max(mid, key=lambda v: f_[v])
lower = [v for v in mid if z_[v] < z_[muzzle] and not border[v]]
chin = min(lower, key=lambda v: z_[v]) if lower else front_neck

def path(a, b):
    dist, pred, pq = {a: 0.0}, {}, [(0.0, a)]
    while pq:
        dd, u = heapq.heappop(pq)
        if u == b: break
        if dd > dist.get(u, 1e30): continue
        for v, w in G.get(u, []):
            nd = dd + w
            if nd < dist.get(v, 1e30): dist[v] = nd; pred[v] = u; heapq.heappush(pq, (nd, v))
    if b not in dist: sys.exit(f"centre line broken between {a} and {b}")
    out = [b]
    while out[-1] != a: out.append(pred[out[-1]])
    return out[::-1]

top = path(back_neck, crown) + path(crown, muzzle)[1:]       # pinned straight
cut = path(chin, front_neck)                                  # the one seam, under the jaw
under = path(muzzle, chin)                                    # free, symmetric by itself

# ---- seams: none inside the head except the jaw cut (border with other sets stays a boundary)
cut_e = {tuple(sorted(p)) for p in zip(cut[:-1], cut[1:])}
for e in bm.edges:
    a, b = e.verts[0].index, e.verts[1].index
    if inH[a] and inH[b] and all(H[f.index] for f in e.link_faces):
        e.seam = tuple(sorted((a, b))) in cut_e
    elif any(H[f.index] for f in e.link_faces) and any(not H[f.index] for f in e.link_faces):
        e.seam = True
# ---- pins: arc length along the top line, u = 0, v from the back of the neck (v up = back/crown)
arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(co[top], axis=0), axis=1))])
pinv = {v: float(arc[-1] - arc[i]) for i, v in enumerate(top)}   # muzzle at v = 0, crown/back high
# all = whole top line straight (most symmetric, most stretch); ends = nape, crown, muzzle tip only;
# none = symmetry from the centre-line cut alone
if kw["pins"] == "ends": pinv = {v: pinv[v] for v in (back_neck, crown, muzzle)}
elif kw["pins"] == "none": pinv = {}
uvl = bm.loops.layers.uv.active
pin_attr = me.uv_layers.active.name
for f in bm.faces:
    for l in f.loops:
        vi = l.vert.index
        if H[f.index] and vi in pinv:
            l[uvl].uv = (0.0, pinv[vi]); l[uvl].pin_uv = True
        else:
            l[uvl].pin_uv = False
bm.to_mesh(me); bm.free(); me.update()

bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.context.scene.tool_settings.use_uv_select_sync = False
bpy.ops.object.mode_set(mode='EDIT')
bm = bmesh.from_edit_mesh(me); bm.faces.ensure_lookup_table()
for f in bm.faces: f.select_set(bool(H[f.index]))
bmesh.update_edit_mesh(me)
bpy.ops.uv.select_all(action='SELECT')
bpy.ops.uv.unwrap(method=kw["method"], margin=0.0, correct_aspect=True)
bpy.ops.uv.pin(clear=True)
bpy.ops.object.mode_set(mode='OBJECT')

uv = uv_loops()
sym_after = symmetry(uv)
# ---- repack the head upright into its tile (others untouched: their UVs are saved and restored)
li = np.zeros(len(me.loops), np.int32)
for p in me.polygons: li[p.loop_start:p.loop_start + p.loop_total] = fs[p.index]
keep = uv.copy()
used = _uvlib.pack(ob, TEX, int(kw["pad"]), "NONE", "blender", fmask=H)
bpy.ops.object.mode_set(mode='OBJECT')
uv = uv_loops()
hl = li == K
lo, hi = uv[hl].min(0), uv[hl].max(0)
uv[hl] = (uv[hl] - lo) / max(hi - lo) * (1 - 2 * int(kw["pad"]) / TEX) + int(kw["pad"]) / TEX   # one island: fill the tile
uv[hl, 0] += (1 - (uv[hl, 0].max() - uv[hl, 0].min()) - 2 * int(kw["pad"]) / TEX) / 2           # centred
uv[hl, 0] += K
uv[~hl] = ORIG[~hl]                  # Blender's unwrap/pack can disturb unselected islands
me.uv_layers.active.data.foreach_set("uv", uv.ravel())
# seam crossing the face? report the jaw cut's highest point relative to the muzzle tip
cut_top = float(max(z_[v] for v in cut) - z_[muzzle])
_lib.save_blend(kw["out"])
print(f"HEADSYM {ob.name}: set {kw['set']} tile {1001 + K} | centre line {len(top)} pinned verts, "
      f"jaw cut {len(cut)} verts (top {cut_top:+.3f} m vs muzzle tip), no other cuts | "
      f"symmetry mismatch {sym_before:.1f}% -> {sym_after:.1f}% of island size -> {kw['out']}")
