"""Writes the Godot side of the base08 kit (#439): piece scenes, trim materials, catalogue, README.
Pure text output (no Godot needed); called at the end of build_base08.py."""
import os

GRID = 1.28
RES = "res://art/env/kit_base08/"
SLATE_TINT = (1.35, 1.28, 1.2)  # lifts the dark slate toward the zone palette
ORANGE_TINT = (0.78, 0.5, 0.36)  # burnt orange, away from the reserved weakpoint amber (#ffb21f)


def g(v):
    return ("%.4f" % v).rstrip("0").rstrip(".")


def vec(x, y, z):
    return "Vector3(%s, %s, %s)" % (g(x), g(y), g(z))


def to_godot(p):
    return (p[0], p[2], -p[1])


def piece_tscn(r):
    name = r["name"]
    col = r["collision"]
    subs, nodes = [], []
    k = 0
    if col["mode"] in ("box", "boxes"):
        for b in col["boxes"]:
            k += 1
            sx, sy, sz = b["size"]
            subs.append('[sub_resource type="BoxShape3D" id="Box_%d"]\nsize = %s\n' % (k, vec(sx, sz, sy)))
            cx, cy, cz = to_godot(b["center"])
            nodes.append('[node name="Col%d" type="CollisionShape3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\nshape = SubResource("Box_%d")\n' % (k, g(cx), g(cy), g(cz), k))
    elif col["mode"] == "convex":
        k = 1
        pts = ", ".join("%s, %s, %s" % tuple(g(c) for c in to_godot(p)) for p in col["points"])
        subs.append('[sub_resource type="ConvexPolygonShape3D" id="Convex_1"]\npoints = PackedVector3Array(%s)\n' % pts)
        nodes.append('[node name="Col" type="CollisionShape3D" parent="."]\nshape = SubResource("Convex_1")\n')
    elif col["mode"] == "trimesh":
        k = 1
        pts = ", ".join("%s, %s, %s" % tuple(g(c) for c in to_godot(p)) for p in col["faces"])
        subs.append('[sub_resource type="ConcavePolygonShape3D" id="Trimesh_1"]\ndata = PackedVector3Array(%s)\n' % pts)
        nodes.append('[node name="Col" type="CollisionShape3D" parent="."]\nshape = SubResource("Trimesh_1")\n')
    mat = "b08_trim_orange" if r["accent"] else "b08_trim"
    head = '[gd_scene load_steps=%d format=3]\n\n' % (3 + len(subs))
    head += '[ext_resource type="PackedScene" path="%s%s.glb" id="1_mesh"]\n' % (RES, name)
    head += '[ext_resource type="Material" path="%s%s.tres" id="2_mat"]\n\n' % (RES, mat)
    body = "\n".join(subs) + ("\n" if subs else "")
    body += '[node name="%s" type="StaticBody3D"]\n' % name
    if col["mode"] == "none":
        body += "collision_layer = 0\ncollision_mask = 0\n"
    body += '\n[node name="Mesh" parent="." instance=ExtResource("1_mesh")]\n'
    body += '\n[node name="%s" parent="Mesh" index="0"]\nmaterial_override = ExtResource("2_mat")\n' % name
    for n in nodes:
        body += "\n" + n
    return head + body


def material_tres(orange):
    tex = "b08_orange_grunge.png" if orange else "b08_slate.png"
    tint = ORANGE_TINT if orange else SLATE_TINT
    return (
        '[gd_resource type="ShaderMaterial" load_steps=4 format=3]\n\n'
        '[ext_resource type="Shader" path="%sb08_trim.gdshader" id="1_sh"]\n'
        '[ext_resource type="Texture2D" path="%stextures/%s" id="2_albedo"]\n'
        '[ext_resource type="Texture2D" path="%stextures/b08_trim_normal.png" id="3_norm"]\n\n'
        '[resource]\nresource_name = "%s"\nshader = ExtResource("1_sh")\n'
        'shader_parameter/albedo_color = Color(%s, %s, %s, 1)\n'
        'shader_parameter/albedo_texture = ExtResource("2_albedo")\n'
        'shader_parameter/normal_texture = ExtResource("3_norm")\n'
        'shader_parameter/normal_strength = 1.5\n'
        'shader_parameter/roughness_value = 0.9\n'
        'shader_parameter/specular_strength = 0.2\n'
        'shader_parameter/rust_amount = %s\n'
    ) % (RES, RES, tex, RES, "b08_trim_orange" if orange else "b08_trim", g(tint[0]), g(tint[1]), g(tint[2]), "0.4" if orange else "0.55")


def row_of(name):
    n = name[4:]
    for key, row in (("floor", "floor"), ("wall", "wall"), ("louvre", "wall"), ("stair", "stairs"), ("gate", "gate"),
                     ("platform", "platform"), ("catwalk", "catwalk rails"), ("bunker", "bunker"), ("window", "window"),
                     ("greeble", "greeble"), ("trim", "trim"), ("duct", "duct"), ("block", "block")):
        if n.startswith(key):
            return row
    return "misc"


def catalogue_tscn(records):
    rows = {}
    for r in records:
        rows.setdefault(row_of(r["name"]), []).append(r)
    order = ["floor", "wall", "stairs", "gate", "platform", "bunker", "window", "catwalk rails", "duct", "block", "trim", "greeble", "misc"]
    ext, nodes = [], []
    ids = {}
    for r in records:
        ids[r["name"]] = len(ids) + 1
        ext.append('[ext_resource type="PackedScene" path="%s%s.tscn" id="%d"]' % (RES, r["name"], ids[r["name"]]))
    z = 0.0
    max_row_w = 70.0
    for key in order:
        if key not in rows:
            continue
        items = sorted(rows[key], key=lambda r: (r["size_m"][0] * r["size_m"][1], r["name"]))
        lines, cur, curw, deep = [], [], 0.0, 0.0
        for r in items:
            w = r["size_m"][0] + 1.0
            if cur and curw + w > max_row_w:
                lines.append((cur, deep))
                cur, curw, deep = [], 0.0, 0.0
            cur.append(r)
            curw += w
            deep = max(deep, r["size_m"][1])
        lines.append((cur, deep))
        rname = "Row_" + key.replace(" ", "_")
        nodes.append('[node name="%s" type="Node3D" parent="."]\n' % rname)
        nodes.append('[node name="Label" type="Label3D" parent="%s"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -3, 0.2, %s)\n'
                     'pixel_size = 0.02\nbillboard = 0\ntext = "%s (%d)"\nfont_size = 96\noutline_size = 24\nhorizontal_alignment = 2\nno_depth_test = false\n' % (rname, g(z), key.upper(), len(items)))
        for li, (cur, deep) in enumerate(lines):
            x = 0.0
            for r in cur:
                w = r["size_m"][0]
                nodes.append('[node name="%s" parent="%s" instance=ExtResource("%d")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, 0, %s)\n'
                             % (r["name"], rname, ids[r["name"]], g(x + w / 2), g(z + r["size_m"][1] / 2)))
                x += w + 1.0
            z += deep + 2.5
        z += 3.0
    head = '[gd_scene load_steps=%d format=3]\n\n' % (len(ext) + 1)
    return head + "\n".join(ext) + "\n\n" + '[node name="Base08Catalogue" type="Node3D"]\n\n' + \
        '[node name="Sun" type="DirectionalLight3D" parent="."]\ntransform = Transform3D(0.866, -0.25, 0.433, 0, 0.866, 0.5, -0.5, -0.433, 0.75, 0, 30, 0)\nlight_color = Color(1, 0.88, 0.7, 1)\nshadow_enabled = true\ndirectional_shadow_max_distance = 200.0\n\n' + \
        "\n".join(nodes)


def readme(records, src_total):
    uniq = len(records)
    lines = [
        "# base08 kit in Godot (#439)",
        "",
        "The team artists' bunker kit (`art-src/env/kit_base08/base08.blend`, see `kb/references/team-art-sources.md`) as modular Godot pieces.",
        "Every piece is the artists' geometry, deduplicated, rebased to its origin and decimated to the lane budget where it was over it.",
        "",
        "- **Source to unique:** %d source meshes -> **%d unique pieces** (same vertex count, face count and size within 1.5 cm). The %d placement empties are not exported." % (src_total, uniq, 661),
        "- **Per piece:** `<piece>.glb` (mesh only, one UV layer: the source's two layers are identical) and `<piece>.tscn`: a `StaticBody3D` holding the mesh (`Mesh`, with the kit material as `material_override`) and its collision.",
        "- **Origin:** bottom centre of the piece's bounding box, +Z (Blender) up -> Godot Y up. Pieces are 1.28 m grid pieces: a 1x1 floor is 1.28 m wide, so place pieces on a 0.64 m grid and rotate in 90 degree steps.",
        "- **Materials:** `b08_trim.tres` (slate colour, the default) and `b08_trim_orange.tres` (orange grunge, accent pieces). Both use `b08_trim.gdshader`: the comic surface shader (generated by `art-src/env/kit_base08/build_b08_trim_shader.py`, re-run it when the comic shader changes) plus the kit's trim normal map and a world-space rust / grime pass (rust creeps up from the ground, grime streaks down walls). The orange is tinted to burnt orange so it never reads as the weakpoint amber.",
        "- **Textures** (`textures/`): `b08_slate.png`, `b08_orange_grunge.png`, `b08_trim_normal.png`, the artists' three 1024 images unchanged.",
        "- **Collision:** `box` (one box), `boxes` (voxel-merged boxes: arches, hollow bunkers keep their openings), `convex` (slopes), `trimesh` (platforms and stairs only, coarse), `none` (decal-thin trim strips and chips under 2 cm: shots and the player pass through them).",
        "- **Catalogue:** `kit_base08_catalogue.tscn` lays every piece out in labelled rows (floor, wall, stairs, gate, platform, bunker, window, rails, duct, block, trim, greeble).",
        "- **Rebuild:** `node scripts/agent-tools.mjs blender` with `.swarm/blender.json` = `{\"script\": \"art-src/env/kit_base08/build_base08.py\", \"file\": \"art-src/env/kit_base08/base08.blend\"}`, then `python art-src/env/kit_base08/build_b08_trim_shader.py`. Blender 5.1 warns that the source was saved by 5.3 and opens it fine.",
        "- **Budgets** (`swarm/lanes/art.md`): under 0.6 m 1,500 tris; flat modular panels up to 1.7 m 1,000; everything else 6,000. Pieces over that were decimated (planar dissolve along UV islands first, then collapse): the `src tris` column shows the original.",
        "- **Sizes** are in grid units of 1.28 m (x wide, y deep, z high), e.g. `1 x 0.08 x 1` is a 1.28 m wall panel 10 cm thick.",
        "",
        "| piece | size (grid) | tris | src tris | copies in source | collision | material |",
        "|---|---|---|---|---|---|---|",
    ]
    for r in records:
        s = r["size_m"]
        col = r["collision"]
        cm = col["mode"] + (" x%d" % len(col["boxes"]) if col["mode"] == "boxes" else "")
        lines.append("| `%s` | %s x %s x %s | %d | %d | %d | %s | %s |" % (
            r["name"], g(round(s[0] / GRID, 2)), g(round(s[1] / GRID, 2)), g(round(s[2] / GRID, 2)),
            r["tris"], r["tris_src"], r["count"], cm, "orange" if r["accent"] else "slate"))
    lines.append("")
    lines.append("— nefer-claude-2 (Claude Sonnet)")
    return "\n".join(lines) + "\n"


def write_all(out_dir, records, src_total):
    for r in records:
        with open(os.path.join(out_dir, r["name"] + ".tscn"), "w", encoding="utf8", newline="\n") as f:
            f.write(piece_tscn(r))
    for orange in (False, True):
        with open(os.path.join(out_dir, "b08_trim_orange.tres" if orange else "b08_trim.tres"), "w", encoding="utf8", newline="\n") as f:
            f.write(material_tres(orange))
    with open(os.path.join(out_dir, "kit_base08_catalogue.tscn"), "w", encoding="utf8", newline="\n") as f:
        f.write(catalogue_tscn(records))
    with open(os.path.join(out_dir, "README.md"), "w", encoding="utf8", newline="\n") as f:
        f.write(readme(records, src_total))
