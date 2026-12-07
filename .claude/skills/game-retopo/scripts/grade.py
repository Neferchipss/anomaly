"""Stage 5: grade a retopology against a profile. Prints a short verdict; full data -> JSON.

    blender -b --factory-startup -P grade.py -- MESH[::OBJ] --profile character
        [--source HI[::OBJ]]        fidelity: two-sided distance to the original surface
        [--archetype FILE[::OBJ]]   MetaHuman-style exact topology match
        [--reference REF[::OBJ]]    rigged reference (same skeleton): deformation scored as delta vs it
        [--pose-axes XZ]            bone-local axes to bend each joint around (default XZ: both)
        [--only topology,joints]     run a subset (topology always runs)
        [--out DIR]                 default <mesh dir>/<name>_qa
        [--tex 2048]                texture size the UV padding check assumes

Read .blend/.fbx/.obj, not .glb: glTF stores triangles only, so quads/poles read wrong.
Joint and deformation checks run only when the mesh has an armature + weights
(skin_transfer.py gives a retopo the weights of a rigged source first).
Thresholds and the reason for each live in ../profiles/<profile>.json.
"""
import bpy, bmesh, os, sys, json, re, math, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np
from mathutils import Vector, Quaternion, Matrix
from mathutils.bvhtree import BVHTree

T0 = time.time()
kw = _lib.kwargs({"profile": "character", "pose_axes": "XZ", "tex": "2048"})
spec = _lib.args()[0]
HERE = os.path.dirname(os.path.abspath(__file__))
prof = json.load(open(os.path.join(HERE, "..", "profiles", kw["profile"] + ".json")))
TH = prof["checks"]
f_, o_ = _lib.split_spec(spec)
name = o_ or os.path.splitext(os.path.basename(f_))[0]
OUT = _lib.outdir(kw.get("out") or os.path.join(os.path.dirname(os.path.abspath(f_)), name + "_qa"))

_lib.clear_scene()
ob = _lib.load(spec)
arm = _lib.armature_of(ob)
me = ob.data
ONLY = set((kw.get("only") or "topology,fidelity,skin,joints,deform,uv").split(","))
R = {"mesh": spec, "profile": kw["profile"], "metrics": {}, "details": {}}
M = R["metrics"]

# ---------------------------------------------------------------- topology
bm = bmesh.new(); bm.from_mesh(me)
bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table(); bm.faces.ensure_lookup_table()
W = np.array(ob.matrix_world)
co = np.array([v.co for v in bm.verts]) @ W[:3, :3].T + W[:3, 3]
sides = np.array([len(f.verts) for f in bm.faces])
nf = len(sides)
M["ngons"] = int(np.sum(sides > 4))
M["tris"] = int(np.sum(sides == 3))
M["quad_ratio"] = float(np.mean(sides == 4)) if nf else 0.0
interior = np.array([not v.is_boundary for v in bm.verts])
val = np.array([len(v.link_edges) for v in bm.verts])
M["valence6plus"] = int(np.sum((val >= 6) & interior))
M["irregular_pct"] = float(100 * np.mean(val[interior] != 4)) if interior.any() else 0.0
M["non_manifold_edges"] = sum(1 for e in bm.edges if not e.is_manifold and not e.is_boundary)
M["flipped_edges"] = sum(1 for e in bm.edges if e.is_manifold and not e.is_contiguous)
M["boundary_edges"] = sum(1 for e in bm.edges if e.is_boundary)
areas = np.array([f.calc_area() for f in bm.faces])
diag = float(np.linalg.norm(co.max(0) - co.min(0)))
M["degenerate_faces"] = int(np.sum(areas < (diag * 1e-5) ** 2))
M["loose_verts"] = sum(1 for v in bm.verts if not v.link_edges)
# loose parts
lab = -np.ones(len(bm.verts), int); parts = 0
for v in bm.verts:
    if lab[v.index] >= 0: continue
    stack = [v]; lab[v.index] = parts
    while stack:
        x = stack.pop()
        for e in x.link_edges:
            y = e.other_vert(x)
            if lab[y.index] < 0: lab[y.index] = parts; stack.append(y)
    parts += 1
M["loose_parts"] = parts
el = np.array([e.calc_length() for e in bm.edges]) * float(np.cbrt(abs(np.linalg.det(W[:3, :3]))))
M["edge_length_cv"] = float(el.std() / el.mean()) if len(el) else 0.0

# scaled Jacobian per quad (min over corners); <0 = folded/inverted corner
sj, sj_f = [], []
for f in bm.faces:
    if len(f.verts) != 4: continue
    sj_f.append(f.index)
    n = f.normal; vs = [l.vert.co for l in f.loops]; m = 1.0
    for i in range(4):
        a = vs[(i + 1) % 4] - vs[i]; b = vs[i - 1] - vs[i]
        la, lb = a.length, b.length
        if la < 1e-12 or lb < 1e-12: m = -1.0; break
        m = min(m, a.cross(b).dot(n) / (la * lb))
    sj.append(m)
sj = np.array(sj) if sj else np.array([1.0])
M["sj_min"] = float(sj.min()); M["sj_p5"] = float(np.percentile(sj, 5))
M["sj_inverted"] = int(np.sum(sj < -0.1))
M["sj_inverted_pct"] = float(100 * np.mean(sj < -0.1))
R["details"]["sj_worst_faces"] = [[int(sj_f[i]), round(float(sj[i]), 3), np.round(co[[v.index for v in bm.faces[sj_f[i]].verts]].mean(0), 3).tolist()] for i in np.argsort(sj)[:10]] if sj_f else []

# ---------------------------------------------------------------- archetype identity
if kw.get("archetype"):
    ob_a = _lib.load(kw["archetype"])
    ea = {tuple(sorted(e.vertices)) for e in ob_a.data.edges}
    eb = {tuple(sorted(e.vertices)) for e in me.edges}
    M["archetype_mismatch"] = int(len(ea ^ eb) + abs(len(ob_a.data.vertices) - len(me.vertices)))
    bpy.data.objects.remove(ob_a)

# ---------------------------------------------------------------- fidelity
def tri_arrays(o):
    dg = bpy.context.evaluated_depsgraph_get()
    e = o.evaluated_get(dg); m = e.to_mesh()
    m.calc_loop_triangles()
    v = np.array([x.co for x in m.vertices]); Wm = np.array(o.matrix_world)
    v = v @ Wm[:3, :3].T + Wm[:3, 3]
    t = np.array([x.vertices for x in m.loop_triangles])
    e.to_mesh_clear()
    return v, t

def sample(v, t, n, rng):
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    ar = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
    i = rng.choice(len(t), n, p=ar / ar.sum())
    r1, r2 = rng.random(n), rng.random(n); s = np.sqrt(r1)
    return (1 - s)[:, None] * a[i] + (s * (1 - r2))[:, None] * b[i] + (s * r2)[:, None] * c[i]

def dists(pts, v, t):
    bvh = BVHTree.FromPolygons([tuple(x) for x in v], [tuple(x) for x in t])
    return np.array([bvh.find_nearest(Vector(p))[3] or 0.0 for p in pts])

if kw.get("source") and "fidelity" in ONLY:
    src = _lib.load(kw["source"])
    rng = np.random.default_rng(1)
    vs, ts = tri_arrays(src); vr, tr = tri_arrays(ob)
    N = 40000
    d_sr = dists(sample(vs, ts, N, rng), vr, tr)   # source -> retopo: missed detail
    d_rs = dists(sample(vr, tr, N, rng), vs, ts)   # retopo -> source: floating geometry
    M["fid_mean_pct"] = float(100 * max(d_sr.mean(), d_rs.mean()) / diag)
    M["fid_max_pct"] = float(100 * max(d_sr.max(), d_rs.max()) / diag)
    M["fid_p99_pct"] = float(100 * max(np.percentile(d_sr, 99), np.percentile(d_rs, 99)) / diag)
    # where the worst misses are (for the fix loop)
    pts = sample(vs, ts, 4000, np.random.default_rng(2)); d = dists(pts, vr, tr)
    R["details"]["fid_worst_points"] = pts[np.argsort(-d)[:10]].round(4).tolist()
    bpy.data.objects.remove(src)

# ---------------------------------------------------------------- skin weights
gi_name = {g.index: g.name for g in ob.vertex_groups}
deform_bones = set(b.name for b in arm.data.bones if b.use_deform) if arm else set()
if arm and ob.vertex_groups:
    nin, bad_sum, unweighted = [], 0, 0
    for v in me.vertices:
        ws = [g.weight for g in v.groups if g.weight > 1e-4 and gi_name.get(g.group) in deform_bones]
        nin.append(len(ws)); s = sum(ws)
        if s == 0: unweighted += 1
        elif abs(s - 1) > 1e-3: bad_sum += 1
    M["max_influences"] = int(max(nin)); M["weights_not_normalised"] = bad_sum; M["unweighted_verts"] = unweighted

# ---------------------------------------------------------------- joints: loops + poles in bands
JOINTS = prof.get("joints", {})

def find_bone(pattern):
    rx = re.compile(pattern, re.I)
    hits = [b for b in arm.data.bones if rx.search(b.name)]
    weighted = [b for b in hits if b.name in ob.vertex_groups]
    return (weighted or hits)

def subtree(b):
    out, st = [], [b]
    while st:
        x = st.pop(); out.append(x.name); st.extend(x.children)
    return out

TWIST = re.compile(r"twist|corr|roll|bend|half|helper|_in_|_out_|bulge|stretch|fwd|bck|up_|dn_", re.I)

def region_names(b, mode):
    """Bones whose weights count as 'this limb' around joint b (head of b)."""
    if mode == "child":
        return subtree(b) + [b.parent.name]
    out = [b.parent.name]
    for c in b.parent.children:
        if c == b or TWIST.search(c.name):
            out += subtree(c)
    return out

def next_bone(b):
    """Main chain child (largest non-twist subtree), for the true joint-to-joint direction."""
    kids = [c for c in b.children if not TWIST.search(c.name)]
    return max(kids, key=lambda c: len(subtree(c))) if kids else None

def trace_loops():
    """Closed edge loops through valence-4 interior verts. Returns list of vert-index arrays."""
    seen = np.zeros(len(bm.edges), bool); loops = []
    for e0 in bm.edges:
        if seen[e0.index] or len(e0.link_faces) != 2: continue
        ring = [e0]; seen[e0.index] = True; closed = False
        v, e = e0.verts[1], e0
        for _ in range(20000):
            if v.is_boundary or len(v.link_edges) != 4: break
            fs = set(e.link_faces)
            nxt = [x for x in v.link_edges if x is not e and not (set(x.link_faces) & fs)]
            if len(nxt) != 1: break
            e = nxt[0]
            if e is e0: closed = True; break
            if seen[e.index]: break
            seen[e.index] = True; ring.append(e); v = e.other_vert(v)
        if closed:
            loops.append(np.unique([x.verts[0].index for x in ring] + [x.verts[1].index for x in ring]))
    return loops

if arm and JOINTS and ob.vertex_groups and "joints" in ONLY:
    wmat = np.zeros((len(me.vertices), len(ob.vertex_groups)), np.float32)
    for v in me.vertices:
        for g in v.groups: wmat[v.index, g.group] = g.weight
    gidx = {g.name: g.index for g in ob.vertex_groups}
    AW = np.array(arm.matrix_world)
    loops = trace_loops()
    lc = [co[l] for l in loops]
    R["details"]["closed_loops"] = len(loops)
    jres = {}
    for jn, jd in JOINTS.items():
        for b in find_bone(jd["bone"]):
            if not b.parent: continue
            head = AW[:3, :3] @ np.array(b.head_local) + AW[:3, 3]
            nb = next_bone(b)
            tail = AW[:3, :3] @ np.array((nb.head_local if nb else b.tail_local)) + AW[:3, 3]
            ph = AW[:3, :3] @ np.array(b.parent.head_local) + AW[:3, 3]
            seg = max(np.linalg.norm(tail - head), np.linalg.norm(head - ph))
            dc = (tail - head) / (np.linalg.norm(tail - head) + 1e-9)
            dp = (head - ph) / (np.linalg.norm(head - ph) + 1e-9)
            ax = dc + dp; ax /= np.linalg.norm(ax) + 1e-9
            names = region_names(b, jd.get("region"))
            cols = [gidx[n] for n in names if n in gidx]
            inreg = wmat[:, cols].sum(1) >= 0.5 if cols else np.zeros(len(co), bool)
            rel = co - head; along = rel @ ax
            radial = np.linalg.norm(rel - np.outer(along, ax), axis=1)
            near = inreg & (np.abs(along) < 0.08 * seg) & (radial < 0.5 * seg)
            if near.sum() < 8:
                R["details"].setdefault("joints_skipped", {})[b.name] = f"{int(near.sum())} verts near joint (seg {seg:.3f} m, region {int(inreg.sum())})"
                continue
            r = float(np.percentile(radial[near], 60))
            band = jd.get("band", 1.0) * r
            inband = inreg & (np.abs(along) <= band) & (radial < 2.5 * r)
            # loops encircling the limb inside the band
            cnt, offs, rej = 0, [], {"region": 0, "tilt": 0, "radius": 0}
            for l, p in zip(loops, lc):
                c = p.mean(0); off = float((c - head) @ ax)
                if abs(off) > band or np.linalg.norm(c - head) > 3 * r: continue
                if inreg[l].mean() < 0.75: rej["region"] += 1; continue
                u, s_, vt = np.linalg.svd(p - c, full_matrices=False)
                if abs(vt[2] @ ax) < 0.7: rej["tilt"] += 1; continue
                rr = np.linalg.norm((p - head) - np.outer((p - head) @ ax, ax), axis=1).mean()
                if not (0.4 * r < rr < 2.2 * r): rej["radius"] += 1; continue
                cnt += 1; offs.append(round(off / r, 2))
            poles = np.where(inband & interior & (val != 4))[0]
            jres[b.name] = {"joint": jn, "loops": cnt, "loop_offsets_r": sorted(offs), "radius_m": round(r, 4),
                            "poles_in_band": int(len(poles)), "val6_in_band": int(np.sum(val[poles] >= 6)),
                            "min_loops": jd.get("min_loops", 3), "rejected": rej, "pole_vert_ids": poles[:10].tolist()}
    R["details"]["joints"] = jres
    if jres:
        M["joint_loops_short"] = sum(1 for j in jres.values() if j["loops"] < j["min_loops"])
        M["joint_poles"] = sum(j["poles_in_band"] for j in jres.values() if JOINTS[j["joint"]].get("poles", True))
        M["joint_val6"] = sum(j["val6_in_band"] for j in jres.values())

# ---------------------------------------------------------------- deformation test
def posed_coords(o):
    dg = bpy.context.evaluated_depsgraph_get(); dg.update()
    e = o.evaluated_get(dg); m = e.to_mesh()
    Wm = np.array(o.matrix_world)
    v = np.array([x.co for x in m.vertices]) @ Wm[:3, :3].T + Wm[:3, 3]
    e.to_mesh_clear(); return v

def face_areas_normals(v, faces):
    A, N = np.zeros(len(faces)), np.zeros((len(faces), 3))
    for i, f in enumerate(faces):
        p = v[f]; c = np.zeros(3)
        for k in range(len(f)): c += np.cross(p[k], p[(k + 1) % len(f)])
        A[i] = 0.5 * np.linalg.norm(c); N[i] = c / (np.linalg.norm(c) + 1e-12)
    return A, N

def deform_scores(o, a, joints_list, axes):
    """Bend each joint; return {bone/axis: {radius_ratio_p10, area_min, area_max, folded}}."""
    faces = [list(p.vertices) for p in o.data.polygons]
    wm = {}
    gid = {g.name: g.index for g in o.vertex_groups}
    for v in o.data.vertices:
        for g in v.groups: wm.setdefault(g.group, {})[v.index] = g.weight
    for pb in a.pose.bones:
        pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0); pb.scale = (1, 1, 1)
    rest = posed_coords(o)
    A0, N0 = face_areas_normals(rest, faces)
    out = {}
    for bname, ang, region in joints_list:
        pb = a.pose.bones[bname]; b = pb.bone
        names = region_names(b, region)
        reg = np.zeros(len(rest))
        for n in names:
            for vi, w in wm.get(gid.get(n, -1), {}).items(): reg[vi] += w
        reg = reg >= 0.5
        AW = np.array(a.matrix_world)
        head = AW[:3, :3] @ np.array(b.head_local) + AW[:3, 3]
        nb = next_bone(b)
        tail = AW[:3, :3] @ np.array((nb.head_local if nb else b.tail_local)) + AW[:3, 3]
        ph = AW[:3, :3] @ np.array(b.parent.head_local) + AW[:3, 3]
        def seg_dist(p, s0, s1):
            d = s1 - s0; t = np.clip(((p - s0) @ d) / (d @ d + 1e-12), 0, 1)
            return np.linalg.norm(p - (s0 + np.outer(t, d)), axis=1)
        r_rest = np.minimum(seg_dist(rest, ph, head), seg_dist(rest, head, tail))
        r_med = np.median(r_rest[reg]) if reg.any() else 0
        band = reg & (np.linalg.norm(rest - head, axis=1) < 2.0 * max(r_med, 1e-3))
        if band.sum() < 8: continue
        fband = np.array([band[f].all() for f in faces])
        for axn in axes:
            axis = {"X": (1, 0, 0), "Y": (0, 1, 0), "Z": (0, 0, 1)}[axn]
            pb.rotation_quaternion = Quaternion(axis, math.radians(ang))
            bpy.context.view_layer.update()
            pv = posed_coords(o)
            # posed bone segment: tail moves with the pose; parent segment stays
            ptail = np.array(a.matrix_world @ (a.pose.bones[nb.name].head if nb else pb.tail))
            r_pose = np.minimum(seg_dist(pv, ph, head), seg_dist(pv, head, ptail))
            ratio = r_pose[band] / np.maximum(r_rest[band], 1e-6)
            A1, N1 = face_areas_normals(pv, faces)
            ar = A1[fband] / np.maximum(A0[fband], 1e-12)
            # folded: posed normal points against its neighbours' average direction
            folded = 0
            if fband.any():
                fi = np.where(fband)[0]
                vn = np.zeros((len(pv), 3))
                for i in fi:
                    for vi in faces[i]: vn[vi] += N1[i] * A1[i]
                for i in fi:
                    m = vn[faces[i]].sum(0)
                    if N1[i] @ m < 0: folded += 1
            out[f"{bname}/{axn}{ang}"] = {"radius_ratio_p10": float(np.percentile(ratio, 10)),
                                          "area_min": float(ar.min()) if len(ar) else 1.0,
                                          "area_max": float(ar.max()) if len(ar) else 1.0,
                                          "folded": int(folded)}
            pb.rotation_quaternion = (1, 0, 0, 0)
        bpy.context.view_layer.update()
    return out

if arm and JOINTS and ob.vertex_groups and R["details"].get("joints") and "deform" in ONLY:
    jl = []
    for bname, j in R["details"]["joints"].items():
        jd = JOINTS[j["joint"]]
        if jd.get("bend"): jl.append((bname, jd["bend"], jd.get("region")))
    axes = list(kw["pose_axes"])
    d = deform_scores(ob, arm, jl, axes)
    if kw.get("reference"):
        ref = _lib.load(kw["reference"]); ra = _lib.armature_of(ref)
        dr = deform_scores(ref, ra, [x for x in jl if x[0] in ra.pose.bones], axes)
        for k, v in d.items():
            if k in dr:
                v["vs_ref_radius"] = v["radius_ratio_p10"] - dr[k]["radius_ratio_p10"]
                v["vs_ref_folded"] = v["folded"] - dr[k]["folded"]
    R["details"]["deform"] = d
    if d:
        M["deform_radius_p10_min"] = min(v["radius_ratio_p10"] for v in d.values())
        M["deform_area_min"] = min(v["area_min"] for v in d.values())
        M["deform_area_max"] = max(v["area_max"] for v in d.values())
        M["deform_folded"] = sum(v["folded"] for v in d.values())
        if kw.get("reference"):
            M["deform_vs_ref_radius_min"] = min(v.get("vs_ref_radius", 0) for v in d.values())
            M["deform_vs_ref_folded"] = sum(max(0, v.get("vs_ref_folded", 0)) for v in d.values())

# ---------------------------------------------------------------- UVs (uvqa.py)
if me.uv_layers and "uv" in ONLY:
    import uvqa
    tex = int(kw["tex"])
    um, ud = uvqa.uv_metrics(ob, co, tex, prof.get("padding_px", {}).get(str(tex), 8))
    M.update(um); R["details"]["uv"] = ud

# ---------------------------------------------------------------- verdict
rows = []
for k, v in M.items():
    t = TH.get(k)
    if not t: continue
    d = t.get("dir", "max")
    lvl = "PASS"
    for level in ("fail", "warn"):
        if level in t and ((d == "max" and v > t[level]) or (d == "min" and v < t[level])):
            lvl = level.upper(); break
    rows.append((lvl, k, v, t.get("fail", t.get("warn")), d))
R["rows"] = [dict(level=a, metric=b, value=c, limit=e, dir=f) for a, b, c, e, f in rows]
_lib.dump(os.path.join(OUT, "grade.json"), R)
nfail = sum(1 for r in rows if r[0] == "FAIL"); nwarn = sum(1 for r in rows if r[0] == "WARN")
verdict = "FAIL" if nfail else ("WARN" if nwarn else "PASS")
print(f"GRADE {verdict}: {nfail} fail / {nwarn} warn / {len(rows) - nfail - nwarn} pass  ({name}, {kw['profile']}, {time.time() - T0:.0f}s) -> {OUT}\\grade.json")
print(f"  {nf} faces, quads {M['quad_ratio']:.3f}, irregular {M['irregular_pct']:.1f}%, SJ p5 {M['sj_p5']:.2f}"
      + (f", fidelity mean {M['fid_mean_pct']:.3f}% max {M['fid_max_pct']:.2f}%" if "fid_mean_pct" in M else ""))
shown = 0
for lvl, k, v, lim, d in sorted(rows, key=lambda r: r[0] != "FAIL"):
    if lvl == "PASS" or shown >= 8: continue
    shown += 1
    print(f"  {lvl} {k} = {v:.4g} (limit {'<=' if d == 'max' else '>='} {lim}) - {TH[k].get('why', '')[:70]}")
J = R["details"].get("joints", {})
bad = [f"{b}:{j['loops']}L/{j['poles_in_band']}P" for b, j in J.items() if j["loops"] < j["min_loops"] or j["val6_in_band"]]
if bad: print("  joints short/6-pole:", ", ".join(bad[:8]))
