"""Straight limb strips: re-unwrap whole-limb parts as upright strips cut down the inner side.

    blender -b -P uv_limb_straight.py -- UV.blend[::OBJ] --out FILE.blend [--parts arm,leg] [--pins 3]

For each part whose name starts with one of --parts (arm, leg: whole-limb parts from uv_seams_parts
with a region map that merges upper + lower limb):
1 every cut inside the limb is cleared (stretch-fix slits go with them)
2 ONE cut from the top ring (shoulder / hip) to the bottom ring (wrist / ankle) down the INNER side:
  the cheapest path over surface facing the body midline (arm towards the torso, leg towards the
  other leg), the side the camera sees least
3 the OUTER line (top ring -> bottom ring over the outward-facing surface) gets --pins points
  (top, middle(s), bottom) on one vertical line by arc length, top of the limb up
4 MINIMUM_STRETCH unwrap of the limb faces only, pins cleared; everything else is restored from the
  untouched UVs (Blender's unwrap can disturb unselected islands)
Islands are left wherever the unwrap put them: re-pack or arrange after this (uv_arrange.py).
"""
import bpy, bmesh, os, sys, heapq
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({"parts": "arm,leg", "pins": "3"})
_lib.clear_scene()
ob = _lib.load(_lib.args()[0])
me = ob.data
pn = [x for x in str(ob.get("uv_part_names", "")).split(",") if x]
if not pn or "uv_part" not in me.attributes:
    sys.exit("no uv_part names: run uv_seams_parts (it stores them) first")
pa = np.zeros(len(me.polygons), np.int32); me.attributes["uv_part"].data.foreach_get("value", pa)
LIMBS = [i for i, n in enumerate(pn) if n.startswith(tuple(kw["parts"].split(",")))]
if not LIMBS: sys.exit(f"no parts starting with {kw['parts']} in {pn}")
Wm = np.array(ob.matrix_world)
co = np.array([v.co for v in me.vertices]) @ Wm[:3, :3].T + Wm[:3, 3]
nv = np.array([v.normal for v in me.vertices]) @ Wm[:3, :3].T
cx = float(np.median(co[:, 0]))                                  # body midline (character left/right = X)
ORIG = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", ORIG); ORIG = ORIG.reshape(-1, 2)

bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table(); bm.faces.ensure_lookup_table()

def path(G, a, b):
    dist, pred, pq = {a: 0.0}, {}, [(0.0, a)]
    while pq:
        dd, u = heapq.heappop(pq)
        if u == b: break
        if dd > dist.get(u, 1e30): continue
        for v, w in G.get(u, []):
            nd = dd + w
            if nd < dist.get(v, 1e30): dist[v] = nd; pred[v] = u; heapq.heappush(pq, (nd, v))
    if b not in dist: return None
    out = [b]
    while out[-1] != a: out.append(pred[out[-1]])
    return out[::-1]

pins, cut_edges, log = {}, set(), []
limb_faces = np.isin(pa, LIMBS)
for k in LIMBS:
    F = pa == k
    vs = {v.index for i in np.where(F)[0] for v in bm.faces[i].verts}
    ring = {v for v in vs if any(not F[f.index] for f in bm.verts[v].link_faces)}
    # split the border into connected rings
    rings, seen = [], set()
    for v in ring:
        if v in seen: continue
        comp, st = [], [v]; seen.add(v)
        while st:
            x = st.pop(); comp.append(x)
            for e in bm.verts[x].link_edges:
                y = e.other_vert(bm.verts[x]).index
                if y in ring and y not in seen: seen.add(y); st.append(y)
        rings.append(comp)
    rings.sort(key=len, reverse=True)
    if len(rings) < 2: log.append(f"{pn[k]}: {len(rings)} border ring(s), skipped"); continue
    top, bot = sorted(rings[:2], key=lambda r: -co[r, 2].mean())          # higher ring = shoulder / hip
    side = np.sign(co[list(vs), 0].mean() - cx) or 1.0
    s_out = (nv @ np.array([side, 0, 0]))                               # +1 faces away from the midline
    def graph(pref):                                                     # pref +1: outer, -1: inner
        G = {}
        for e in bm.edges:
            a, b = e.verts[0].index, e.verts[1].index
            if a in vs and b in vs and any(F[f.index] for f in e.link_faces):
                L = float(np.linalg.norm(co[a] - co[b]))
                w = L * (1 + 8 * (1 - pref * (s_out[a] + s_out[b]) / 2) ** 2)
                G.setdefault(a, []).append((b, w)); G.setdefault(b, []).append((a, w))
        return G
    Gi, Go = graph(-1), graph(+1)
    c0 = min(top, key=lambda v: s_out[v]); c1 = min(bot, key=lambda v: s_out[v])
    o0 = max(top, key=lambda v: s_out[v]); o1 = max(bot, key=lambda v: s_out[v])
    cut = path(Gi, c0, c1); out = path(Go, o0, o1)
    if not cut or not out: log.append(f"{pn[k]}: no path, skipped"); continue
    cut_edges |= {tuple(sorted(p)) for p in zip(cut[:-1], cut[1:])}
    arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(co[out], axis=0), axis=1))]
    npin = max(2, int(kw["pins"]))
    for t in np.linspace(0, 1, npin):
        i = int(np.argmin(np.abs(arc - t * arc[-1])))
        pins[(k, out[i])] = float(arc[-1] - arc[i])                     # top of the limb = high v
    log.append(f"{pn[k]}: cut {len(cut)} verts inner, outer line {arc[-1]:.2f} m, {npin} pins")

# seams: inside the limbs only the inner cut; limb borders stay boundaries
for e in bm.edges:
    lf = [f.index for f in e.link_faces]
    if any(limb_faces[i] for i in lf):
        same = len(lf) == 2 and pa[lf[0]] == pa[lf[1]]
        e.seam = (tuple(sorted((e.verts[0].index, e.verts[1].index))) in cut_edges) if same else True
uvl = bm.loops.layers.uv.active
for f in bm.faces:
    for l in f.loops:
        key = (pa[f.index], l.vert.index)
        if limb_faces[f.index] and key in pins:
            l[uvl].uv = (0.0, pins[key]); l[uvl].pin_uv = True
        else:
            l[uvl].pin_uv = False
bm.to_mesh(me); bm.free(); me.update()

bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.context.scene.tool_settings.use_uv_select_sync = False
bpy.ops.object.mode_set(mode='EDIT')
bmE = bmesh.from_edit_mesh(me); bmE.faces.ensure_lookup_table()
for f in bmE.faces: f.select_set(bool(limb_faces[f.index]))
bmesh.update_edit_mesh(me)
bpy.ops.uv.select_all(action='SELECT')
bpy.ops.uv.unwrap(method='MINIMUM_STRETCH', margin=0.0, correct_aspect=True)
bpy.ops.uv.pin(clear=True)
bpy.ops.object.mode_set(mode='OBJECT')
uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
ll = np.zeros(len(me.loops), bool)
for p in me.polygons:
    if limb_faces[p.index]: ll[p.loop_start:p.loop_start + p.loop_total] = True
uv[~ll] = ORIG[~ll]
# pins on one straight line allow a mirror-image solution: un-mirror any limb that came out flipped
for k in LIMBS:
    sa = 0.0; LL = []
    for p in me.polygons:
        if pa[p.index] != k: continue
        L = list(range(p.loop_start, p.loop_start + p.loop_total)); LL += L; U = uv[L]
        sa += 0.5 * sum(U[i, 0] * U[(i + 1) % len(U), 1] - U[(i + 1) % len(U), 0] * U[i, 1] for i in range(len(U)))
    if sa < 0:
        uv[LL, 0] = -uv[LL, 0]; log.append(f"{pn[k]} un-mirrored")
me.uv_layers.active.data.foreach_set("uv", uv.ravel())
_lib.save_blend(kw["out"])
print("LIMBS " + " | ".join(log) + f" -> {kw['out']}")
