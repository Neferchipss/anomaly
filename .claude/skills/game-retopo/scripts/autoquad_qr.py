"""Stage 2 (auto-quad, candidate A): Exoside Quad Remesher, headless.

    blender -b --factory-startup -P autoquad_qr.py -- IN[::OBJ] --out DIR [--quads 12000] [--adapt 0.5]
        [--sym X|Y|Z|XZ...] [--density] [--materials] [--hard-edges] [--exact] [--tag a]

--density    use the active colour attribute as a density map (white 1x, red 4x smaller quads, cyan
             4x bigger; density_paint.py writes one). The map MULTIPLIES the target count.
--materials  material borders become edge-loop guides (paint joint bands as materials/face sets).
--sym        mirror axis in the mesh's local space (Blender X = character left/right).
Writes DIR/qr_<tag>.blend (object qr_<tag>) and prints one line. Needs a Quad Remesher licence.
Settings keys come from the add-on's own writer (qr_operators.py): TargetQuadCount,
CurvatureAdaptivness, ExactQuadCount, UseVertexColorMap, UseMaterialIds, UseIndexedNormals,
AutoDetectHardEdges, SymAxis + SymLocal.
"""
import bpy, os, sys, subprocess, time, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib

kw = _lib.kwargs({"quads": "12000", "adapt": "0.5", "tag": "a"})
spec = _lib.args()[0]
OUT = _lib.outdir(kw.get("out") or ".")
TAG = kw["tag"]


def find_engine():
    if os.environ.get("QR_ENGINE"):
        return os.environ["QR_ENGINE"]
    base = os.path.join(os.environ.get("APPDATA", ""), "Blender Foundation", "Blender")
    hits = sorted(glob.glob(os.path.join(base, "*", "scripts", "addons", "**", "xremesh.exe"), recursive=True))
    hits += sorted(glob.glob(os.path.join(base, "*", "extensions", "**", "xremesh.exe"), recursive=True))
    if not hits:
        sys.exit("xremesh.exe not found: set QR_ENGINE to the Quad Remesher engine path")
    return hits[-1]


_lib.clear_scene()
src = _lib.load(spec)
_lib.select_only(src)
work = _lib.outdir(os.path.join(OUT, "qr_work_" + TAG))
fin, fout, prog = (os.path.join(work, n) for n in ("inputMesh.fbx", "retopo.fbx", "progress.txt"))
for f in (fout, prog):
    if os.path.exists(f): os.remove(f)
bpy.ops.export_scene.fbx(filepath=fin, use_selection=True, bake_anim=False, add_leaf_bones=False,
                         object_types={'MESH'}, colors_type='LINEAR')
sym = (kw.get("sym") or "").upper() if isinstance(kw.get("sym"), str) else ""
with open(os.path.join(work, "RetopoSettings.txt"), "w") as f:
    f.write("HostApp=Blender\nHostAppVer=%s\n" % bpy.app.version_string)
    f.write('FileIn="%s"\nFileOut="%s"\nProgressFile="%s"\n' % tuple(p.replace("\\", "/") for p in (fin, fout, prog)))
    f.write("TargetQuadCount=%d\nCurvatureAdaptivness=%s\nExactQuadCount=%d\n"
            % (int(kw["quads"]), kw["adapt"], 1 if kw.get("exact") else 0))
    f.write("UseVertexColorMap=%s\nUseMaterialIds=%d\nUseIndexedNormals=0\nAutoDetectHardEdges=%d\n"
            % (bool(kw.get("density")), 1 if kw.get("materials") else 0, 1 if kw.get("hard_edges") else 0))
    if sym:
        f.write("SymAxis=%s\nSymLocal=1\n" % sym)
t0 = time.time()
rc = subprocess.Popen([find_engine(), "-s", os.path.join(work, "RetopoSettings.txt")]).wait()
if not os.path.exists(fout):
    tail = open(prog).read().strip()[-300:] if os.path.exists(prog) else "no progress file"
    sys.exit(f"QR failed (exit {rc}): {tail}  - licence? needle triangles? run prep first")
before = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=fout)
new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
new.name = new.data.name = "qr_" + TAG
bpy.data.objects.remove(src)
q = sum(1 for p in new.data.polygons if len(p.vertices) == 4)
_lib.save_blend(os.path.join(OUT, f"qr_{TAG}.blend"))
print(f"QR qr_{TAG}: {len(new.data.polygons)} faces ({q} quads) in {time.time() - t0:.0f}s -> {OUT}\\qr_{TAG}.blend")
