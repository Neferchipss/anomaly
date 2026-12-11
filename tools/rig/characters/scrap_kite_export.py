# Export for rigid-hinge characters (rig_type "hinge"): armature + the bone-parented parts, every action, textures and
# materials kept by name (the game swaps in the comic shader by material name, as the Kite visual script does today).
# The preview-only 'Col' colour layer is dropped. Every bone is sampled so the glTF has plain TRS tracks.
# Run: blender -b <work>/<name>_actions.blend --python tools/rig/characters/scrap_kite_export.py -- <character.json>
# Out: export.baked (kept next to the sources) and export.runtime (the game's GLB); VERIFY lines from a re-import.
import bpy, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP, anim_lib as A

cfg = rigcfg.load()
arm = bpy.data.objects[cfg.sub('objects.rig')]
A.init(arm.name)
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == arm]
for o in meshes:
    for a in list(o.data.color_attributes): o.data.color_attributes.remove(a)
for o in bpy.data.objects: o.select_set(o == arm or o in meshes)
bpy.context.view_layer.objects.active = arm
arm.animation_data.action = None


def export(path, images='AUTO'):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
                              export_force_sampling=True, export_frame_step=1, export_def_bones=False,
                              export_vertex_color='NONE', export_image_format=images, export_skins=True, export_apply=False)
    print("[export]", path)


baked = cfg.repo_path(cfg.sub('export.baked')); runtime = cfg.repo_path(cfg.sub('export.runtime'))
export(baked); export(runtime, 'NONE')   # runtime: no embedded images, so Godot extracts no uncompressed PNGs (perf budget); the game binds scrap_kite_scrap_kite_*.png by material name
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(baked), f"{cfg['name']}_rigged.blend"))
for f in (runtime,):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    fps = bpy.context.scene.render.fps
    a = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    tris = sum(MP.tris(o.data) for o in bpy.data.objects if o.type == 'MESH' and o.name != 'Icosphere')
    print("VERIFY", os.path.basename(f), "actions (s)", [(x.name, round(x.frame_range[1] / fps, 3)) for x in bpy.data.actions],
          "bones", len(a.data.bones), "skins", sum(1 for o in bpy.data.objects if o.type == 'MESH' and o.find_armature()),
          "tris", tris, "meshes", sorted(o.name for o in bpy.data.objects if o.type == 'MESH' and o.name != 'Icosphere'),
          "bone-parented", sum(1 for o in bpy.data.objects if o.type == 'MESH' and o.parent_type == 'BONE'))
