# Step 1, decimate (Blender). Builds one working mesh from the sculpt:
#   join the source collection's meshes (exact duplicates dropped) into one mesh with a per-face `part` attribute,
#   orient it to face +Y, scale it to the character's height, collapse-decimate to the target, colour it,
#   export the UniRig input (.glb/.obj), then run the character's prep hook (e.g. the Jackal's held-claw grip).
# Run: blender -b <source.blend> --python tools/rig/steps/decimate.py -- <character.json>
# Out (work dir): <name>_unirig_input.blend (before the hook), <name>_decimated.blend (after it), parts.json, unirig_input.glb/.obj, unirig_input_bounds.json
import bpy, bmesh, math, json, os, sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP

cfg = rigcfg.load()
NAME = cfg.sub('objects.body', cfg['name'])          # the working mesh object's name
src_col = bpy.data.collections.get(cfg.sub('source.collection', 'Collection'))
SCENE_ONLY = src_col is None or not src_col.all_objects      # game-mesh files (the Pouncer) keep their parts in the scene root
# Exclude every other top-level collection first: sculpt files hold drivers/relations across collections, and the
# Jackal's Cube_0081 sits 1.7 m lower (under the floor, wrecking the height scale) unless the others are excluded.
if not SCENE_ONLY:
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = (lc.name != src_col.name)
    bpy.context.view_layer.update()
objs = [o for o in (sorted(bpy.context.scene.objects, key=lambda o: o.name) if SCENE_ONLY else src_col.all_objects) if o.type == 'MESH']
skip = set(cfg.sub('source.skip_objects', []))
# ---- 1. drop exact duplicates (same vertex count, position and size)
seen, keep = {}, []
for o in objs:
    if o.name in skip: continue
    key = (len(o.data.vertices), tuple(round(c, 3) for c in o.matrix_world.translation), tuple(round(x, 3) for x in o.dimensions))
    if key in seen:
        print("duplicate", o.name, "of", seen[key]); continue
    seen[key] = o.name; keep.append(o)
# ---- 2. one mesh, per-face part index; colour per part from its first material (used when no colour GLB is given)
bm = bmesh.new(); lay = bm.faces.layers.int.new('part')
names, part_col = [], []
dg = bpy.context.evaluated_depsgraph_get()
for pi, o in enumerate(keep):
    me = o.evaluated_get(dg).to_mesh(); me.transform(o.matrix_world)
    vmap = {v.index: bm.verts.new(v.co) for v in me.vertices}
    for p in me.polygons:
        try:
            f = bm.faces.new([vmap[i] for i in p.vertices]); f[lay] = pi
        except ValueError:
            pass                                   # duplicate face inside one part
    m0 = o.material_slots[0].material if o.material_slots and o.material_slots[0].material else None
    part_col.append(tuple(m0.diffuse_color) if m0 else (0.7, 0.7, 0.7, 1.0))
    o.evaluated_get(dg).to_mesh_clear(); names.append(o.name)
print("parts", len(names), "faces", len(bm.faces))
me = bpy.data.meshes.new(NAME); bm.to_mesh(me); bm.free()
ob = bpy.data.objects.new(NAME, me)
work = bpy.data.collections.new('work'); bpy.context.scene.collection.children.link(work); work.objects.link(ob)
json.dump(names, open(cfg.work('parts.json'), 'w'), indent=1)
# ---- 3. orient + scale (feet on z = 0, height = height_m, faces +Y)
zs = [v.co.z for v in me.vertices]; H = max(zs) - min(zs)
s = cfg.sub('mesh.height_m', 1.75) / H
me.transform(Matrix.Rotation(math.radians(cfg.sub('mesh.rotate_z_deg', 0)), 4, 'Z') @ Matrix.Scale(s, 4))
if cfg.sub('mesh.floor_to_zero', True):      # the Jackal run skipped this (its sole sat at z 0.02): its config says false
    zmin = min(v.co.z for v in me.vertices); me.transform(Matrix.Translation((0, 0, -zmin)))
print("height", round(H, 3), "-> scale", round(s, 4))
# ---- 4. collapse-decimate to the target
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
t0 = MP.tris(me); target = cfg.sub('mesh.target_tris', 15000)
if t0 > target:
    m = ob.modifiers.new('dec', 'DECIMATE'); m.ratio = target / t0; m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier='dec')
print("tris", t0, "->", MP.tris(me))
# ---- 5. colour: sample the painted game GLB at the nearest point (bounds matched), else the part colours
ca = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER')
glb = cfg.repo_path(cfg.sub('mesh.colour_from_glb'))
if glb and os.path.exists(glb):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb)
    gl = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    gv = [o.matrix_world @ v.co for o in gl for v in o.data.vertices]
    (glo, ghi), (slo, shi) = MP.bounds(gv), MP.bounds([v.co for v in me.vertices])
    off = Vector(((slo.x + shi.x - glo.x - ghi.x) / 2, (slo.y + shi.y - glo.y - ghi.y) / 2, slo.z - glo.z))
    verts, polys, uvs, imgs = [], [], [], []
    for o in gl:
        d = o.data; uvl = d.uv_layers.active.data if d.uv_layers.active else None
        d.calc_loop_triangles()

        def mat_look(mat):         # texture image, or the flat base colour for untextured parts (the Pouncer's bottles)
            if not (mat and mat.node_tree): return None
            img = next((n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE'), None)
            if img: return img
            bsdf = next((n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
            return tuple(bsdf.inputs['Base Color'].default_value) if bsdf else None
        looks = [mat_look(m) for m in d.materials] or [None]
        for lt in d.loop_triangles:
            base = len(verts)
            for li in lt.loops:
                verts.append(o.matrix_world @ d.vertices[d.loops[li].vertex_index].co + off)
                uvs.append(uvl[li].uv.copy() if uvl else Vector((0, 0)))
            polys.append((base, base + 1, base + 2)); imgs.append(looks[min(lt.material_index, len(looks) - 1)])
    bvh = BVHTree.FromPolygons(verts, polys); pix = {}

    def sample(img, uv):
        if img is None: return (0.7, 0.7, 0.7, 1)
        if isinstance(img, tuple): return img
        if img.name not in pix: pix[img.name] = (list(img.pixels), img.size[0], img.size[1])
        p, w, h = pix[img.name]
        i = ((int((uv.y % 1.0) * h) % h) * w + int((uv.x % 1.0) * w) % w) * 4
        return tuple(p[i:i + 4])
    for p in me.polygons:
        loc, nrm, idx, dist = bvh.find_nearest(p.center); a, b, c = polys[idx]
        uvw = barycentric_transform(loc, verts[a], verts[b], verts[c], uvs[a].to_3d(), uvs[b].to_3d(), uvs[c].to_3d())
        col = sample(imgs[idx], Vector((uvw.x, uvw.y)))
        for li in p.loop_indices: ca.data[li].color = col
    for o in gl: bpy.data.objects.remove(o)
    print("coloured from", glb)
else:
    pa = me.attributes['part'].data
    for p in me.polygons:
        for li in p.loop_indices: ca.data[li].color = part_col[pa[p.index].value]
me.color_attributes.active_color = ca
# ---- 6. keep only the working mesh
for o in list(bpy.data.objects):
    if o != ob: bpy.data.objects.remove(o)
for c in list(bpy.data.collections):
    if c.name != 'work': bpy.data.collections.remove(c)
MP.purge()
# ---- 7. UniRig input (before the prep hook, as in the Jackal run: the skeleton is predicted on the plain sculpt pose)
# mesh.unirig_skip_parts: props that are rigid on one bone anyway (the Pouncer's back bottles) are left out of the UniRig input,
# because UniRig grows extra limb chains into tall add-ons (52 bones instead of 22). The full mesh is restored afterwards.
skip_ids = cfg.part_ids(cfg.sub('mesh.unirig_skip_parts', []))
full_me = None
if skip_ids:
    full_me = me.copy()
    bm = bmesh.new(); bm.from_mesh(me); lay = bm.faces.layers.int['part']
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] in skip_ids], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(me); bm.free(); me.update()
bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
bpy.ops.export_scene.gltf(filepath=cfg.work('unirig_input.glb'), use_selection=True)
bpy.ops.wm.obj_export(filepath=cfg.work('unirig_input.obj'), export_selected_objects=True, export_materials=False,
                      export_uv=False, forward_axis='Y', up_axis='Z')
lo, hi = MP.bounds([v.co for v in me.vertices])
json.dump(dict(lo=list(lo), hi=list(hi)), open(cfg.work('unirig_input_bounds.json'), 'w'))
MP.save(cfg, 'unirig_input')                  # what UniRig sees: skeleton_score.py scores against this mesh
if full_me is not None:
    ob.data = full_me; bpy.data.meshes.remove(me); me = full_me; me.name = NAME
# ---- 8. character prep hook (mesh edits before rigging; may write landmarks.json for bone_cleanup)
hook = cfg.sub('hooks.after_decimate')
if hook:
    print("hook", hook)
    exec(compile(open(cfg.local_path(hook), encoding='utf-8').read(), hook, 'exec'), dict(cfg=cfg, ob=ob, bpy=bpy, __name__='__hook__'))
MP.save(cfg, 'decimated')
