"""UV check sheet, only on a FAIL or when asked: one PNG, tiles side by side (3 UV tiles per texture set).

    blender -b --factory-startup -P uv_sheet.py -- MESH[::OBJ] OUT.png [--tex 2048] [--size 384]
        [--views front,34]

Tiles: 3D checker (front, three-quarter) | UV stretch (Sander L2: white 1.0 -> red 2.0+) |
UV density vs weighted target (blue -1 octave, white on target, red +1) | UV mask (grey islands,
red = closer than the padding, magenta = overlap, blue = tiny island, yellow = flipped).
Colours follow Maya's convention (blue compressed, red stretched).
"""
import bpy, os, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib, uvqa
import numpy as np
from mathutils import Vector

kw = _lib.kwargs({"tex": "2048", "size": "384", "views": "front,34"})
a = _lib.args()
S = int(kw["size"])
_lib.clear_scene()
ob = _lib.load(a[0])
for m in list(ob.modifiers):
    if m.type != 'ARMATURE': ob.modifiers.remove(m)
W = np.array(ob.matrix_world)
co = np.array([v.co for v in ob.data.vertices]) @ W[:3, :3].T + W[:3, 3]
M, D = uvqa.uv_metrics(ob, co, int(kw["tex"]), 8, res=S, want_arrays=True)
AS = D.get("_arrays_sets") or {"": D["_arrays"]}   # texture sets: one row of UV tiles per set

def paint(U, col, mask):
    img = np.zeros((S, S, 3)) + 0.12
    Upx = np.clip(U, 0, 1) * S - 0.5
    for i in np.where(mask)[0]:
        t = Upx[i]; x0, y0 = np.floor(t.min(0)).astype(int); x1, y1 = np.ceil(t.max(0)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, S - 1), min(y1, S - 1)
        if x1 < x0 or y1 < y0: continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        (ax, ay), (bx, by), (cx, cy) = t
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-12: continue
        l1 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
        l2 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
        ins = (l1 >= -0.02) & (l2 >= -0.02) & (l1 + l2 <= 1.02)
        img[gy[ins], gx[ins]] = col[i]
    return img

def ramp(x):   # -1 blue, 0 white, +1 red
    x = np.clip(x, -1, 1)[:, None]
    return np.where(x < 0, (1 + x) * np.array([1, 1, 1]) + (-x) * np.array([0.15, 0.35, 1.0]),
                    (1 - x) * np.array([1, 1, 1]) + x * np.array([1.0, 0.15, 0.1]))

def uv_tiles(A):
    U, ok = A["U"], A["ok"]
    nt = len(U)
    st = np.ones(nt); st[ok] = A["L2t"]
    dn = np.zeros(nt); dn[ok] = A["dw"]
    t_stretch = paint(U, ramp(np.clip(st - 1, 0, 1)), np.ones(nt, bool))
    t_density = paint(U, ramp(dn), np.ones(nt, bool))
    mask_col = np.tile([0.55, 0.55, 0.58], (nt, 1))
    mask_col[A["small"][A["isl"]]] = [0.2, 0.4, 1.0]
    sgn = np.sign(np.sum(np.where(ok, 1, 0)))
    t_mask = paint(U, mask_col, ~A["tagged"])
    pb = np.kron(A["padbad"], np.ones((1, 1), bool)); ov = A["over"]
    t_mask[pb[:S, :S]] = [1.0, 0.1, 0.1]; t_mask[ov[:S, :S]] = [1.0, 0.0, 1.0]
    # flipped triangles in yellow
    A2 = (U[:, 1, 0] - U[:, 0, 0]) * (U[:, 2, 1] - U[:, 0, 1]) - (U[:, 2, 0] - U[:, 0, 0]) * (U[:, 1, 1] - U[:, 0, 1])
    flip = (np.sign(A2) == -np.sign(A2.sum())) & (A2 != 0) & ~A["tagged"]
    if flip.any():
        fl = paint(U, np.tile([1, 0.9, 0.1], (nt, 1)), flip); sel = (fl != 0.12).any(2); t_mask[sel] = fl[sel]
    return [t_stretch, t_density, t_mask]


# 3D checker renders (Workbench, texture colour)
n = 16; yy, xx = np.mgrid[0:512, 0:512] // (512 // n)
chk = ((xx + yy) % 2).astype(float)
img = np.zeros((512, 512, 4)); img[..., 3] = 1
hue = np.stack([0.55 + 0.4 * xx / n, 0.5 + 0.3 * yy / n, 0.9 - 0.4 * xx / n], -1)
img[..., :3] = np.where(chk[..., None] > 0, hue, 0.15)
im = bpy.data.images.new("chk", 512, 512); im.pixels = img.ravel()
mat = bpy.data.materials.new("chk"); mat.use_nodes = True
tn = mat.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = im; tn.interpolation = 'Closest'
mat.node_tree.links.new(tn.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs[0])
ob.data.materials.clear(); ob.data.materials.append(mat)
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'TEXTURE'
sc.render.resolution_x = sc.render.resolution_y = S
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.16, 0.16, 0.18)
lo, hi = co.min(0), co.max(0); c = (lo + hi) / 2; R = float(np.linalg.norm(hi - lo)) / 2
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.1 * R
dirs = {"front": (0, -1, 0), "back": (0, 1, 0), "side": (1, 0, 0), "34": (0.7, -0.7, 0.25)}
tiles, tmp = [], tempfile.mkdtemp()
for v in kw["views"].split(","):
    d = Vector(dirs[v]).normalized(); cam.location = Vector(c) + d * R * 4
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    p = os.path.join(tmp, v + ".png"); sc.render.filepath = p; bpy.ops.render.render(write_still=True)
    r = bpy.data.images.load(p); tiles.append(np.array(r.pixels[:]).reshape(S, S, 4)[..., :3])
for nm_, A in AS.items():
    for t in uv_tiles(A):
        tiles.append(t)  # UV tiles: row 0 = v 0 (bottom), same as Blender image pixels; per set in order
sheet = np.concatenate(tiles, axis=1)
out = bpy.data.images.new("sheet", sheet.shape[1], S)
rgba = np.concatenate([sheet, np.ones((S, sheet.shape[1], 1))], -1)
out.pixels = rgba.ravel(); out.filepath_raw = os.path.abspath(a[1]); out.file_format = 'PNG'; out.save()
print(f"UVSHEET {len(tiles)} tiles {sheet.shape[1]}x{S} | L2 {M['uv_stretch_L2']:.3f}, spread {M['texel_spread_oct']:.2f} oct, "
      f"fill {M['uv_fill_pct']:.0f}%, islands {M['uv_islands']}, flipped {M['uv_flipped']} -> {a[1]}")
