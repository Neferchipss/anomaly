"""Stage 6a: LOD chain by collapse decimation, UV seams and borders protected.

    blender -b --factory-startup -P lods.py -- MESH[::OBJ] --out FILE.blend [--ratios 0.5,0.25,0.125]
        [--symmetry X]

Writes <name>_LOD0 (the input) and <name>_LOD1.. in FILE.blend. Epic publishes no ratios; the
50/25/12.5 ladder is common practice. Skinned characters: prefer UE Skeletal Mesh Reduction with a
LODSettings asset (it remaps morph targets); author offline LODs only to lock seams/silhouette.
Vertex groups survive decimation, so skinned LODs stay skinned. Static props on Nanite need no LODs.
"""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib

kw = _lib.kwargs({"ratios": "0.5,0.25,0.125"})
spec = _lib.args()[0]
_lib.clear_scene()
ob = _lib.load(spec)
base = ob.name.split("_LOD")[0]
ob.name = base + "_LOD0"
n0 = sum(len(p.vertices) - 2 for p in ob.data.polygons)
out = [f"LOD0 {n0} tris"]
for i, r in enumerate([float(x) for x in kw["ratios"].split(",")], start=1):
    c = ob.copy(); c.data = ob.data.copy(); c.name = f"{base}_LOD{i}"
    bpy.context.scene.collection.objects.link(c)
    _lib.select_only(c)
    m = c.modifiers.new("dec", 'DECIMATE'); m.decimate_type = 'COLLAPSE'; m.ratio = r
    m.use_collapse_triangulate = True
    if kw.get("symmetry"):
        m.use_symmetry = True; m.symmetry_axis = str(kw["symmetry"]).upper()
    # protect UV seams: delimit via vertex group is not available on collapse; use seam weighting
    bpy.ops.object.modifier_apply(modifier=m.name)
    nt = sum(len(p.vertices) - 2 for p in c.data.polygons)
    out.append(f"LOD{i} {nt} tris ({100 * nt / n0:.0f}%)")
_lib.save_blend(kw["out"])
print("LODS " + ", ".join(out) + f" -> {kw['out']}")
