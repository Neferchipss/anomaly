"""Game-budget pass for the rigged Brute (#1798): opens art-src/enemies/brute/rig/brute_rigged.blend (21k tris, NOT
saved back), decimates each part to the same per-part budget as the static model (#848, <= 8,000 tris shown, the
enemy budget) and re-exports game/art/enemies/brute/brute_rigged_runtime.glb with the rig, all eleven actions and the
UVs. No images are embedded: `BruteVisual` binds the brute albedo by material name.

Re-run after any re-export of the rig (tools/rig/characters/brute_build.py writes the full 21k mesh):
      .swarm/blender.json { "file": "art-src/enemies/brute/rig/brute_rigged.blend",
                            "script": "game/enemies/brute/art_tools/optimise_brute_rigged.py" }
      node scripts/agent-tools.mjs blender
"""
import os
import sys
import traceback

import bpy

HERE = os.path.dirname(os.path.abspath(bpy.data.filepath))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
GLB = os.path.join(ROOT, "game", "art", "enemies", "brute", "brute_rigged_runtime.glb")

BUDGET = {
    "body": 900, "torso": 1500, "head": 600,
    "leg_fl": 420, "leg_fr": 420, "leg_rl": 420, "leg_rr": 420,
    "gatling_arm": 1150, "gatling_barrel": 450, "feed_drum": 520, "rear_tank": 320,
}


def tris(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def pin_belly_cloth(ob, top_z, behind_y, inward_x=None):
    """The rig welds the cloth under the belly into the fore leg meshes and weights it to the thighs, so it swung
    through the floor in the low poses. Hang it from `body` instead, blending over the seam next to the leg.
    Rest-pose window (metres, Z up, +Y forward): between 0.85 and `top_z`, behind `behind_y` or inward of `inward_x`."""
    body = ob.vertex_groups.get("body") or ob.vertex_groups.new(name="body")
    moved = 0
    for v in ob.data.vertices:
        co = ob.matrix_world @ v.co
        if not 0.85 <= co.z <= top_z:
            continue
        t = (behind_y - co.y) / 0.2
        if inward_x is not None:
            t = max(t, (co.x - inward_x) / 0.1)
        t = min(1.0, t)
        if t <= 0.0:
            continue
        for index, weight in [(g.group, g.weight) for g in v.groups if g.group != body.index]:
            ob.vertex_groups[index].add([v.index], weight * (1.0 - t), "REPLACE")
        body.add([v.index], t, "REPLACE")
        moved += 1
    print("PINNED", ob.name, moved)


def main():
    arm = bpy.data.objects["brute_rig"]
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    pin_belly_cloth(bpy.data.objects["leg_fl"], 1.3, 0.6, -0.2)
    pin_belly_cloth(bpy.data.objects["leg_fr"], 1.65, 0.8)
    total = 0
    for name, target in BUDGET.items():
        ob = bpy.data.objects[name]
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        before = tris(ob)
        mod = ob.modifiers.new("dec", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = min(1.0, target / max(before, 1))
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
        bpy.ops.object.modifier_apply(modifier=mod.name)
        total += tris(ob)
        print("PART %-15s %5d -> %5d" % (name, before, tris(ob)))
    print("TOTAL shown tris", total)
    arm.data.pose_position = "POSE"

    meshes = [bpy.data.objects[n] for n in BUDGET]
    for o in meshes:
        for a in list(o.data.color_attributes):
            o.data.color_attributes.remove(a)
    bpy.ops.object.select_all(action="DESELECT")
    for o in [arm] + meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    if arm.animation_data:
        arm.animation_data.action = None
    # The same export settings as tools/rig/characters/brute_export.py's runtime file.
    bpy.ops.export_scene.gltf(filepath=GLB, use_selection=True, export_animations=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True, export_frame_step=1, export_def_bones=False,
                              export_vertex_color="NONE", export_image_format="NONE", export_skins=True,
                              export_apply=False)
    print("EXPORTED", GLB, os.path.getsize(GLB))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
