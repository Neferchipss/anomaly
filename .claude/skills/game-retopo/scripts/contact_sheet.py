"""Visual QA, only on a FAIL or when asked: one small PNG (Workbench, wireframe over shaded).

    blender -b --factory-startup -P contact_sheet.py -- MESH[::OBJ] OUT.png [--views front,side,back,34]
        [--size 384] [--focus x,y,z,radius]   close-up on a point (e.g. a grade.py pole location)
        [--mark grade.json]                   red dots on 6-poles / folded quads / worst misses

Tiles are side by side in one image so a review costs one small image read. Read it at its own
size; don't request bigger renders unless a tile is unreadable.
"""
import bpy, os, sys, json, math, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np
from mathutils import Vector

kw = _lib.kwargs({"views": "front,side,back,34", "size": "384"})
a = _lib.args()
_lib.clear_scene()
ob = _lib.load(a[0])
for m in list(ob.modifiers):
    if m.type != 'ARMATURE': ob.modifiers.remove(m)
sc = bpy.context.scene
sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading
sh.light = 'STUDIO'; sh.color_type = 'SINGLE'; sh.single_color = (0.72, 0.74, 0.76)
sh.show_cavity = True
sc.render.resolution_x = sc.render.resolution_y = int(kw["size"])
sc.render.film_transparent = False
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.16, 0.17, 0.18)
wf = ob.modifiers.new("wf", 'WIREFRAME'); wf.thickness = 0.0
# wireframe overlay as a second object
wo = ob.copy(); wo.data = ob.data.copy(); sc.collection.objects.link(wo)
w = wo.modifiers.new("wire", 'WIREFRAME'); ob.modifiers.remove(wf)
co = np.array([ob.matrix_world @ v.co for v in ob.data.vertices])
lo, hi = co.min(0), co.max(0); c = (lo + hi) / 2; R = float(np.linalg.norm(hi - lo)) / 2
w.thickness = R * 0.0025
mat = bpy.data.materials.new("wire"); mat.diffuse_color = (0.05, 0.05, 0.06, 1)
wo.data.materials.clear(); wo.data.materials.append(mat)
sh.color_type = 'MATERIAL'
bm = bpy.data.materials.new("base"); bm.diffuse_color = (0.72, 0.74, 0.76, 1)
ob.data.materials.clear(); ob.data.materials.append(bm)
if kw.get("focus"):
    f = [float(x) for x in kw["focus"].split(",")]; c = np.array(f[:3]); R = f[3]
if kw.get("mark"):
    g = json.load(open(kw["mark"]))["details"]
    pts = [p for p in g.get("fid_worst_points", [])] + [fw[2] for fw in g.get("sj_worst_faces", [])[:5]]
    red = bpy.data.materials.new("red"); red.diffuse_color = (0.9, 0.1, 0.1, 1)
    for p in pts:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=R * 0.015, location=p)
        bpy.context.object.data.materials.append(red)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.1 * R
dirs = {"front": (0, -1, 0), "back": (0, 1, 0), "side": (1, 0, 0), "34": (0.7, -0.7, 0.25), "top": (0, 0, 1)}
tiles = []
tmp = tempfile.mkdtemp()
for v in kw["views"].split(","):
    d = Vector(dirs[v]).normalized()
    cam.location = Vector(c) + d * R * 4
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    p = os.path.join(tmp, v + ".png"); sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(p); s = int(kw["size"])
    tiles.append(np.array(im.pixels[:]).reshape(s, s, 4))
sheet = np.concatenate(tiles, axis=1)
out = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
out.pixels = sheet.ravel(); out.filepath_raw = os.path.abspath(a[1]); out.file_format = 'PNG'; out.save()
print(f"SHEET {len(tiles)} views {sheet.shape[1]}x{sheet.shape[0]} -> {a[1]}")
