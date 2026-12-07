"""Stage 3: UVs. Seams from hard edges + existing seams, unwrap, average scale, concave pack.

    blender -b --factory-startup -P uv_unwrap.py -- MESH[::OBJ] --out FILE.blend
        [--tex 2048] [--pad 8]        padding in px at that texture size (8 @2K, 16 @4K)
        [--angle 60]                  edges sharper than this become seams (props/hard surface)
        [--method smart|seams]        smart = Smart UV Project islands (props, scans);
                                      seams = unwrap from marked seams (characters: mark seams on
                                      hidden borders first, or keep the template's UVs after a wrap)
        [--keep]                      keep existing UVs, only re-pack
        [--rotate AXIS_ALIGNED|ANY|NONE]  axis-aligned default (grain, trims); ANY packs organic tighter
        [--packer blender|uvpm]       UVPackmaster if installed (falls back to Blender, says so)

Characters/creatures: use uv_seams_parts.py (anatomy seams) instead of this.
Rules (Marmoset/Polycount): split UVs at every hard edge; keep texel density even (grade.py reports
texel_spread_oct); padding as a FRACTION margin is pixel-exact (island_margin means different
things in Smart Project and Pack - known Blender quirk).
"""
import bpy, bmesh, os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib, _uvlib

kw = _lib.kwargs({"tex": "2048", "pad": "8", "angle": "60", "method": "smart", "rotate": "AXIS_ALIGNED",
                  "packer": "blender"})
spec = _lib.args()[0]
_lib.clear_scene()
ob = _lib.load(spec)
_lib.select_only(ob)
me = ob.data
if not me.uv_layers:
    me.uv_layers.new(name="UVMap")
frac = float(kw["pad"]) / float(kw["tex"])
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
if not kw.get("keep"):
    if kw["method"] == "smart":
        bpy.ops.uv.smart_project(angle_limit=math.radians(float(kw["angle"])), island_margin=0.0,
                                 area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    else:
        bm = bmesh.from_edit_mesh(me)
        lim = math.radians(float(kw["angle"]))
        for e in bm.edges:
            if len(e.link_faces) == 2 and (e.calc_face_angle(0) > lim or not e.smooth):   # hard edge => seam
                e.seam = True
        if not any(e.seam for e in bm.edges) and all(e.is_manifold for e in bm.edges):
            print("  warning: closed mesh with no seams cannot flatten - use uv_seams_parts.py (organic) or --method smart")
        bmesh.update_edit_mesh(me)
        bpy.ops.uv.unwrap(method='MINIMUM_STRETCH' if bpy.app.version >= (4, 3) else 'ANGLE_BASED', margin=0.0, no_flip=True)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
bpy.ops.object.mode_set(mode='OBJECT')
used = _uvlib.pack(ob, int(kw["tex"]), int(kw["pad"]), kw["rotate"], kw["packer"])
_lib.save_blend(kw["out"])
print(f"UV {ob.name}: packed by {used}, rotate {kw['rotate']}, method {kw['method']}{' (repack)' if kw.get('keep') else ''}, pad {kw['pad']} px @ {kw['tex']} -> {kw['out']}  (check: grade.py --only uv)")
