"""Stage 0: one-screen summary of a mesh, for routing and prep decisions.

    blender -b -P inspect_mesh.py -- FILE[::OBJECT] [--list]

Prints: faces by type, verts, loose parts, non-manifold/boundary edges, height (m) and feet-z,
facing guess, UV layers, materials (+ alpha), armature (bones, max influences), shape keys.
--list prints every object in the file instead.
"""
import bpy, bmesh, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({})
spec = _lib.args()[0]
_lib.clear_scene()
if kw.get("list"):
    f, _ = _lib.split_spec(spec)
    if f.lower().endswith(".blend"):
        with bpy.data.libraries.load(os.path.abspath(f)) as (src, dst):
            print("objects:", src.objects)
    else:
        _lib.EXT_IMPORT[os.path.splitext(f)[1].lower()](os.path.abspath(f))
        for o in bpy.data.objects:
            print(o.type, o.name, len(o.data.polygons) if o.type == 'MESH' else "")
    sys.exit(0)

ob = _lib.load(spec)
me = ob.data
bm = bmesh.new(); bm.from_mesh(me)
sides = np.array([len(f.verts) for f in bm.faces])
nm = sum(1 for e in bm.edges if not e.is_manifold and not e.is_boundary)
bd = sum(1 for e in bm.edges if e.is_boundary)
# loose parts
bm.verts.ensure_lookup_table()
seen, parts = set(), 0
for v in bm.verts:
    if v.index in seen: continue
    parts += 1; stack = [v]; seen.add(v.index)
    while stack:
        x = stack.pop()
        for e in x.link_edges:
            y = e.other_vert(x)
            if y.index not in seen: seen.add(y.index); stack.append(y)
co = np.array([ob.matrix_world @ v.co for v in me.vertices])
lo, hi = co.min(0), co.max(0)
arm = _lib.armature_of(ob)
infl = ""
if arm and ob.vertex_groups:
    n = [sum(1 for g in v.groups if g.weight > 1e-4) for v in me.vertices]
    infl = f", max influences/vert {max(n)}"
mats = []
for m in me.materials:
    if m is None: continue
    bm_ = getattr(m, "surface_render_method", "") or getattr(m, "blend_method", "")
    mats.append(f"{m.name}({bm_})")
print(f"{ob.name}: {len(sides)} faces = {np.sum(sides==3)} tris / {np.sum(sides==4)} quads / {np.sum(sides>4)} ngons; {len(me.vertices)} verts; {parts} loose parts")
print(f"edges: {nm} non-manifold, {bd} boundary | size {hi-lo} m, height {hi[2]-lo[2]:.3f}, feet z {lo[2]:.3f}")
print(f"UV layers {[u.name for u in me.uv_layers]} | materials {mats[:8]}{' ...' if len(mats) > 8 else ''}")
print(f"armature: {arm.name + ' (' + str(len(arm.data.bones)) + ' bones)' if arm else 'none'}{infl} | shape keys {len(me.shape_keys.key_blocks) if me.shape_keys else 0}")
