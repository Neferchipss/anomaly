"""Metric box-projected UVs for the Level 3 kit (#1057), the Level 1 method (level1/trim_uv.py) in object-world
space, because the joined pieces keep a rotated first part's transform. u = metres along the face, v = metres up
(tops and bottoms: x, y). Triangle count unchanged.
"""


def assign_metric_uv(obj, name="UVMap"):
    me = obj.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    layer = me.uv_layers.new(name=name)
    world = obj.matrix_world
    nmat = world.to_3x3().inverted_safe().transposed()
    for poly in me.polygons:
        n = (nmat @ poly.normal).normalized()
        top = abs(n.z) > 0.7
        along_y = abs(n.x) > abs(n.y)
        for li in poly.loop_indices:
            co = world @ me.vertices[me.loops[li].vertex_index].co
            layer.data[li].uv = (co.x, co.y) if top else ((co.y, co.z) if along_y else (co.x, co.z))
