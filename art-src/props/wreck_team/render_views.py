"""Renders the 4-view proof of wreck_team.blend: blender -b --factory-startup art-src/props/wreck_team/wreck_team.blend --python <this>."""
import math
import os

import bpy

OUT = os.environ.get("WRECK_OUT", os.path.join(os.path.dirname(__file__), "views"))
os.makedirs(OUT, exist_ok=True)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "MATERIAL"
sc.render.resolution_x = 700
sc.render.resolution_y = 700
sc.world = bpy.data.worlds.new("w") if sc.world is None else sc.world
sc.world.color = (0.55, 0.42, 0.35)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = 300
cam.data.clip_end = 5000
# Blender frame: model faces -Y. Views: front (from -Y), side (from +X), back, top.
views = {
    "front": ((10, -600, 45), (math.pi / 2, 0, 0)),
    "side": ((600, -40, 45), (math.pi / 2, 0, math.pi / 2)),
    "back": ((10, 600, 45), (math.pi / 2, 0, math.pi)),
    "top": ((10, -40, 600), (0, 0, 0)),
}
for name, (loc, rot) in views.items():
    cam.location, cam.rotation_euler = loc, rot
    sc.render.filepath = os.path.join(OUT, "wreck_%s.png" % name)
    bpy.ops.render.render(write_still=True)
