# Herald export (#958): runtime GLB from herald_actions.blend. Keeps the team's textured materials (herald, herald_horn) so
# the game swaps them for the comic shader by name; the preview-only 'Col' attribute is dropped. Every bone is sampled so the
# leg IK bakes into plain FK keys. Prints VERIFY lines (actions, durations, bones, tris, piston/stretch check).
#   blender -b <work>/herald_actions.blend --python tools/rig/characters/herald_export.py -- tools/rig/characters/herald.json
import bpy, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP, anim_lib as A

cfg = rigcfg.load()
arm = MP.rig(cfg); A.init(arm.name)
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == arm]
for o in meshes:
    o.hide_viewport = False; o.hide_render = False; o.hide_set(False)     # horn_crown_broken ships too (gameplay swaps the crowns)
    for n in [c.name for c in o.data.color_attributes]: o.data.color_attributes.remove(o.data.color_attributes[n])
# stretch check: bone length in every frame of every action must stay the modelled length (no piston past its housing)
worst = 0.0
for act in (bpy.data.actions.get('idle'), bpy.data.actions.get('walk')):
    A.use(act)
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1):
        bpy.context.scene.frame_set(f)
        for pb in arm.pose.bones:
            if pb.name.startswith(('thigh', 'shin', 'foot_L', 'foot_R', 'upperarm', 'forearm')):
                worst = max(worst, abs(pb.length / pb.bone.length - 1.0))
print("VERIFY max bone length change over idle+walk:", round(worst * 100, 3), "%")
for img in bpy.data.images:     # enemy textures ship at 1024 px at most (test_perf_budget); keep their .import on compress/mode=2
    if max(img.size) > 1024:
        k = 1024.0 / max(img.size)
        img.scale(round(img.size[0] * k), round(img.size[1] * k))
for o in bpy.data.objects: o.select_set(o in [arm] + meshes)
bpy.context.view_layer.objects.active = arm
path = cfg.repo_path(cfg.sub('export.runtime')); os.makedirs(os.path.dirname(path), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
                          export_force_sampling=True, export_frame_step=1, export_def_bones=False, export_skins=True,
                          export_image_format='AUTO')
print("[export]", path)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
fps = bpy.context.scene.render.fps
a = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
tris = sum(MP.tris(o.data) for o in bpy.data.objects if o.type == 'MESH' and o.name != 'Icosphere')
print("VERIFY", os.path.basename(path), "actions (s)", [(x.name, round(x.frame_range[1] / fps, 3)) for x in bpy.data.actions],
      "bones", len(a.data.bones), "tris", tris, "meshes", [o.name for o in bpy.data.objects if o.type == 'MESH'])
