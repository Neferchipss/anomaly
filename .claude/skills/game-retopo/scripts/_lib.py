"""Shared helpers for the Blender-side scripts (run inside `blender -b --python`).

Conventions every script follows:
- args come after `--`; mesh inputs are FILE or FILE::OBJECT (.blend/.glb/.gltf/.fbx/.obj/.ply/.stl)
- full data goes to files in the output dir; stdout gets a few short lines (token budget)
"""
import bpy, os, sys, json, re

EXT_IMPORT = {
    ".glb": lambda p: bpy.ops.import_scene.gltf(filepath=p),
    ".gltf": lambda p: bpy.ops.import_scene.gltf(filepath=p),
    ".fbx": lambda p: bpy.ops.import_scene.fbx(filepath=p),
    # OBJ in this pipeline = raw Blender space (Z up), as to_obj.py / hython write it.
    # An external Y-up OBJ: import it in Blender with default axes and save a .blend first.
    ".obj": lambda p: bpy.ops.wm.obj_import(filepath=p, forward_axis='Y', up_axis='Z'),
    ".ply": lambda p: bpy.ops.wm.ply_import(filepath=p),
    ".stl": lambda p: bpy.ops.wm.stl_import(filepath=p),
}


def args():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def kwargs(defaults):
    """Parse `--key value` / `--flag` pairs after `--` into a dict seeded with defaults."""
    a, out, i = args(), dict(defaults), 0
    while i < len(a):
        k = a[i].lstrip("-").replace("-", "_")
        if i + 1 < len(a) and not a[i + 1].startswith("--"):
            out[k] = a[i + 1]; i += 2
        else:
            out[k] = True; i += 1
    return out


def split_spec(spec):
    if "::" in spec:
        f, o = spec.split("::", 1)
        return f, o
    return spec, None


def load(spec, join=True):
    """Load FILE[::OBJECT] into the current scene; return the mesh object (joined if several).
    The armature it is parented/modified by (if any) stays in the scene."""
    f, name = split_spec(spec)
    f = os.path.abspath(f)
    ext = os.path.splitext(f)[1].lower()
    before = set(bpy.data.objects)
    if ext == ".blend":
        with bpy.data.libraries.load(f, link=False) as (src, dst):
            dst.objects = [n for n in src.objects if (name is None or n == name)]
        for o in dst.objects:
            if o is not None:
                bpy.context.scene.collection.objects.link(o)
        # pull in the armature a mesh is deformed by
        for o in list(dst.objects):
            if o and o.type == 'MESH':
                for m in o.modifiers:
                    if m.type == 'ARMATURE' and m.object and m.object.name not in bpy.context.scene.objects:
                        bpy.context.scene.collection.objects.link(m.object)
    else:
        if ext not in EXT_IMPORT:
            sys.exit(f"unsupported file type {ext}")
        EXT_IMPORT[ext](f)
    new = [o for o in bpy.data.objects if o not in before]
    base = lambda n: re.sub(r"\.\d{3}$", "", n)   # a second 'body' arrives as 'body.001'
    meshes = [o for o in new if o.type == 'MESH' and (name is None or base(o.name) == name)]
    if not meshes:
        meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.name == name]
    if not meshes:
        sys.exit(f"no mesh found in {spec} (objects: {[o.name for o in new][:20]})")
    if len(meshes) > 1 and join:
        bpy.ops.object.select_all(action='DESELECT')
        for o in meshes:
            o.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.join()
    return meshes[0]


def armature_of(ob):
    for m in ob.modifiers:
        if m.type == 'ARMATURE' and m.object:
            return m.object
    if ob.parent and ob.parent.type == 'ARMATURE':
        return ob.parent
    return None


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def outdir(path):
    path = os.path.abspath(path)
    os.makedirs(path, exist_ok=True)
    return path


def dump(path, data):
    with open(path, "w") as f:
        json.dump(data, f, indent=1, default=float)


def select_only(ob):
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def save_blend(path):
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(path))
