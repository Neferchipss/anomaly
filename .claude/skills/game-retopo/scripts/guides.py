"""Stage 2 prep for guided auto-quad: paint joint bands (as materials) + a soft density map.

    blender -b --factory-startup -P guides.py -- MESH[::OBJ] --out FILE.blend [--profile character]
        [--rig RIGGED[::OBJ]]  take joints from another rigged mesh in the same space (e.g. the
                               MetaHuman body under a sculpt); default: the mesh's own armature
        [--joints joints.json] or explicit joints: {"name": {"head": [x,y,z], "tail": [x,y,z]}, ...}
        [--band 0.5]           band half-width in limb radii
        [--dense 2.0]          density multiplier at joints / hands / face (red side of the map)

Quad Remesher turns material borders into edge loops, so each band gives two rings across the
joint and the density map packs more rings inside it. Then:
    autoquad_qr.py -- FILE.blend::OBJ --materials --density --sym X
Density map convention (QR): white 1x, red up to 4x smaller quads, cyan 4x bigger. It is smooth
(falloff, not boxes), so quad size changes gradually.
"""
import bpy, os, sys, json, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({"profile": "character", "band": "0.5", "dense": "2.0"})
spec = _lib.args()[0]
HERE = os.path.dirname(os.path.abspath(__file__))
prof = json.load(open(os.path.join(HERE, "..", "profiles", kw["profile"] + ".json")))
_lib.clear_scene()
ob = _lib.load(spec)
me = ob.data
W = np.array(ob.matrix_world)
co = np.array([v.co for v in me.vertices]) @ W[:3, :3].T + W[:3, 3]
diag = float(np.linalg.norm(co.max(0) - co.min(0)))

TWIST = re.compile(r"twist|corr|roll|bend|half|helper|_in_|_out_|bulge|stretch|fwd|bck|up_|dn_", re.I)


def subtree_size(b):
    n, st = 0, [b]
    while st:
        x = st.pop(); n += 1; st.extend(x.children)
    return n


joints = {}  # name -> (head, dir)
if kw.get("joints"):
    for n, j in json.load(open(kw["joints"])).items():
        h, t = np.array(j["head"]), np.array(j["tail"])
        joints[n] = (h, (t - h) / np.linalg.norm(t - h))
else:
    rig_ob = _lib.load(kw["rig"]) if kw.get("rig") else ob
    arm = _lib.armature_of(rig_ob)
    if not arm:
        sys.exit("no armature: pass --rig or --joints")
    AW = np.array(arm.matrix_world)
    for jn, jd in prof.get("joints", {}).items():
        rx = re.compile(jd["bone"], re.I)
        for b in arm.data.bones:
            if not rx.search(b.name) or not b.parent: continue
            kids = [c for c in b.children if not TWIST.search(c.name)]
            nb = max(kids, key=subtree_size) if kids else None
            h = AW[:3, :3] @ np.array(b.head_local) + AW[:3, 3]
            t = AW[:3, :3] @ np.array(nb.head_local if nb else b.tail_local) + AW[:3, 3]
            p = AW[:3, :3] @ np.array(b.parent.head_local) + AW[:3, 3]
            d = (t - h) / np.linalg.norm(t - h) + (h - p) / np.linalg.norm(h - p)
            joints[b.name] = (h, d / np.linalg.norm(d), jn, max(np.linalg.norm(t - h), np.linalg.norm(h - p)),
                              (t - h) / np.linalg.norm(t - h))
    if rig_ob is not ob:
        bpy.data.objects.remove(rig_ob)

# per-joint limb radius from the mesh itself, then bands + density falloff
fc = np.array([p.center for p in me.polygons]) @ W[:3, :3].T + W[:3, 3]
mat_idx = np.zeros(len(me.polygons), int)
dens = np.zeros(len(co))
for k, (name, j) in enumerate(joints.items(), start=1):
    h, d = j[0], j[1]
    seg = j[3] if len(j) > 3 else 0.15 * diag
    rel = co - h; along = rel @ d; radial = np.linalg.norm(rel - np.outer(along, d), axis=1)
    near = (np.abs(along) < 0.08 * seg) & (radial < 0.5 * seg)
    if near.sum() < 8: continue
    r = float(np.percentile(radial[near], 60))
    jd = prof.get("joints", {}).get(j[2], {}) if len(j) > 2 else {}
    off = jd.get("guide_offset", 0.0)          # radii toward the child bone (clean limb cylinder)
    if off:
        h = h + off * r * j[4]; d = j[4]       # ring perpendicular to the child bone
        rel = co - h; along = rel @ d; radial = np.linalg.norm(rel - np.outer(along, d), axis=1)
    relf = fc - h; af = relf @ d; rf = np.linalg.norm(relf - np.outer(af, d), axis=1)
    band = (np.abs(af) <= float(kw["band"]) * r) & (rf < (1.25 if off else 1.6) * r)
    mat_idx[band] = k
    dist = np.sqrt((along / (1.5 * r)) ** 2 + (np.maximum(radial - r, 0) / r) ** 2)
    dens = np.maximum(dens, np.clip(1 - dist, 0, 1))
# materials: 0 = body, k = joint band k
names = ["body"] + list(joints)
me.materials.clear()
for n in names:
    m = bpy.data.materials.get("band_" + n) or bpy.data.materials.new("band_" + n)
    me.materials.append(m)
me.polygons.foreach_set("material_index", mat_idx.astype(np.int32))
# density colour: white -> red by dens (QR: red = smaller quads)
dmax = float(kw["dense"])
lvl = np.clip((dmax - 1) / 3, 0, 1) * dens        # 0..1 of the 1x..4x red range
col = np.ones((len(co), 4)); col[:, 1] = 1 - lvl; col[:, 2] = 1 - lvl
if "density" in me.color_attributes:
    me.color_attributes.remove(me.color_attributes["density"])
ca = me.color_attributes.new("density", 'FLOAT_COLOR', 'POINT')
ca.data.foreach_set("color", col.ravel().astype(np.float32))
me.color_attributes.active_color = ca
me.update()
_lib.save_blend(kw["out"])
print(f"GUIDES {ob.name}: {len(joints)} joint bands ({int((mat_idx > 0).sum())} faces), density up to {dmax}x -> {kw['out']}")
