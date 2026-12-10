"""Turnaround proof: the new Pouncer next to the new Claw, front / side / back (Workbench, textured).
Run: .swarm/blender.json { "script": "art-src/enemies/jackal_pouncer/render_turnaround.py" }  -> .swarm/shots/turnaround_*.png
"""
import math
import os
import sys
import traceback

import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, ".swarm", "shots")
CLAW = os.path.join(ROOT, "game", "art", "enemies", "jackal_claw", "jackal_claw.glb")
POUNCER = os.path.join(ROOT, "game", "art", "enemies", "jackal_pouncer", "jackal_pouncer.glb")


def load(path, x):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.parent is None:
            o.location.x += x
    return new


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light = "STUDIO"
    sh.color_type = "TEXTURE"
    sh.show_cavity = False
    sh.show_object_outline = True
    sh.object_outline_color = (0.05, 0.04, 0.05)
    scene.render.film_transparent = False
    scene.world = bpy.data.worlds.new("w")
    scene.world.color = (0.62, 0.64, 0.68)
    scene.render.resolution_x, scene.render.resolution_y = 1400, 900
    claw_roots = [o for o in load(CLAW, 0.0) if o.parent is None]
    pounc_roots = [o for o in load(POUNCER, 0.0) if o.parent is None]
    base = {o: o.location.copy() for o in claw_roots + pounc_roots}
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 4.6
    cam = bpy.data.objects.new("cam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    views = {"front": (0, -1), "side": (1, 0), "back": (0, 1)}
    for name, (dx, dy) in views.items():
        # Blender: the models face +Y, so the front camera sits on +Y looking back; flip dy for the front
        d = Vector((-dx if name == "side" else 0.0, dy if name != "side" else 0.0, 0.0))
        if name == "front":
            d = Vector((0, 1, 0))
        elif name == "back":
            d = Vector((0, -1, 0))
        else:
            d = Vector((1, 0, 0))
        for roots, k in ((claw_roots, -1), (pounc_roots, 1)):
            for o in roots:
                o.location = base[o] + (Vector((1.15 * k, 0, 0)) if name != "side" else Vector((0, -1.15 * k, 0)))
        cam.location = Vector((0.0, 0.0, 0.95)) + d * 8.0
        look = Vector((0.0, 0.0, 0.95)) - cam.location
        cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
        if name == "side":  # two models side by side along x would overlap in the side view: shift them along y
            pass
        scene.render.filepath = os.path.join(OUT, "turnaround_%s.png" % name)
        bpy.ops.render.render(write_still=True)
        print("RENDERED", scene.render.filepath)


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
