"""Stage 1: clean an AI-generated (Tripo/Hunyuan/Meshy) or scanned mesh before retopology.

    blender -b --factory-startup -P prep_ai.py -- IN[::OBJ] --out FILE.blend
        [--height 2.0]      scale so the mesh is this tall (m); feet to z=0, centred on x/y
        [--min-part 0.002]  delete loose parts smaller than this fraction of total area
        [--merge 0.0001]    merge-by-distance (m)
        [--voxel 0.004]     voxel rebuild (m): watertight, kills self-intersections. 0 = skip.
                            ~1-2 mm faces/hands, 4-8 mm bodies/props; RAM grows fast below 1 mm
        [--smooth 2]        light smoothing passes after the voxel pass
        [--tris 300000]     decimate to this many triangles: evens triangles for the remesher
                            (QR and H22 Quad Remesh both fail on needle triangles)

Writes object "prep" (+ the untouched original "orig", the bake/texture source) to FILE.blend.
Order: normalise -> loose parts -> merge -> voxel -> smooth -> decimate. Garment/body splitting is
a separate step (project-specific colour rules), as is de-lighting the albedo.
"""
import bpy, bmesh, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({"min_part": "0.002", "merge": "0.0001", "voxel": "0", "smooth": "2", "tris": "0"})
spec = _lib.args()[0]
_lib.clear_scene()
src = _lib.load(spec)
_lib.select_only(src)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = np.array([v.co for v in src.data.vertices])
lo, hi = co.min(0), co.max(0)
s = float(kw["height"]) / (hi[2] - lo[2]) if kw.get("height") else 1.0
off = -np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]])
src.data.vertices.foreach_set("co", ((co + off) * s).ravel()); src.data.update()
orig = src.copy(); orig.data = src.data.copy(); orig.name = "orig"
bpy.context.scene.collection.objects.link(orig); orig.hide_render = True
log = [f"scale {s:.4f}"]

bm = bmesh.new(); bm.from_mesh(src.data)
bm.faces.ensure_lookup_table()
total = sum(f.calc_area() for f in bm.faces)
seen, kill = set(), []
for f in bm.faces:
    if f.index in seen: continue
    comp, st = [], [f]; seen.add(f.index)
    while st:
        x = st.pop(); comp.append(x)
        for e in x.edges:
            for g in e.link_faces:
                if g.index not in seen: seen.add(g.index); st.append(g)
    if sum(c.calc_area() for c in comp) < float(kw["min_part"]) * total:
        kill += comp
bmesh.ops.delete(bm, geom=kill, context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=float(kw["merge"]))
bm.to_mesh(src.data); bm.free()
log.append(f"removed {len(kill)} faces in small parts")

if float(kw["voxel"]) > 0:
    src.data.remesh_voxel_size = float(kw["voxel"])
    _lib.select_only(src)
    bpy.ops.object.voxel_remesh()
    log.append(f"voxel {kw['voxel']} m -> {len(src.data.polygons)} faces")
    if int(kw["smooth"]):
        m = src.modifiers.new("sm", 'CORRECTIVE_SMOOTH'); m.iterations = 3 * int(kw["smooth"])
        m.use_only_smooth = True; m.smooth_type = 'LENGTH_WEIGHTED'
        bpy.ops.object.modifier_apply(modifier=m.name)
if int(kw["tris"]) > 0:
    nt = sum(len(p.vertices) - 2 for p in src.data.polygons)
    if nt > int(kw["tris"]):
        m = src.modifiers.new("dec", 'DECIMATE'); m.ratio = int(kw["tris"]) / nt
        bpy.ops.object.modifier_apply(modifier=m.name)
        log.append(f"decimated to {sum(len(p.vertices) - 2 for p in src.data.polygons)} tris")
src.name = "prep"; src.data.name = "prep"
_lib.save_blend(kw["out"])
print(f"PREP {len(src.data.polygons)} faces | " + "; ".join(log) + f" -> {kw['out']} (objects prep, orig)")
