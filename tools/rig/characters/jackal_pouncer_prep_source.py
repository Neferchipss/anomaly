"""Jackal Pouncer: source preparation (run before `rig.py ... decimate`), because the game mesh differs from a team sculpt.
  1. jackal_pouncer.blend keeps its parts in the scene root, but decimate.py joins a *collection*: link the parts into one
     (sorted by name) and save <work>/jackal_pouncer_source.blend.
  2. decimate.py samples colours from the game GLB's texture; the flat-coloured parts (bottles, trim) have no UVs and no image.
     Give them a UV and a 4x4 image of their flat colour, and write <work>/jackal_pouncer_colour.glb.
Run: blender -b art-src/enemies/jackal_pouncer/jackal_pouncer.blend --python tools/rig/characters/jackal_pouncer_prep_source.py -- tools/rig/characters/jackal_pouncer.json
"""
import os, sys
import bpy
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg

cfg = rigcfg.load()
col = bpy.data.collections.get('Collection') or bpy.data.collections.new('Collection')
if col.name not in bpy.context.scene.collection.children:
    bpy.context.scene.collection.children.link(col)
for o in sorted([o for o in bpy.data.objects if o.type == 'MESH'], key=lambda o: o.name):
    if o.name not in col.objects: col.objects.link(o)
bpy.ops.wm.save_as_mainfile(filepath=cfg.work('jackal_pouncer_source.blend'))

before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=cfg.repo_path('game/art/enemies/jackal_pouncer/jackal_pouncer.glb'))
new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
for o in new:
    d = o.data
    if d.uv_layers.active: continue
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(); bpy.ops.object.mode_set(mode='OBJECT')
    for i, m in enumerate(d.materials):
        bsdf = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        rgba = tuple(bsdf.inputs['Base Color'].default_value) if bsdf else (0.7, 0.7, 0.7, 1.0)
        img = bpy.data.images.new(f'flat_{o.name}_{i}', 4, 4); img.pixels = list(rgba) * 16
        tex = m.node_tree.nodes.new('ShaderNodeTexImage'); tex.image = img
        m.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
        print("flat colour image for", o.name, m.name, rgba)
bpy.ops.object.select_all(action='DESELECT')
for o in new: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=cfg.work('jackal_pouncer_colour.glb'), use_selection=True, export_image_format='AUTO')
print("PREP done")
