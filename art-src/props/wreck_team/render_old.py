"""Renders the old code blockout (.swarm/tmp/wreck_old.glb, from origin/main) in the same 4 views as render_views.py."""
import math
import os

import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(os.path.dirname(__file__), "views_old")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, ".swarm", "tmp", "wreck_old.glb"))
sc = bpy.context.scene
for m in bpy.data.materials:
    c = m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value
    m.diffuse_color = c
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "MATERIAL"
sc.render.resolution_x = 700
sc.render.resolution_y = 700
sc.world = bpy.data.worlds.new("w")
sc.world.color = (0.55, 0.42, 0.35)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = 260
cam.data.clip_end = 5000
views = {
    "front": ((0, -600, 50), (math.pi / 2, 0, 0)),
    "side": ((600, 0, 50), (math.pi / 2, 0, math.pi / 2)),
    "back": ((0, 600, 50), (math.pi / 2, 0, math.pi)),
    "top": ((0, 0, 600), (0, 0, 0)),
}
for name, (loc, rot) in views.items():
    cam.location, cam.rotation_euler = loc, rot
    sc.render.filepath = os.path.join(OUT, "wreck_%s.png" % name)
    bpy.ops.render.render(write_still=True)
