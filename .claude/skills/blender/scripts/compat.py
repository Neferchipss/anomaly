import bpy
V = bpy.app.version

def eevee_id():
    # 4.2-4.5: BLENDER_EEVEE_NEXT ; <4.2 and >=5.0: BLENDER_EEVEE
    return "BLENDER_EEVEE_NEXT" if (4, 2, 0) <= V < (5, 0, 0) else "BLENDER_EEVEE"

def action_fcurves(id_data):
    """All F-Curves of the action assigned to id_data (works 3.x -> 5.x)."""
    ad = id_data.animation_data
    if not ad or not ad.action:
        return []
    act = ad.action
    if V >= (4, 4, 0):
        from bpy_extras import anim_utils
        cb = anim_utils.action_get_channelbag_for_slot(act, ad.action_slot)
        return list(cb.fcurves) if cb else []
    return list(act.fcurves)

def run_op(op, **ctx_and_kwargs):
    """Call operator with context override on 3.2+ (temp_override) or dict on <3.2."""
    ctx = ctx_and_kwargs.pop("_ctx", {})
    if V >= (3, 2, 0):
        with bpy.context.temp_override(**ctx):
            return op(**ctx_and_kwargs)
    c = bpy.context.copy(); c.update(ctx)
    return op(c, **ctx_and_kwargs)

def compositor_tree(scene):
    if V >= (5, 0, 0):
        if scene.compositing_node_group is None:
            scene.compositing_node_group = bpy.data.node_groups.new("Compositing", "CompositorNodeTree")
        return scene.compositing_node_group
    scene.use_nodes = True
    return scene.node_tree

def principled_input(node, legacy_name):
    m = {"Subsurface": "Subsurface Weight", "Specular": "Specular IOR Level",
         "Transmission": "Transmission Weight", "Coat": "Coat Weight", "Clearcoat": "Coat Weight",
         "Sheen": "Sheen Weight", "Emission": "Emission Color"}
    name = m.get(legacy_name, legacy_name) if V >= (4, 0, 0) else legacy_name
    return node.inputs[name]

if __name__ == "__main__":
    sc = bpy.context.scene
    sc.render.engine = eevee_id(); print("engine", sc.render.engine)
    ob = bpy.data.objects["Cube"]; ob.keyframe_insert("location", frame=1); ob.keyframe_insert("location", frame=10)
    print("fcurves", [(f.data_path, f.array_index, len(f.keyframe_points)) for f in action_fcurves(ob)])
    run_op(bpy.ops.object.shade_smooth, _ctx=dict(object=ob, active_object=ob, selected_objects=[ob], selected_editable_objects=[ob]))
    print("smooth", ob.data.polygons[0].use_smooth)
    nt = compositor_tree(sc); print("comp tree", nt, [n.bl_idname for n in nt.nodes])
    mat = bpy.data.materials.new("x")
    if V < (5,0,0): mat.use_nodes = True
    p = mat.node_tree.nodes["Principled BSDF"]; principled_input(p, "Emission").default_value = (1,0,0,1); print("emission set ok")


def gn_input_ids(mod):
    """Map GN modifier input display name -> identifier (e.g. 'Count' -> 'Socket_2')."""
    return {it.name: it.identifier for it in mod.node_group.interface.items_tree
            if getattr(it, "item_type", None) == "SOCKET" and it.in_out == "INPUT"}


def set_gn_input(mod, name_or_id, value):
    """Set a Geometry Nodes modifier input by display name or identifier.
    5.2+: mod.properties.inputs.<id>.value (per 5.2 release notes; untested here - only 5.1 installed).
    <5.2: mod[<id>] = value [verified 5.1]."""
    ident = gn_input_ids(mod).get(name_or_id, name_or_id)
    if V >= (5, 2, 0):
        getattr(mod.properties.inputs, ident).value = value
    else:
        mod[ident] = value
    return ident


def boolean_solver(preferred="MANIFOLD"):
    """'FAST' became 'FLOAT' in 5.0; 'MANIFOLD' needs 4.5+."""
    if preferred == "MANIFOLD" and V < (4, 5, 0):
        return "EXACT"
    if preferred in ("FAST", "FLOAT"):
        return "FLOAT" if V >= (5, 0, 0) else "FAST"
    return preferred
