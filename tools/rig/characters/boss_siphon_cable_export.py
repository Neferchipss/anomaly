# Boss Siphon Cable, export step (Blender): the runtime GLB for the game. Rigid parts, so no skin weights beyond 100 % per bone;
# the body mesh (segments, clamp, broken anchor) and the weakpoint anchor mesh (material siphon_weakpoint, the only amber) are two
# skinned meshes on one skeleton; every bone is sampled so the keys are plain TRS. Preview-only objects (ground, tell_pivot,
# tell_ring) are not exported. The snap swaps anchor / anchor_broken by scale keys (0.001 = hidden). Prints VERIFY lines from a re-import.
# Run: blender -b <work>/boss_siphon_cable_actions.blend --python tools/rig/characters/boss_siphon_cable_export.py -- tools/rig/characters/boss_siphon_cable.json
import bpy, os, sys, traceback
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, anim_lib as A


def main():
    cfg = rigcfg.load(None if '--' in sys.argv else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'boss_siphon_cable.json'))
    arm = bpy.data.objects[cfg.sub('objects.rig')]; A.init(arm.name)
    keep = [arm] + [bpy.data.objects[n] for n in cfg.sub('export.meshes')]
    for o in bpy.data.objects: o.select_set(o in keep)
    for o in keep:
        for ca in list(o.data.color_attributes) if o.type == 'MESH' else []:
            o.data.color_attributes.remove(ca)                       # the preview colours: the game uses the kit's materials
    for act in bpy.data.actions:                                      # drop the preview flash's custom-property track
        for fc in [f for f in A.fcurves(act) if f.data_path == '["tell"]']:
            for L in getattr(act, 'layers', []):
                for s in L.strips:
                    for cb in s.channelbags:
                        if fc in list(cb.fcurves): cb.fcurves.remove(fc)
    bpy.context.view_layer.objects.active = arm
    out = cfg.repo_path(cfg.sub('export.runtime'))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
                              export_force_sampling=True, export_frame_step=1, export_def_bones=False, export_skins=True)
    rd = cfg.repo_path(cfg.sub('export.rig_dir')); os.makedirs(rd, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(rd, 'boss_siphon_cable_rigged.blend'), compress=True)
    print("[export]", out, os.path.getsize(out))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=out)
    fps = bpy.context.scene.render.fps
    a = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    tris = sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons)
    amber = [(o.name, sorted({m.name for m in o.data.materials})) for o in meshes if any(m.name == 'siphon_weakpoint' for m in o.data.materials)]
    print("VERIFY", os.path.basename(out), "actions (s)", [(x.name, round(x.frame_range[1] / fps, 3)) for x in bpy.data.actions],
          "bones", [b.name for b in a.data.bones], "tris", tris,
          "meshes", [(o.name, [m.name for m in o.data.materials]) for o in meshes], "amber only on", [n for n, _ in amber])


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout); sys.stdout.flush(); raise
