"""Metric UVs for the Level 2 kit pieces (#1029, same as Level 1 #964), imported by build_crusher_kit.py and build_derrick_kit.py.

Every face gets UVs in metres, box-projected from its normal (Blender Z up):
  walls: u = metres along the face, v = metres up (Blender v up; the glTF exporter flips it, so Godot's
         UV.y is 1 - height; l2_detail.gdshaderinc undoes that)
  tops/bottoms (|n.z| > 0.7): u = x, v = y.
The game maps these into one band of the trim sheet per material (l2_detail.gd, BANDS), so the band is chosen
in the game script and a block course is always about 0.5 m tall. Nothing here changes the triangle count.
"""

def assign_metric_uv(obj, name="UVMap"):
    me = obj.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    layer = me.uv_layers.new(name=name)
    for poly in me.polygons:
        n = poly.normal
        top = abs(n.z) > 0.7
        along_y = abs(n.x) > abs(n.y)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if top:
                uv = (co.x, co.y)
            elif along_y:
                uv = (co.y, co.z)
            else:
                uv = (co.x, co.z)
            layer.data[li].uv = uv
