"""#900: writes the prop scenes and texture import settings. Run from the repo root
after sam3d_build.py: python -I game/tools/proof/sam3d_scenes.py"""

# name, Blender size (x, y, z) as printed by sam3d_build.py, texture px
PROPS = [
    ("padlock", 0.521, 0.268, 0.700, 512),
    ("furnace_vent", 3.000, 3.001, 0.350, 1024),
    ("sandbags", 0.954, 1.200, 0.619, 1024),
    ("jerry_can", 0.242, 0.360, 0.450, 512),
    ("gas_cylinders", 1.186, 0.596, 1.400, 1024),
    ("cable_spool", 0.804, 0.980, 1.100, 1024),
    ("toolbox", 0.437, 0.550, 0.390, 512),
    ("field_radio", 0.415, 0.383, 0.500, 512),
    ("scrap_pile", 1.549, 1.600, 0.858, 1024),
    ("tyre_stack", 1.127, 1.114, 0.950, 1024),
    ("pallet_stack", 1.098, 1.200, 1.014, 1024),
    ("ammo_crate", 1.000, 0.508, 0.352, 1024),
    ("wheelbarrow", 0.704, 1.400, 0.624, 1024),
    ("oil_lantern", 0.225, 0.172, 0.350, 512),
    # batch 2 (#927)
    ("hatch", 0.999, 0.699, 1.000, 1024),
    ("grapple_anchor", 0.459, 0.459, 0.800, 1024),
    ("sealed_vent", 0.900, 0.861, 0.750, 1024),
    ("searchlight", 0.725, 0.569, 1.100, 1024),
    ("road_barrier", 1.800, 0.871, 1.052, 1024),
    ("water_tank", 1.197, 1.800, 1.337, 1024),
    ("barrel", 0.767, 0.766, 0.900, 1024),
    ("fuel_pump", 1.175, 0.773, 1.500, 1024),
    ("generator", 0.729, 0.944, 1.000, 1024),
    ("crate_stack", 1.200, 0.769, 0.992, 1024),
    ("tarp_bundle", 1.000, 0.962, 0.813, 1024),
    ("car_battery", 0.350, 0.247, 0.293, 512),
    # batch 3 (#1675): height is the visible part (the base is sunk a little, see SINK in sam3d_build.py)
    ("wreck_bus", 2.877, 10.150, 2.207, 1024),
    ("wreck_truck", 2.444, 5.000, 2.016, 1024),
    ("market_cart", 2.900, 1.543, 1.783, 1024),
    ("dead_tree", 3.790, 3.189, 4.120, 1024),
    ("rubble_pile", 2.100, 2.080, 0.680, 1024),
]
NO_COLLISION = {"dead_tree", "rubble_pile", "oil_lantern", "toolbox", "field_radio", "car_battery"}
CYLINDER = {"tyre_stack", "barrel"}
DIR = "game/art/props/sam3d/"

for name, bx, by, bz, tex in PROPS:
    x, y, z = bx, bz, by  # Blender Z-up -> Godot Y-up
    body = name not in NO_COLLISION
    pascal = "".join(w.capitalize() for w in name.split("_"))
    out = [
        f"[gd_scene load_steps={7 if body else 6} format=3]", "",
        f'[ext_resource type="PackedScene" path="res://art/props/sam3d/{name}.glb" id="1_glb"]',
        f'[ext_resource type="Texture2D" path="res://art/props/sam3d/textures/{name}.png" id="2_tex"]',
        '[ext_resource type="Shader" path="res://shaders/comic/spatial_comic_surface.gdshader" id="3_comic"]', "",
        '[sub_resource type="StandardMaterial3D" id="ink"]',
        "cull_mode = 1",
        "shading_mode = 0",
        "albedo_color = Color(0.0784, 0.0627, 0.0706, 1)",
        "grow = true",
        f"grow_amount = {0.005 if tex == 512 else 0.012}", "",
        '[sub_resource type="ShaderMaterial" id="surface"]',
        'next_pass = SubResource("ink")',
        'shader = ExtResource("3_comic")',
        "shader_parameter/albedo_color = Color(1, 1, 1, 1)",
        'shader_parameter/albedo_texture = ExtResource("2_tex")',
        "shader_parameter/roughness_value = 0.92",
        "shader_parameter/specular_strength = 0.08", "",
    ]
    if body and name in CYLINDER:
        out += ['[sub_resource type="CylinderShape3D" id="shape"]',
                f"height = {y:.3f}", f"radius = {(x + z) / 4 * 0.95:.3f}", ""]
    elif body:
        out += ['[sub_resource type="BoxShape3D" id="shape"]', f"size = Vector3({x:.3f}, {y:.3f}, {z:.3f})", ""]
    out += [
        f'[node name="{pascal}" type="{"StaticBody3D" if body else "Node3D"}"]', "",
        '[node name="Model" parent="." instance=ExtResource("1_glb")]', "",
        f'[node name="{name}" parent="Model" index="0"]',
        'surface_material_override/0 = SubResource("surface")', "",
    ]
    if body:
        out += ['[node name="CollisionShape3D" type="CollisionShape3D" parent="."]',
                f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, {y / 2:.3f}, 0)",
                'shape = SubResource("shape")', ""]
    out += ['[editable path="Model"]']
    with open(DIR + name + ".tscn", "w", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    with open(DIR + "textures/" + name + ".png.import", "w", newline="\n") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n'
                f'source_file="res://art/props/sam3d/textures/{name}.png"\n\n[params]\n\n'
                "compress/mode=2\nmipmaps/generate=true\ndetect_3d/compress_to=0\n")
print("wrote", len(PROPS), "scenes")
