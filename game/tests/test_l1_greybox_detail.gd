extends RefCounted
## #1716: the greybox walls and floors of the Dry Cistern and the Windmill Basin wear the painted sandstone
## and sand in the real arenas (not only in the #964 proof scene). Sand at most 0.5, 5 m per tile.

const ARENAS := [
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
]
## surface_kind -> [wall band ("" = none), floor sand]: what L1Detail.apply_windmill_greybox says.
const WINDMILL_WANT := {0: ["", true], 1: ["plain", true], 2: ["", false], 3: ["", true], 4: ["", false], 5: ["", false]}

const L1Detail := preload("res://art/env/level1/l1_detail.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_arena_greybox_materials_wear_the_painted_detail() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var root: Node = (load(path) as PackedScene).instantiate()
		tree.root.add_child(root)
		await tree.process_frame
		await tree.process_frame
		var greybox: Dictionary = {}
		_collect(root, greybox)
		if greybox.size() < 5:
			fail("%s: found only %d greybox surface materials" % [path, greybox.size()])
		var walls := 0
		var floors := 0
		for m: ShaderMaterial in greybox:
			var name: String = greybox[m]
			var cistern: bool = m.shader.resource_path.ends_with("cistern_surface.gdshader")
			var want: Array = ["blocks", true] if cistern else WINDMILL_WANT[int(m.get_shader_parameter("surface_kind"))]
			var wall := _num(m, "detail_strength")
			var floor_s := _num(m, "detail_floor_strength")
			if (wall > 0.0) != (want[0] != ""):
				fail("%s %s: detail_strength %.2f, wanted band '%s'" % [path, name, wall, want[0]])
			elif wall > 0.0:
				walls += 1
				var band: Array = L1Detail.BANDS[want[0]]
				if m.get_shader_parameter("detail_band_px") != Vector2(band[1], band[2]):
					fail("%s %s: wrong band rows, wanted '%s'" % [path, name, want[0]])
			if (floor_s > 0.0) != want[1]:
				fail("%s %s: detail_floor_strength %.2f, wanted sand %s" % [path, name, floor_s, want[1]])
			elif floor_s > 0.0:
				floors += 1
				if floor_s > 0.5 or _num(m, "detail_floor_tile_m") != 5.0:
					fail("%s %s: sand %.2f at %.1f m" % [path, name, floor_s, _num(m, "detail_floor_tile_m")])
		if walls == 0 or floors == 0:
			fail("%s: %d painted walls, %d sand floors" % [path, walls, floors])
		root.queue_free()
		await tree.process_frame


func _num(m: ShaderMaterial, param: String) -> float:
	var v: Variant = m.get_shader_parameter(param)
	return 0.0 if v == null else float(v)


## Every CSG and MeshInstance3D material on the two surface shaders, except the kit props (uv mode).
func _collect(n: Node, out: Dictionary) -> void:
	var mats: Array = []
	if n is CSGShape3D and "material" in n:
		mats.append(n.get("material"))
	elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		for s: int in (n as MeshInstance3D).mesh.get_surface_count():
			mats.append((n as MeshInstance3D).get_active_material(s))
	for m: Variant in mats:
		var sm := m as ShaderMaterial
		if sm == null or sm.shader == null or sm.get_shader_parameter("detail_uv_mode") == true:
			continue
		var p: String = sm.shader.resource_path
		if p.ends_with("cistern_surface.gdshader") or p.ends_with("windmill_surface.gdshader"):
			out[sm] = String(n.name)
	for c: Node in n.get_children():
		_collect(c, out)
