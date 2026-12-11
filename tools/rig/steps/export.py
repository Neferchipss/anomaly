# Step 10, export (Blender): two GLBs and the source .blend.
#   baked   - every action with the hair physics baked in (previews, review in a glTF viewer)
#   runtime - the same, with the hair keys removed and hair bones at rest: the game simulates the hair live
#             (SpringBoneSimulator3D or godot/hair_chains.gd). This is the one the game imports.
# Every bone is sampled (export_force_sampling) so the leg IK and the stretch-to/damped-track constraints bake into
# plain FK keys - Godot has no Blender constraints. Preview-only objects (outline hulls, tell rings, ground, cameras)
# are never exported. Materials: vertex colour into a plain Principled BSDF; in game the comic shader replaces them.
# Run: blender -b <work>/<name>_hair_baked.blend --python tools/rig/steps/export.py -- <character.json>
# Out: export.baked / export.runtime from the config, <name>_rigged.blend next to them; prints a re-import check
# (VERIFY lines: durations match the actions, runtime has 0 moving hair tracks).
import bpy, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP, anim_lib as A

cfg = rigcfg.load()
arm = MP.rig(cfg); ob = MP.body(cfg); A.init(arm.name)
hair = bpy.data.objects.get(cfg.sub('hair.object', '-')) if cfg.get('hair') else None


def vc_mat(name, layer):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bsdf = nt.nodes.get('Principled BSDF')
    vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = layer
    nt.links.new(vc.outputs[0], bsdf.inputs['Base Color']); bsdf.inputs['Roughness'].default_value = 0.9
    return m


for o in (ob, hair):
    if o is None: continue
    for m in list(o.modifiers):
        if m.name == 'ink': o.modifiers.remove(m)            # render.py's preview outline shell
    o.data.materials.clear(); o.data.materials.append(vc_mat(o.name + '_vc', 'Col'))
    o.data.color_attributes.active_color = o.data.color_attributes['Col']
keep = [arm, ob] + ([hair] if hair else [])
for o in bpy.data.objects: o.select_set(o in keep)
for n in cfg.sub('export.preview_only', []):
    if n in bpy.data.objects: bpy.data.objects[n].hide_set(True)
bpy.context.view_layer.objects.active = arm


def export(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
                              export_force_sampling=True, export_frame_step=1, export_def_bones=False,
                              export_vertex_color='ACTIVE', export_skins=True)
    print("[export]", path)


baked = cfg.repo_path(cfg.sub('export.baked')); runtime = cfg.repo_path(cfg.sub('export.runtime'))
export(baked)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(baked), f"{cfg['name']}_rigged.blend"))
n = 0
for act in bpy.data.actions:
    for L in getattr(act, 'layers', []):
        for s in L.strips:
            for cb in s.channelbags:
                for fc in [fc for fc in cb.fcurves if 'hair_' in fc.data_path]:
                    cb.fcurves.remove(fc); n += 1
print("stripped hair fcurves", n)
for pb in arm.pose.bones:
    if pb.name.startswith('hair_'): pb.rotation_quaternion = (1, 0, 0, 0)
export(runtime)
# ---- re-import check: actions and durations, hair bones, MOVING hair tracks (runtime: 0; its sampled hair tracks
# hold the rest pose, because force-sampling keys every bone), triangles, meshes (an extra 'Icosphere' on re-import is
# Blender's bone-display shape, not exported geometry)
for f in (baked, runtime):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    fps = bpy.context.scene.render.fps
    a = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    moving = 0
    for x in bpy.data.actions:
        for fc in A.fcurves(x):
            if 'hair_' in fc.data_path and len(fc.keyframe_points):
                ys = [k.co[1] for k in fc.keyframe_points]; moving += (max(ys) - min(ys)) > 1e-4
    tris = sum(MP.tris(o.data) for o in bpy.data.objects if o.type == 'MESH' and o.name != 'Icosphere')
    print("VERIFY", os.path.basename(f), "actions (s)", [(x.name, round(x.frame_range[1] / fps, 3)) for x in bpy.data.actions],
          "bones", len(a.data.bones), "hair bones", sum(b.name.startswith('hair_') for b in a.data.bones),
          "moving hair tracks", moving, "tris", tris, "meshes", [o.name for o in bpy.data.objects if o.type == 'MESH'])
