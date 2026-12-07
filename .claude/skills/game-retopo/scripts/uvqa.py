"""UV quality metrics, shared by grade.py (--only uv) and uv_sheet.py. Import inside Blender.

Conventions the UV scripts write and this module reads:
- face attribute "uv_weight" (FLOAT, FACE): intended linear texel-density multiplier
  (face 2.0, hands 1.5, soles 0.5). Density and stretch are judged against it.
- islands whose UVs sit at u >= 1 are tagged mirror/stack copies (uv_mirror.py): exempt from
  flip, overlap and padding checks (they share texels with their 0-1 partner on purpose).
- texture sets: face attribute "uv_set" (INT, FACE) = set index k, whose islands live in UDIM tile
  1001+k (u in [k, k+1]); object props "uv_sets" (names, comma list) and "uv_set_tex" (sizes).
  Each set is measured on its own in its tile (stretch, density, fill, overlap, padding), the mesh
  result is the worst set; with sets, mirror/stack copies go one row up (v >= 1) instead.
  uv_set_seam_ratio = texel density jump across the seams between sets (length-weighted median).
Stretch: Sander et al. 2001. Per triangle, Jacobian columns Ss, St (3D per UV), singular values
G >= g; L2 = sqrt((G^2+g^2)/2), Linf = G; normalised so a uniform (weighted) layout scores 1.0.
"""
import numpy as np


def _islands(tri_v, tri_l, uv):
    n = len(tri_l)
    parent = np.arange(n)

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]; x = parent[x]
        return x
    ekey = {}
    for i in range(n):
        for k in range(3):
            a, b = tri_v[i, k], tri_v[i, (k + 1) % 3]
            ua, ub = tuple(np.round(uv[tri_l[i, k]], 5)), tuple(np.round(uv[tri_l[i, (k + 1) % 3]], 5))
            key = (min(a, b), max(a, b), *sorted([ua, ub]))
            j = ekey.get(key)
            if j is None:
                ekey[key] = i
            else:
                ra, rb = find(i), find(j)
                if ra != rb: parent[ra] = rb
    isl = np.array([find(i) for i in range(n)])
    _, isl = np.unique(isl, return_inverse=True)
    return isl


def raster(U, isl, tagged, RES):
    """Island-id raster of untagged triangles + overlap count. U in [0,1] UV, shape (T,3,2)."""
    idm = np.zeros((RES, RES), np.int64); over = np.zeros((RES, RES), bool)
    Upx = U * RES - 0.5
    for i in np.where(~tagged)[0]:
        t = Upx[i]; x0, y0 = np.floor(t.min(0)).astype(int); x1, y1 = np.ceil(t.max(0)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, RES - 1), min(y1, RES - 1)
        if x1 < x0 or y1 < y0: continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        (ax, ay), (bx, by), (cx, cy) = t
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-12: continue
        l1 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
        l2 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
        ins = (l1 >= -1e-6) & (l2 >= -1e-6) & (l1 + l2 <= 1 + 1e-6)
        ys, xs = gy[ins], gx[ins]
        clash = (idm[ys, xs] > 0) & (idm[ys, xs] != isl[i] + 1)
        over[ys[clash], xs[clash]] = True
        idm[ys, xs] = isl[i] + 1
    return idm, over


def padding_violations(idm, need):
    bad = np.zeros(idm.shape, bool)
    for dy in range(-need, need + 1):
        for dx in range(-need, need + 1):
            if (dx == 0 and dy == 0) or dx * dx + dy * dy > need * need: continue
            sh = np.roll(np.roll(idm, dy, 0), dx, 1)
            bad |= (idm > 0) & (sh > 0) & (idm != sh)
    return bad


def uv_metrics(ob, co, tex, padding_px, res=512, want_arrays=False):
    """Mesh UV metrics; with texture sets (face attr uv_set) each set is measured in its own tile."""
    me = ob.data
    if "uv_set" not in me.attributes or me.attributes["uv_set"].domain != 'FACE':
        M, D = _metrics(ob, co, tex, padding_px, res, want_arrays)
        D.pop("_dens", None); return M, D
    fs = np.zeros(len(me.polygons), np.int32); me.attributes["uv_set"].data.foreach_get("value", fs)
    names = [x for x in str(ob.get("uv_sets", "")).split(",") if x] or [f"set{k}" for k in range(fs.max() + 1)]
    texs = [int(x) for x in str(ob.get("uv_set_tex", "")).split(",") if x] or [tex] * len(names)
    per, Dall, face_d = {}, {"sets": {}}, np.full(len(me.polygons), np.nan)
    for k in sorted(set(fs.tolist())):
        nm = names[k] if k < len(names) else f"set{k}"; tk = texs[k] if k < len(texs) else tex
        Mk, Dk = _metrics(ob, co, tk, padding_px * tk / tex, res, want_arrays, fmask=fs == k, uoff=float(k), tag_v=True)
        tf, dn = Dk.pop("_dens", (np.zeros(0, int), np.zeros(0)))
        acc = np.bincount(tf, dn + np.log2(tk), len(me.polygons)); cnt = np.bincount(tf, None, len(me.polygons))
        sel = (cnt > 0) & (fs == k); face_d[sel] = acc[sel] / cnt[sel]
        per[nm] = Mk; Dall["sets"][nm] = {"tex": tk, "metrics": Mk, **{x: y for x, y in Dk.items() if x != "_arrays"}}
        if want_arrays: Dall.setdefault("_arrays_sets", {})[nm] = Dk.get("_arrays")
    M = {}
    for key in ("uv_degenerate", "uv_flipped", "uv_hard_not_seam", "uv_islands", "uv_tagged_islands",
                "uv_tiny_islands", "uv_overlap_px512", "uv_padding_violations"):
        M[key] = int(sum(m[key] for m in per.values()))
    for key in ("uv_stretch_L2", "uv_stretch_Linf", "uv_angle_p95", "texel_spread_oct", "uv_area_off_pct", "uv_seam_jump_pct"):
        M[key] = float(max(m[key] for m in per.values()))
    for key in ("uv_fill_pct", "uv_smallest_island_px"):
        M[key] = float(min(m[key] for m in per.values()))
    M["uv_sets"] = len(per)
    # density jump across the seams between sets (px per metre, each set at its own texture size)
    num = []; L = []
    ef = {}
    for p in me.polygons:
        for ei in p.edge_keys: ef.setdefault(ei, []).append(p.index)
    for key, f2 in ef.items():
        if len(f2) == 2 and fs[f2[0]] != fs[f2[1]] and not np.isnan(face_d[f2]).any():
            num.append(abs(face_d[f2[0]] - face_d[f2[1]])); L.append(float(np.linalg.norm(co[key[0]] - co[key[1]])))
    if num:
        o = np.argsort(num); cw = np.cumsum(np.array(L)[o]) / np.sum(L)
        M["uv_set_seam_ratio"] = float(2 ** np.array(num)[o][np.searchsorted(cw, 0.5)])
    Dall["set_px_per_cm"] = {nm: round(m["texel_px_per_cm"], 2) for nm, m in per.items()}
    M["texel_px_per_cm"] = float(min(m["texel_px_per_cm"] for m in per.values()))
    return M, Dall


def _metrics(ob, co, tex, padding_px, res=512, want_arrays=False, fmask=None, uoff=0.0, tag_v=False):
    me = ob.data
    me.calc_loop_triangles()
    uvl = me.uv_layers.active.data
    tri_l = np.array([t.loops for t in me.loop_triangles]); tri_v = np.array([t.vertices for t in me.loop_triangles])
    tri_f = np.array([t.polygon_index for t in me.loop_triangles])
    uv = np.array([d.uv for d in uvl])
    if fmask is not None:
        keep = fmask[tri_f]; tri_l, tri_v, tri_f = tri_l[keep], tri_v[keep], tri_f[keep]
    U = uv[tri_l] - np.array([uoff, 0.0]); P = co[tri_v]
    wf = np.ones(len(me.polygons))
    if "uv_weight" in me.attributes and me.attributes["uv_weight"].domain == 'FACE':
        me.attributes["uv_weight"].data.foreach_get("value", wf)
    w = np.maximum(wf[tri_f], 1e-3)
    s1, t1 = U[:, 0, 0], U[:, 0, 1]; s2, t2 = U[:, 1, 0], U[:, 1, 1]; s3, t3 = U[:, 2, 0], U[:, 2, 1]
    A2s = 0.5 * ((s2 - s1) * (t3 - t1) - (s3 - s1) * (t2 - t1))       # signed UV area
    A3 = 0.5 * np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1)
    isl = _islands(tri_v, tri_l, uv)
    nisl = int(isl.max() + 1) if len(isl) else 0
    # tagged (mirror/stack copies): islands whose UV min u >= 1
    umin = np.full(nisl, np.inf)
    np.minimum.at(umin, isl, U[:, :, 1 if tag_v else 0].min(1))
    tagged = umin[isl] >= 1.0 - 1e-6
    M, D = {}, {}
    ok = (np.abs(A2s) > 1e-14) & (A3 > 1e-14)
    deg_px = np.abs(A2s) * tex * tex < 0.01
    M["uv_degenerate"] = int(np.sum(deg_px & (A3 > 1e-12) & ~tagged))
    sgn = np.sign(np.sum(A2s[~tagged])) or 1.0
    M["uv_flipped"] = int(np.sum((np.sign(A2s) == -sgn) & ok & ~tagged))
    # Sander stretch
    d = 2 * A2s[ok]
    q1, q2, q3 = P[ok, 0], P[ok, 1], P[ok, 2]
    S_s = (q1 * (t2 - t3)[ok, None] + q2 * (t3 - t1)[ok, None] + q3 * (t1 - t2)[ok, None]) / d[:, None]
    S_t = (q1 * (s3 - s2)[ok, None] + q2 * (s1 - s3)[ok, None] + q3 * (s2 - s1)[ok, None]) / d[:, None]
    a = np.sum(S_s * S_s, 1); b = np.sum(S_s * S_t, 1); c = np.sum(S_t * S_t, 1)
    root = np.sqrt(np.maximum((a - c) ** 2 + 4 * b * b, 0))
    G = np.sqrt(np.maximum((a + c + root) / 2, 0)); g = np.sqrt(np.maximum((a + c - root) / 2, 0))
    wo, A = w[ok], A3[ok]
    # normalise: weighted geometric-mean area scale = 1 (density weight w shrinks 3D-per-UV by w)
    lr = np.log2(np.maximum(G * g * wo * wo, 1e-30))
    k = 2 ** (-0.5 * np.sum(A * lr) / A.sum())
    L2t = k * wo * np.sqrt((a + c) / 2); Linf = k * wo * G
    # flipped triangles are counted on their own (uv_flipped); keep them and single near-singular
    # outliers from dominating the mesh-wide mean (cap 10x)
    keep = np.sign(A2s[ok]) == sgn
    M["uv_stretch_L2"] = float(np.sqrt(np.sum(A[keep] * np.minimum(L2t[keep], 10) ** 2) / A[keep].sum()))
    M["uv_stretch_Linf"] = float(np.percentile(Linf, 99.5))
    ang = G / np.maximum(g, 1e-12)
    o = np.argsort(ang); cw = np.cumsum(A[o]) / A.sum()
    M["uv_angle_p95"] = float(ang[o][np.searchsorted(cw, 0.95)])
    # density (octaves), against the weighted target
    dens = -0.5 * np.log2(np.maximum(G * g, 1e-30))          # log2 UV-units per metre (linear)
    dw = dens - np.log2(wo)
    mu = float(np.sum(A * dw) / A.sum())
    M["texel_spread_oct"] = float(np.sqrt(np.sum(A * (dw - mu) ** 2) / A.sum()))
    M["uv_area_off_pct"] = float(100 * np.sum(A[np.abs(dw - mu) > 0.5]) / A.sum())
    M["texel_px_per_cm"] = float(tex * 2 ** mu / 100)        # base (weight 1) density
    # per-island density and seam jumps
    io = isl[ok]
    isl_A = np.bincount(io, A, nisl); isl_d = np.bincount(io, A * dw, nisl) / np.maximum(isl_A, 1e-12)
    face_isl = np.full(len(me.polygons), -1); face_isl[tri_f] = isl
    ef = {}
    for p in me.polygons:
        if fmask is not None and not fmask[p.index]: continue
        for ei in p.edge_keys:
            ef.setdefault(ei, []).append(p.index)
    seam_len = jump_len = 0.0; hard_not_seam = 0
    sharp = None
    if "sharp_edge" in me.attributes:
        sh = np.zeros(len(me.edges), bool); me.attributes["sharp_edge"].data.foreach_get("value", sh)
        # an all-sharp mesh is just flat-shaded (FBX/OBJ imports): no hard-edge intent to check
        sharp = {tuple(sorted(e.vertices)) for e, s in zip(me.edges, sh) if s} if sh.mean() < 0.3 else None
    for key, fs in ef.items():
        if len(fs) != 2: continue
        ia, ib = face_isl[fs[0]], face_isl[fs[1]]
        L = float(np.linalg.norm(co[key[0]] - co[key[1]]))
        if ia != ib:
            seam_len += L
            if 2 ** abs(isl_d[ia] - isl_d[ib]) > 1.2: jump_len += L
        elif sharp is not None and key in sharp:
            hard_not_seam += 1
    M["uv_seam_jump_pct"] = float(100 * jump_len / seam_len) if seam_len else 0.0
    M["uv_hard_not_seam"] = hard_not_seam
    M["uv_islands"] = nisl
    M["uv_tagged_islands"] = int(len(np.unique(isl[tagged])))
    M["uv_fill_pct"] = float(100 * np.abs(A2s[~tagged]).sum())
    # smallest island (short side of its UV bbox, px at tex)
    lo = np.full((nisl, 2), np.inf); hi = np.full((nisl, 2), -np.inf)
    np.minimum.at(lo, isl, U.min(1)); np.maximum.at(hi, isl, U.max(1))
    short = (hi - lo).min(1) * tex
    small_lim = 16 * tex / 2048
    M["uv_tiny_islands"] = int(np.sum(short < small_lim))
    M["uv_smallest_island_px"] = float(short.min()) if nisl else 0.0
    # raster: overlap + padding (at `res`, padding scaled from the texture)
    Uc = np.clip(U, 0, 1)
    idm, over = raster(Uc, isl, tagged, res)
    need = max(1, round(padding_px * res / tex))
    padbad = padding_violations(idm, need)
    M["uv_overlap_px512"] = int(over.sum())
    M["uv_padding_violations"] = int(padbad.sum() // 2)
    D["worst_stretch_faces"] = tri_f[ok][np.argsort(-L2t)[:10]].tolist()
    D["tiny_island_px"] = sorted(short[short < small_lim].round(1).tolist())[:10]
    D["_dens"] = (tri_f[ok], dens)
    if want_arrays:
        D["_arrays"] = dict(U=U, ok=ok, L2t=L2t, dw=dw - mu, idm=idm, over=over, padbad=padbad,
                            isl=isl, tagged=tagged, small=short < small_lim)
    return M, D
