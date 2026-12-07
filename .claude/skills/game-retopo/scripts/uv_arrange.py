"""AAA-style arrangement of one texture set: upright islands, mirrored left/right, centre column.

    blender -b -P uv_arrange.py -- UV.blend[::OBJ] --out FILE.blend [--set body] [--tex 4096] [--pad 8]
        [--flip paw,hoof,hand,foot]   islands turned fingers/toes up (hanging hands point down)

Islands = uv_part parts in the set. Each island: density equalised (UV area / 3D area = weight^2,
weights from face attr uv_weight), stood upright (the 3D up gradient across the island -> +v).
Parts ending in L / R are a mirrored pair: the character's RIGHT side goes in the left band (as if
facing the viewer), its LEFT partner at the mirrored spot. Parts without a side go in the centre
column. Bands are shelf-packed, the band width searched for the best fill; then the block is scaled
into the tile (the set's UDIM tile kept). Island interiors are never changed.
"""
import bpy, os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({"set": "body", "pad": "8", "flip": "paw,hoof,hand,foot"})
_lib.clear_scene()
ob = _lib.load(_lib.args()[0]); me = ob.data
sets = [x for x in str(ob.get("uv_sets", "")).split(",") if x] or [""]
K = sets.index(kw["set"]) if kw["set"] in sets else 0
texs = [int(x) for x in str(ob.get("uv_set_tex", "")).split(",") if x]
TEX = int(kw.get("tex") or (texs[K] if K < len(texs) else 4096)); PAD = int(kw["pad"]) / TEX
pn = [x for x in str(ob.get("uv_part_names", "")).split(",") if x]
nf = len(me.polygons)
fs = np.zeros(nf, np.int32)
if "uv_set" in me.attributes: me.attributes["uv_set"].data.foreach_get("value", fs)
pa = np.zeros(nf, np.int32); me.attributes["uv_part"].data.foreach_get("value", pa)
wf = np.ones(nf)
if "uv_weight" in me.attributes: me.attributes["uv_weight"].data.foreach_get("value", wf)
uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
Wm = np.array(ob.matrix_world)
co = np.array([v.co for v in me.vertices]) @ Wm[:3, :3].T + Wm[:3, 3]
FLIP = tuple(x for x in kw["flip"].split(",") if x)

isl = {}
for p in me.polygons:
    if fs[p.index] != K: continue
    d = isl.setdefault(pn[pa[p.index]] if pa[p.index] < len(pn) else str(pa[p.index]), {"L": [], "A3": 0.0, "Auv": 0.0, "w": []})
    L = list(range(p.loop_start, p.loop_start + p.loop_total)); d["L"] += L
    P = co[list(p.vertices)]; U = uv[L]
    a3 = 0.5 * np.linalg.norm(sum(np.cross(P[i], P[(i + 1) % len(P)]) for i in range(len(P))))
    auv = 0.5 * abs(sum(U[i, 0] * U[(i + 1) % len(U), 1] - U[(i + 1) % len(U), 0] * U[i, 1] for i in range(len(U))))
    d["A3"] += a3; d["Auv"] += auv; d["w"].append(wf[p.index])
lv = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
for n, d in isl.items():
    L = np.array(d["L"]); U = uv[L]; z = co[lv[L], 2]
    w = float(np.mean(d["w"])); k = math.sqrt(d["A3"] * w * w / max(d["Auv"], 1e-12))   # equal density
    g = np.linalg.lstsq(np.c_[U, np.ones(len(L))], z, rcond=None)[0][:2]
    ang = math.atan2(g[0], g[1]) + (math.pi if n.lower().startswith(FLIP) else 0.0)
    c, s = math.cos(ang), math.sin(ang)
    V = (U - U.mean(0)) @ np.array([[c, -s], [s, c]]).T * k
    d.update(L=L, V=V - V.min(0), wh=np.ptp(V, 0))

def side(n): return n[-1] if n[-1] in "LR" and n[:-1] + ("R" if n[-1] == "L" else "L") in isl else ""
centre = [n for n in isl if not side(n)]
right = [n for n in isl if side(n) == "R"]
g = 0.01 * max(d["wh"].max() for d in isl.values())          # gap between islands, scaled with the set

def shelf(names, width):
    """place names into a band of this width; returns {name: (x, y_top)}, height"""
    pos, shelves = {}, []                                    # shelf = [x_used, y_top, height]
    y = 0.0
    for n in sorted(names, key=lambda n: -isl[n]["wh"][1]):
        w, h = isl[n]["wh"]
        if w > width: return None, 1e9
        for sh in shelves:
            if sh[0] + g + w <= width and h <= sh[2]:
                pos[n] = (sh[0] + g, sh[1]); sh[0] += g + w; break
        else:
            pos[n] = (0.0, y); shelves.append([w, y, h]); y += h + g
    return pos, y - g if shelves else 0.0

Wc = max(isl[n]["wh"][0] for n in centre) if centre else 0.0
cpos, ch = shelf(centre, Wc) if centre else ({}, 0.0)
best = None
side_w = max([isl[n]["wh"][0] for n in right] + [0.0])
for Ws in np.linspace(side_w, side_w * 4, 60):
    rpos, rh = shelf(right, Ws)
    if rpos is None: continue
    W = 2 * Ws + Wc + 2 * g; H = max(ch, rh)
    sc = (1 - 2 * PAD) / max(W, H)
    if best is None or sc > best[0]: best = (sc, Ws, rpos, rh, W, H)
sc, Ws, rpos, rh, W, H = best
x0 = PAD + (1 - 2 * PAD - W * sc) / 2; ytop = 1 - PAD - (1 - 2 * PAD - H * sc) / 2
new = uv.copy()
def put(n, x, y_from_top):
    d = isl[n]; w, h = d["wh"]
    new[d["L"]] = d["V"] * sc + np.array([x, ytop - (y_from_top + h) * sc]) + np.array([K, 0.0])
cx0 = x0 + (Ws + g) * sc
for n, (x, y) in cpos.items(): put(n, cx0 + (Wc - isl[n]["wh"][0]) / 2 * sc if len(cpos) and x == 0 else cx0 + x * sc, y)
for n, (x, y) in rpos.items():
    put(n, x0 + x * sc, y)
    m = n[:-1] + "L"; xm = x0 + W * sc - (x + isl[n]["wh"][0]) * sc         # mirrored partner
    put(m, xm + (isl[n]["wh"][0] - isl[m]["wh"][0]) * sc / 2, y)
me.uv_layers.active.data.foreach_set("uv", new.ravel())
_lib.save_blend(kw["out"])
area = sum(d["Auv"] for d in isl.values())
print(f"ARRANGE set {kw['set']}: {len(centre)} centre, {len(right)} mirrored pairs | block {W * sc:.2f} x {H * sc:.2f} "
      f"| band {Ws * sc:.2f} -> {kw['out']}")
