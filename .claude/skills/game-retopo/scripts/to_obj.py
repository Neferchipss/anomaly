"""Export any mesh spec to OBJ (world space, Blender axes, vertex order kept) for hython scripts.

    blender -b --factory-startup -P to_obj.py -- IN[::OBJ] OUT.obj [--uv]
"""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib

kw = _lib.kwargs({})
a = _lib.args()
_lib.clear_scene()
ob = _lib.load(a[0])
for m in list(ob.modifiers):
    if m.type == 'ARMATURE': ob.modifiers.remove(m)
_lib.select_only(ob)
bpy.ops.wm.obj_export(filepath=os.path.abspath(a[1]), export_selected_objects=True, apply_modifiers=True,
                      export_uv=bool(kw.get("uv")), export_normals=False, export_materials=False,
                      forward_axis='Y', up_axis='Z')
print(f"OBJ {ob.name}: {len(ob.data.vertices)} verts -> {a[1]}")
