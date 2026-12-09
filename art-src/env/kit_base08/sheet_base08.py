"""Renders a labelled contact sheet of every unique base08 piece (naming aid, not shipped).
Run through: node scripts/agent-tools.mjs blender  (file = base08.blend)
Writes PNG thumbnails into the folder named by env B08_THUMBS."""
import os
import sys
import traceback

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import b08_common as C  # noqa: E402


def main():
    out = os.environ.get('B08_THUMBS', os.path.abspath('.swarm/b08_thumbs'))
    os.makedirs(out, exist_ok=True)
    clusters = C.unique_pieces()
    print('UNIQUE', len(clusters), 'OF', len(C.source_meshes()))
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sc.render.resolution_x = sc.render.resolution_y = 200
    sc.display.shading.light = 'STUDIO'
    sc.display.shading.color_type = 'SINGLE'
    sc.display.shading.single_color = (0.75, 0.7, 0.65)
    sc.display.shading.show_cavity = True
    sc.render.film_transparent = False
    w = bpy.data.worlds.new('w') if not sc.world else sc.world
    sc.world = w
    w.color = (0.12, 0.13, 0.15)
    cam_d = bpy.data.cameras.new('cam')
    cam_d.type = 'ORTHO'
    cam = bpy.data.objects.new('cam', cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    for i, c in enumerate(clusters):
        o = c['rep']
        for ob in bpy.data.objects:
            if ob.type == 'MESH':
                ob.hide_render = ob is not o
        corners = [o.matrix_world @ Vector(v) for v in o.bound_box]
        mid = sum(corners, Vector()) / 8
        size = max(c['dims'])
        cam_d.ortho_scale = size * 1.9
        cam.location = mid + Vector((1, -1.2, 0.9)).normalized() * (size * 4 + 5)
        cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(out, '%03d.png' % i)
        bpy.ops.render.render(write_still=True)
        print('T', i, o.name, len(c['members']), c['key'], [round(x, 3) for x in c['dims']], C.tri_count(o.data))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
