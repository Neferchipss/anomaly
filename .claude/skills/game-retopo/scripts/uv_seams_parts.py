"""Stage 3 for characters and creatures: seams from anatomy, cut where the camera rarely looks.

    blender -b --factory-startup -P uv_seams_parts.py -- MESH[::OBJ] --out FILE.blend
        [--profile character|creature] [--rig RIGGED[::OBJ]]   parts from skin weights (own rig if none)
        [--parts material]          no rig: one part per material
        [--parts-csv REGIONS.csv]   parts from cleaned rig regions (Px,Py,Pz + w_<region>), [--region-map JSON]
        [--tex 2048] [--pad 8] [--packer blender|uvpm] [--max-stretch 1.25] [--iters 6]
        [--rotate ANY|AXIS_ALIGNED]  organic skin has no grain: free rotation packs tighter
        [--split-front torso]       front/back split of named parts (side seams), +2 pts fill on MH
        [--sets JSON|none]          texture sets (default: profile uv_sets): [{"name","parts","tex"}]
        [--no-face-split]           head = one island (automatic when a texture set holds face + head)
        [--keep-small face,foot]    parts the <1.5% merge must keep  [--name ASSET] material prefix
        [--forward=-Y]              character front (Blender -Y = UE +Y, the MetaHuman forward)

1 parts   dominant skin weight per face, bones mapped to parts by the profile's "uv_parts" regexes
          (walking up the hierarchy), sides kept apart, small strays smoothed away (soft boundaries)
2 seams   every part border (rings at shoulders, wrists, hips, ankles, neck, protrusion bases),
          then cuts that make each part a disk: a part with b border loops gets b-1 cuts joining
          them, a closed part one slit; each cut is the cheapest path with
          cost = length x (1 + 8 vis^2) x (1 + 2 convex): vis = how often a third-person camera
          (all azimuths, 0-45 deg up) sees the spot unoccluded; concave creases are cheap
3 unwrap  Minimum Stretch (SLIM); parts marked "smart" (hands, feet: fingers/claws) Smart UV
4 refine  per island: spots squeezed to < half density (finger/toe/claw tips) get a hidden cut
          from the island border; islands with Sander L2 > --max-stretch get one; re-unwrap, repeat
5 density part weights from the profile (face 2x, hands 1.5x, soles 0.5x) -> face attr uv_weight,
          islands scaled to it; then pack (concave, axis-aligned, pixel-exact padding)
Prints one line per stage; check with grade.py --only uv.
"""
import bpy, bmesh, os, sys, re, json, heapq, math, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib, _uvlib
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

T0 = time.time()
kw = _lib.kwargs({"profile": "character", "tex": "2048", "pad": "8", "packer": "blender",
                  "max_stretch": "1.25", "iters": "6", "forward": "-Y", "rotate": "ANY"})
spec = _lib.args()[0]
HERE = os.path.dirname(os.path.abspath(__file__))
prof = json.load(open(os.path.join(HERE, "..", "profiles", kw["profile"] + ".json")))
PARTS = prof.get("uv_parts") or json.load(open(os.path.join(HERE, "..", "profiles", "character.json")))["uv_parts"]
_lib.clear_scene()
ob = _lib.load(spec)
me = ob.data
for f in me.polygons: f.use_smooth = True
while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
me.uv_layers.new(name="UVMap")
W = np.array(ob.matrix_world)
co = np.array([v.co for v in me.vertices]) @ W[:3, :3].T + W[:3, 3]
nv, nf = len(me.vertices), len(me.polygons)
fwd = {"-Y": (0, -1, 0), "Y": (0, 1, 0), "X": (1, 0, 0), "-X": (-1, 0, 0)}[kw["forward"]]
log = []

# ------------------------------------------------------------------ 1 parts
def side_of(name):
    n = name.lower()
    if re.search(r"(_l$|\.l$|^left|:left|_l_|l_$)", n): return "L"
    if re.search(r"(_r$|\.r$|^right|:right|_r_|r_$)", n): return "R"
    return ""

fpart = None
if kw.get("parts_csv"):
    # cleaned, labelled rig regions (e.g. tools/fur/yak_regions_from_rig.py: UniRig weights grouped
    # by anatomy, leaks trimmed): CSV Px,Py,Pz (glTF, Y up) + w_<region> columns. Matched to this
    # mesh by nearest vertex after a bbox fit, so glb/fbx vertex order and scale don't matter.
    import csv
    from mathutils.kdtree import KDTree
    rows = list(csv.reader(open(kw["parts_csv"])))
    hdr = rows[0]; A = np.array(rows[1:], float)
    P = A[:, :3][:, [0, 2, 1]] * np.array([1, -1, 1])               # glTF -> Blender (x, -z, y)
    rn = [h[2:] for h in hdr[3:]]; RW = A[:, 3:]
    def fit(X):
        lo, hi = X.min(0), X.max(0); return (X - (lo + hi) / 2) / np.linalg.norm(hi - lo)
    Pf, Cf = fit(P), fit(co)
    kd = KDTree(len(Pf))
    for i, p in enumerate(Pf): kd.insert(p, i)
    kd.balance()
    near = [kd.find(Vector(p)) for p in Cf]
    vidx = np.array([n[1] for n in near]); vdist = np.array([n[2] for n in near])
    # region -> UV part ("_s" = split left/right by side of the body's centre)
    RMAP = json.loads(kw.get("region_map") or "{}") or {
        "mane": "torsoB", "chest": "torsoF", "belly": "torsoF",
        "crown": "head", "beard": "head", "ear": "ear_s", "face": "face", "muzzle": "face",
        "arm": "upperleg_s", "hand": "paw_s", "skirt": "thigh_s", "leg": "lowerleg_s",
        "hoof": "hoof_s", "horn": "horn_s"}
    cx = co[:, 0].mean()
    fpart = []
    for p in me.polygons:
        vs = list(p.vertices)
        w = RW[vidx[vs]].sum(0)
        part = RMAP.get(rn[int(np.argmax(w))], rn[int(np.argmax(w))])
        if part.endswith("_s"):
            part = part[:-2] + ("L" if co[vs, 0].mean() > cx else "R")
        fpart.append(part)
    fpart = np.array(fpart, object)
    log.append(f"parts from {os.path.basename(kw['parts_csv'])} (match dist p95 {np.percentile(vdist, 95):.4f} of bbox diag)")
elif kw.get("parts") == "material":
    fpart = np.array([f"mat{p.material_index}" for p in me.polygons], object)
else:
    rig_ob = _lib.load(kw["rig"]) if kw.get("rig") else ob
    arm = _lib.armature_of(rig_ob)
    if not arm:
        sys.exit("no armature: pass --rig RIGGED or --parts material")
    rx = [(p["name"], re.compile(p["bones"], re.I)) for p in PARTS]
    bone_part = {}
    for b in arm.data.bones:
        x, part = b, None
        while x is not None and part is None:
            for pn, r in rx:
                if r.search(x.name): part = pn; break
            x = x.parent
        part = part or PARTS[-1]["name"]                       # last entry = the trunk/fallback
        s = side_of(b.name) if any(p["name"] == part and p.get("sided") for p in PARTS) else ""
        bone_part[b.name] = part + s
    if len({v for k, v in bone_part.items() if arm.data.bones[k].use_deform}) < 3:
        # unnamed rig (AI auto-riggers: bone_0..bone_N): parts = bone chains between branch points
        # (a bone with one child continues its parent's chain); tiny chains fold into the parent later
        chain = {}
        def walk(b, cid):
            chain[b.name] = cid
            kids = list(b.children)
            for c in kids:
                walk(c, cid if len(kids) == 1 else c.name)
        for r in [b for b in arm.data.bones if b.parent is None]:
            walk(r, r.name)
        bone_part = {k: "chain_" + v for k, v in chain.items()}
        log.append("unnamed rig: chain parts")
    if rig_ob is ob:
        gname = {g.index: g.name for g in ob.vertex_groups}
        vw = [{bone_part.get(gname[g.group], PARTS[-1]["name"]): 0.0 for g in v.groups} for v in me.vertices]
        for v in me.vertices:
            for g in v.groups:
                k = bone_part.get(gname[g.group], PARTS[-1]["name"]); vw[v.index][k] = vw[v.index].get(k, 0) + g.weight
    else:   # nearest-surface transfer of part weights from the rigged mesh
        gname = {g.index: g.name for g in rig_ob.vertex_groups}
        rco = np.array([rig_ob.matrix_world @ v.co for v in rig_ob.data.vertices])
        rw = []
        for v in rig_ob.data.vertices:
            d = {}
            for g in v.groups:
                k = bone_part.get(gname[g.group], PARTS[-1]["name"]); d[k] = d.get(k, 0) + g.weight
            rw.append(d)
        from mathutils.kdtree import KDTree
        kd = KDTree(len(rco))
        for i, p in enumerate(rco): kd.insert(p, i)
        kd.balance()
        vw = [rw[kd.find(Vector(p))[1]] for p in co]
        bpy.data.objects.remove(rig_ob)
    fpart = []
    for p in me.polygons:
        acc = {}
        for vi in p.vertices:
            for k, w in vw[vi].items(): acc[k] = acc.get(k, 0) + w
        fpart.append(max(acc, key=acc.get) if acc else PARTS[-1]["name"])
    fpart = np.array(fpart, object)

bm = bmesh.new(); bm.from_mesh(me)
bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table(); bm.faces.ensure_lookup_table()
# face/scalp split of the head: front-facing head faces become "face" (weighted 2x, unique)
fdir = np.array(fwd, float)
# no face/skull split when asked: a head in its own texture set wants ONE island, cut down the back
_sets0 = [] if kw.get("sets") == "none" else (json.loads(kw["sets"]) if kw.get("sets") else prof.get("uv_sets", []))
NO_FACE = bool(kw.get("no_face_split")) or any("face" in st["parts"] and "head" in st["parts"] for st in _sets0)
for hp in ([] if ("face" in set(fpart) or NO_FACE) else [p for p in PARTS if p.get("split_face")]):   # a region map may already give a face
    m = fpart == hp["name"]
    if m.sum() > 20:
        fc = np.array([f.calc_center_median() for f in bm.faces])
        c = fc[m].mean(0); r = np.percentile(np.linalg.norm(fc[m] - c, axis=1), 70)
        front = m & (((fc - c) @ fdir) > 0.25 * r) & (fc[:, 2] < c[2] + 0.45 * r)
        fpart[front] = "face"
# front/back split (profile "split_front", or --split-front a,b): the seam runs down the sides,
# under the arms, and each half is already a disk, so the packer gets two flat islands instead of
# one wrapped tube. Halves keep the part's weight (weights match by prefix).
_sf = kw.get("split_front")
SPLIT = [s for s in _sf.split(",") if s] if _sf is not None else [p["name"] for p in PARTS if p.get("split_front")]
for sn in SPLIT:
    m = fpart == sn
    if m.sum() > 20:
        fc = np.array([f.calc_center_median() for f in bm.faces])
        side = ((fc - fc[m].mean(0)) @ fdir) > 0
        fpart[m & side] = sn + "F"; fpart[m & ~side] = sn + "B"
# smooth strays: majority of edge neighbours wins (soft boundaries, no 1-face islands)
for _ in range(4):
    new = fpart.copy()
    for f in bm.faces:
        nb = [fpart[g.index] for e in f.edges for g in e.link_faces if g is not f]
        if nb:
            best = max(set(nb), key=nb.count)
            if best != fpart[f.index] and nb.count(best) > len(nb) / 2: new[f.index] = best
    fpart = new
KEEP = [x for x in kw.get("keep_small", "face").split(",") if x]   # deliberate parts the small-part merge must not fold
farea = np.array([f.calc_area() for f in bm.faces])
for _ in range(10):
    names_ = sorted(set(fpart)); tot = farea.sum()
    small = [n for n in names_ if not any(n.startswith(x) for x in KEEP) and farea[fpart == n].sum() < 0.015 * tot]
    if not small: break
    n = min(small, key=lambda x: farea[fpart == x].sum())
    nb = {}
    for f in bm.faces:
        if fpart[f.index] != n: continue
        for e in f.edges:
            for g in e.link_faces:
                if fpart[g.index] != n: nb[fpart[g.index]] = nb.get(fpart[g.index], 0) + 1
    if not nb: break
    fpart[fpart == n] = max(nb, key=nb.get)
# stray fragments: a part's disconnected pieces other than its largest become tiny islands;
# fold each small piece (< 1.5% of the mesh) into the neighbour it shares most edges with
for _ in range(20):
    seen = np.zeros(nf, bool); moved = 0; tot = farea.sum()
    for f0 in range(nf):
        if seen[f0]: continue
        pn = fpart[f0]; comp = [f0]; seen[f0] = True; k = 0
        while k < len(comp):
            for e in bm.faces[comp[k]].edges:
                for g in e.link_faces:
                    if not seen[g.index] and fpart[g.index] == pn: seen[g.index] = True; comp.append(g.index)
            k += 1
        a = farea[comp].sum()
        if a < 0.015 * tot and a < 0.5 * farea[fpart == pn].sum():
            nb = {}
            for fi in comp:
                for e in bm.faces[fi].edges:
                    for g in e.link_faces:
                        q = fpart[g.index]
                        if q != pn: nb[q] = nb.get(q, 0) + 1
            if nb: fpart[comp] = max(nb, key=nb.get); moved += 1
    if not moved: break
names = sorted(set(fpart))
log.append(f"parts {len(names)}: " + ", ".join(f"{n}:{int((fpart == n).sum())}" for n in names))

# ------------------------------------------------------------------ visibility + edge costs
dg = bpy.context.evaluated_depsgraph_get()
bvh = BVHTree.FromBMesh(bm)
dirs = []
for el in (2, 15, 30, 45):
    for k in range(12):
        az = 2 * math.pi * k / 12 + (el * 0.05)
        dirs.append(Vector((math.cos(math.radians(el)) * math.cos(az), math.cos(math.radians(el)) * math.sin(az), math.sin(math.radians(el)))))
eps = 1e-4 * float(np.linalg.norm(co.max(0) - co.min(0)))
vis = np.zeros(nv)
for v in bm.verts:
    n = v.normal; hits = cnt = 0
    for d in dirs:
        if n.dot(d) <= 0.05: continue
        cnt += 1
        if bvh.ray_cast(v.co + n * eps * 10, d)[0] is None: hits += 1
    vis[v.index] = hits / len(dirs)
ecost = np.zeros(len(bm.edges))
for e in bm.edges:
    a, b = e.verts
    vv = 0.5 * (vis[a.index] + vis[b.index])
    conv = 0.0
    if len(e.link_faces) == 2:
        f1, f2 = e.link_faces
        ang = f1.normal.angle(f2.normal, 0.0)
        c = (f2.calc_center_median() - f1.calc_center_median()).dot(f1.normal)
        conv = (ang / math.pi) if c < 0 else -0.5 * (ang / math.pi)      # convex ridge costly, crease cheap
    ecost[e.index] = e.calc_length() * (1 + 8 * vv * vv) * max(0.2, 1 + 2 * conv)

seam = np.zeros(len(bm.edges), bool)
for e in bm.edges:
    lf = e.link_faces
    if len(lf) == 2 and fpart[lf[0].index] != fpart[lf[1].index]: seam[e.index] = True
    if len(lf) != 2: seam[e.index] = True                                   # open borders

# ------------------------------------------------------------------ 2 cuts: make each part a disk
def part_verts(pmask):
    s = set()
    for f in bm.faces:
        if pmask[f.index]: s.update(v.index for v in f.verts)
    return s

def dijkstra(starts, ends, inside):
    dist = {v: 0.0 for v in starts}; prev = {}
    pq = [(0.0, v) for v in starts]; heapq.heapify(pq)
    while pq:
        d, v = heapq.heappop(pq)
        if d > dist.get(v, 1e18): continue
        if v in ends:
            path = []
            while v in prev: v, ei = prev[v]; path.append(ei)
            return path
        for e in bm.verts[v].link_edges:
            w = e.other_vert(bm.verts[v]).index
            if w not in inside or seam[e.index] and w not in ends:
                if w not in inside: continue
            nd = d + ecost[e.index]
            if nd < dist.get(w, 1e18):
                dist[w] = nd; prev[w] = (v, e.index); heapq.heappush(pq, (nd, w))
    return None

def border_loops(pmask):
    """connected groups of seam/boundary edges on this part's border"""
    es = [e for e in bm.edges if seam[e.index] and any(pmask[f.index] for f in e.link_faces)]
    adj = {}
    for e in es:
        a, b = e.verts[0].index, e.verts[1].index
        adj.setdefault(a, set()).add(b); adj.setdefault(b, set()).add(a)
    seen, loops = set(), []
    for v0 in adj:
        if v0 in seen: continue
        comp, st = set(), [v0]; seen.add(v0)
        while st:
            x = st.pop(); comp.add(x)
            for y in adj[x]:
                if y not in seen: seen.add(y); st.append(y)
        loops.append(comp)
    return loops

ncuts = 0
for pn in names:
    pmask = fpart == pn
    meta = next((p for p in PARTS if pn.startswith(p["name"]) or pn == "face"), {})
    if meta.get("method") == "smart": continue
    inside = part_verts(pmask)
    loops = border_loops(pmask)
    if len(loops) >= 2:
        joined = set(loops[0]); rest = loops[1:]
        while rest:                                  # Prim-like: join the cheapest loop next
            best = None
            for i, L in enumerate(rest):
                p = dijkstra(joined, L, inside)
                if p is not None and (best is None or sum(ecost[p]) < best[0]): best = (sum(ecost[p]), i, p)
            if best is None: break
            for ei in best[2]: seam[ei] = True
            ncuts += 1; joined |= rest.pop(best[1])
    elif len(loops) == 0 and inside:                 # closed part: one slit from the most hidden vert
        vin = np.array(sorted(inside)); s = int(vin[np.argmin(vis[vin])])
        far = int(vin[np.argmax(np.linalg.norm(co[vin] - co[s], axis=1))])
        p = dijkstra({s}, {far}, inside)
        if p: seam[p] = True; ncuts += 1
    # a disk-like part with one border (head with neck): stretch refinement decides
log.append(f"cuts {ncuts} joining border loops")
for e in bm.edges: e.seam = bool(seam[e.index])
bm.to_mesh(me)

# ------------------------------------------------------------------ 3 unwrap + 4 refine
import uvqa
smart = np.array([next((p.get("method") for p in PARTS if fpart[i].startswith(p["name"])), None) == "smart" for i in range(nf)])
_lib.select_only(ob)

def do_unwrap():
    if (~smart).any(): _uvlib.unwrap(ob, ~smart, "MINIMUM_STRETCH")
    if smart.any(): _uvlib.unwrap(ob, smart, "SMART")

do_unwrap()
added = 0
for it in range(int(kw["iters"])):
    me.calc_loop_triangles()
    uv = np.array([d.uv for d in me.uv_layers.active.data])
    tri_l = np.array([t.loops for t in me.loop_triangles]); tri_v = np.array([t.vertices for t in me.loop_triangles])
    tri_f = np.array([t.polygon_index for t in me.loop_triangles])
    isl = uvqa._islands(tri_v, tri_l, uv)
    U = uv[tri_l]; P = co[tri_v]
    s1, t1 = U[:, 0, 0], U[:, 0, 1]; s2, t2 = U[:, 1, 0], U[:, 1, 1]; s3, t3 = U[:, 2, 0], U[:, 2, 1]
    A2 = 0.5 * ((s2 - s1) * (t3 - t1) - (s3 - s1) * (t2 - t1)); A3 = 0.5 * np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1)
    ok = (np.abs(A2) > 1e-14) & (A3 > 1e-14)
    d = 2 * np.where(ok, A2, 1)
    Ss = (P[:, 0] * (t2 - t3)[:, None] + P[:, 1] * (t3 - t1)[:, None] + P[:, 2] * (t1 - t2)[:, None]) / d[:, None]
    St = (P[:, 0] * (s3 - s2)[:, None] + P[:, 1] * (s1 - s3)[:, None] + P[:, 2] * (s2 - s1)[:, None]) / d[:, None]
    a_, c_ = np.sum(Ss * Ss, 1), np.sum(St * St, 1)
    L2 = np.sqrt((a_ + c_) / 2)
    dens = -0.5 * np.log2(np.maximum(np.abs(A3) / np.maximum(np.abs(A2), 1e-30), 1e-30))   # log2 linear density
    bad = []   # (score, island mask, target triangle indices)
    for k in np.unique(isl):
        m = (isl == k) & ok
        if m.sum() < 8 or smart[tri_f[m]].any(): continue
        A = A3[m]; s = np.sqrt(np.sum(A * L2[m] ** 2) / A.sum()) * np.sqrt(np.abs(A2[m]).sum() / A.sum())
        idx = np.where(m)[0]
        med = np.sum(A * dens[m]) / A.sum()
        comp = idx[dens[idx] < med - 1.0]          # squeezed to < half density: finger/toe/claw tips
        targets = []
        if len(comp):
            ext = np.linalg.norm(P[idx].reshape(-1, 3).max(0) - P[idx].reshape(-1, 3).min(0))
            for t in comp[np.argsort(dens[comp])]:
                c0 = P[t].mean(0)
                if all(np.linalg.norm(c0 - P[u].mean(0)) > 0.12 * ext for u in targets): targets.append(t)
                if len(targets) >= 6: break
        if s > float(kw["max_stretch"]) and not targets:
            targets = [idx[np.argmax(L2[idx])]]
        if targets: bad.append((s + len(targets), m, targets))
    if not bad: break
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table()
    for s, m, targets in sorted(bad, key=lambda x: -x[0])[:12]:
        faces = set(tri_f[m].tolist())
        inside = set(); bverts = set()
        for fi in faces:
            for v in me.polygons[fi].vertices: inside.add(v)
        for e in bm.edges:
            if e.seam and (e.verts[0].index in inside and e.verts[1].index in inside): bverts.update((e.verts[0].index, e.verts[1].index))
        seam[:] = [e.seam for e in bm.edges]
        for t in targets:
            start = {v for e in bm.edges if e.seam for v in (e.verts[0].index, e.verts[1].index) if v in inside}                 or {int(np.array(sorted(inside))[np.argmin(vis[sorted(inside)])])}
            p = dijkstra(start, {int(tri_v[t][0])}, inside)
            if p:
                for ei in p: bm.edges[ei].seam = True
                added += 1
    bm.to_mesh(me); bm.free()
    do_unwrap()
log.append(f"refine: +{added} stretch cuts")

# flips (folds at finger/toe tips): cut from the island border to the fold, re-unwrap (ABF crushed fingers)
def flipped_islands():
    me.calc_loop_triangles()
    uv = np.array([d.uv for d in me.uv_layers.active.data])
    tl = np.array([t.loops for t in me.loop_triangles]); tv = np.array([t.vertices for t in me.loop_triangles])
    tf = np.array([t.polygon_index for t in me.loop_triangles])
    U = uv[tl]; A = 0.5 * ((U[:, 1, 0] - U[:, 0, 0]) * (U[:, 2, 1] - U[:, 0, 1]) - (U[:, 2, 0] - U[:, 0, 0]) * (U[:, 1, 1] - U[:, 0, 1]))
    isl = uvqa._islands(tv, tl, uv)
    out = []
    for k in np.unique(isl):
        m = isl == k
        sg = np.sign(A[m].sum()) or 1
        fl = m & (np.sign(A) == -sg) & (np.abs(A) > 0)
        if fl.any(): out.append((set(tf[m].tolist()), tv[fl][:, 0].tolist()))
    return out
fixed = 0
for attempt in range(3):
    bad = flipped_islands()
    if not bad: break
    mask = np.zeros(nf, bool)
    for faces, _ in bad: mask[list(faces)] = True
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table()
    seam[:] = [e.seam for e in bm.edges]
    for faces, verts in bad:
        inside = {v for fi in faces for v in me.polygons[fi].vertices}
        start = {v for e in bm.edges if e.seam for v in (e.verts[0].index, e.verts[1].index) if v in inside}
        p = dijkstra(start or {verts[0]}, {int(verts[0])}, inside) if start else None
        if p:
            for ei in p: bm.edges[ei].seam = True
    bm.to_mesh(me); bm.free()
    _uvlib.unwrap(ob, mask, "MINIMUM_STRETCH"); fixed += len(bad)
left = flipped_islands()
log.append(f"flips: {fixed} fold cuts, {sum(len(v) for _, v in left)} flipped tris left")

# ------------------------------------------------------------------ 5 density + pack
wmap = {p["name"]: p.get("weight", 1.0) for p in PARTS}; wmap["face"] = prof.get("uv_face_weight", 2.0)
wf = np.array([next((v for k, v in wmap.items() if fpart[i].startswith(k)), 1.0) if fpart[i] != "face" else wmap["face"] for i in range(nf)])
_uvlib.set_weights(ob, wf)
_uvlib.apply_weights(ob)
# texture sets: profile "uv_sets" (or --sets JSON, or --sets none). Each set gets its own UDIM
# tile (1001 + k), its own texture size and its own material slot; parts match sets by prefix,
# "*" takes the rest. Body first (tile 1001 = plain 0-1, so groom root UVs stay 0-1).
_s = kw.get("sets")
SETS = [] if _s == "none" else (json.loads(_s) if _s else prof.get("uv_sets", []))
if SETS:
    sid = np.full(nf, -1)
    for k, st in enumerate(SETS):
        for i in range(nf):
            if sid[i] < 0 and any(pp != "*" and fpart[i].startswith(pp) for pp in st["parts"]): sid[i] = k
    star = next((k for k, st in enumerate(SETS) if "*" in st["parts"]), 0); sid[sid < 0] = star
    keep_sets = [k for k in range(len(SETS)) if (sid == k).any()]
    remap = {k: j for j, k in enumerate(keep_sets)}; sid = np.array([remap[x] for x in sid]); SETS = [SETS[k] for k in keep_sets]
    texs = [int(st.get("tex", kw["tex"])) for st in SETS]
    used_d = _uvlib.pack_sets(ob, sid, texs, int(kw["pad"]), kw["rotate"], kw["packer"])
    used = ",".join(sorted(set(used_d.values())))
    base = kw.get("name") or ob.name
    me.materials.clear()
    for st in SETS:
        mn = f"M_{base}_{st['name'].capitalize()}"
        me.materials.append(bpy.data.materials.get(mn) or bpy.data.materials.new(mn))
    me.polygons.foreach_set("material_index", sid.astype(np.int32))
    sa = me.attributes.new("uv_set", 'INT', 'FACE'); sa.data.foreach_set("value", sid.astype(np.int32))
    ob["uv_sets"] = ",".join(st["name"] for st in SETS); ob["uv_set_tex"] = ",".join(str(t) for t in texs)
    log.append("sets " + ", ".join(f"{st['name']}=tile {1001 + k} @{texs[k]} ({int((sid == k).sum())} faces: "
                                   f"{'+'.join(sorted(set(fpart[sid == k])))})" for k, st in enumerate(SETS)))
else:
    used = _uvlib.pack(ob, int(kw["tex"]), int(kw["pad"]), kw["rotate"], kw["packer"])
fpa = me.attributes.new("uv_part", 'INT', 'FACE')
fpa.data.foreach_set("value", np.array([names.index(p) for p in fpart], np.int32))
ob["uv_part_names"] = ",".join(names)          # uv_part index -> name, for the later passes
_lib.save_blend(kw["out"])
print(f"UVSEAMS {ob.name}: " + " | ".join(log) + f" | packed by {used} | {time.time() - T0:.0f}s -> {kw['out']}  (check: grade.py --only uv)")
