"""Builds game/art/env/level3/l3_stack_{a,b,c}_lite.glb (#1050) from the full l3_stack_*.glb.

The wall stacks are the bulk of the Shanty Overpass (267 of them, ~760 tris and 25 draw items each). The lite
copy keeps the silhouette and every colour patch but drops what cannot be read from the walkway:
 - ropes, iron brackets and the thin balcony posts (tubes),
 - bevelled floor slabs become plain boxes,
 - thin panels (windows, shutters, tarps, laundry, roof sheets) keep only their front / top faces,
 - the back wall keeps its front face only.
Run:  blender -b --factory-startup --python art-src/env/level3/make_stack_lite.py   (from the repo root)
"""
import bpy
import bmesh
from mathutils import Vector

SRC = "game/art/env/level3/l3_stack_%s.glb"
DST = "game/art/env/level3/l3_stack_%s_lite.glb"
DROP_MATS = ("bz_rope", "bz_iron")


def base(name):
    return name.split(".")[0]


def parts(bm):
    """Loose parts as lists of faces."""
    seen, out = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, grp = [f], []
        seen.add(f.index)
        while stack:
            cur = stack.pop()
            grp.append(cur)
            for e in cur.edges:
                for nb in e.link_faces:
                    if nb.index not in seen:
                        seen.add(nb.index)
                        stack.append(nb)
        out.append(grp)
    return out


for v in "abc":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC % v)
    obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
    me = obj.data
    mat_names = [base(m.name) for m in me.materials]
    for i, m in enumerate(me.materials):
        m.name = mat_names[i]
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    kill, add_boxes = [], []
    for grp in parts(bm):
        mat = mat_names[grp[0].material_index]
        co = [vv.co for f in grp for vv in f.verts]
        lo = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
        hi = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
        size = hi - lo
        if mat in DROP_MATS:
            kill += grp
        elif mat == "bz_plank_dark" and size.x < 0.12 and size.y < 0.12:
            kill += grp  # balcony post
        elif mat == "bz_plank" and len(grp) > 12:
            kill += grp  # bevelled slab -> plain box
            add_boxes.append((lo, hi, grp[0].material_index))
        elif mat == "bz_plank_dark":  # back wall: front face only
            kill += [f for f in grp if f.normal.y > -0.5]
        elif size.y < 0.15:  # thin panel (window, tarp, cloth): front face only
            kill += [f for f in grp if f.normal.y > -0.3]
        else:
            kill += [f for f in grp if not (f.normal.y < -0.3 or f.normal.z > 0.5)]
    bmesh.ops.delete(bm, geom=list({f for f in kill}), context='FACES')
    for lo, hi, mi in add_boxes:
        r = bmesh.ops.create_cube(bm, size=1.0)
        for vv in r["verts"]:
            vv.co = Vector(((lo.x + hi.x) / 2 + vv.co.x * (hi.x - lo.x), (lo.y + hi.y) / 2 + vv.co.y * (hi.y - lo.y),
                            (lo.z + hi.z) / 2 + vv.co.z * (hi.z - lo.z)))
        faces = list({f for vv in r["verts"] for f in vv.link_faces})
        for f in faces:
            f.material_index = mi
        # slab ends and underside are never seen: keep front (-Y here) and top
        bmesh.ops.delete(bm, geom=[f for f in faces if f.normal.z < -0.5 or abs(f.normal.x) > 0.5 or f.normal.y > 0.5],
                         context='FACES')
    bmesh.ops.delete(bm, geom=[vv for vv in bm.verts if not vv.link_faces], context='VERTS')
    bm.to_mesh(me)
    bm.free()
    # drop materials that lost every face
    used = {p.material_index for p in me.polygons}
    print("LITE", v, sum(len(p.vertices) - 2 for p in me.polygons), "tris", sorted(mat_names[i] for i in used))
    bpy.ops.export_scene.gltf(filepath=DST % v, export_format='GLB', use_selection=False)
