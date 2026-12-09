# Renders the team sculpt (Collection + retopo) from front, side and 3/4 for the #438 proof.
import bpy, math, mathutils, os
sc = bpy.context.scene
show = ('Collection', 'retopo')
for lc in bpy.context.view_layer.layer_collection.children:
    if lc.name == 'Collection':
        lc.exclude = False
        lc.hide_viewport = False
    if lc.name == 'hp':
        lc.exclude = True
for o in bpy.data.objects:
    if o.type == 'MESH':
        vis = bool(o.users_collection) and o.users_collection[0].name in show
        o.hide_render = not vis
        o.hide_viewport = not vis
sc.render.engine = 'BLENDER_WORKBENCH'
sc.display.shading.light = 'STUDIO'
sc.display.shading.color_type = 'OBJECT'
sc.render.resolution_x = sc.render.resolution_y = 1000
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c'))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.angle = math.radians(34)
tgt = mathutils.Vector((0, 0, 1.0))
out = os.path.abspath(os.path.join(os.path.dirname(bpy.data.filepath), "../../../../game/proof_out"))
os.makedirs(out, exist_ok=True)
for name, pos in (("front", (0, -5.6, 1.1)), ("side", (-5.6, 0, 1.1)), ("three-quarter", (-3.6, -4.0, 1.7))):
    cam.location = pos
    cam.rotation_euler = (tgt - mathutils.Vector(pos)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(out, "task-438-sculpt-%s.png" % name)
    bpy.ops.render.render(write_still=True)
print("RENDERED", out)
