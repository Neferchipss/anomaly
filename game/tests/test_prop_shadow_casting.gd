extends RefCounted
## Kit-prop shadow pass (#782): floors, ceilings, scatter and anything under 1 m stop casting into the sun's
## shadow map; walls and landmarks of about 3 m and up keep casting; `casts_shadow = true` turns a prop back on.

const LOADERS: Array[String] = [
	"res://art/env/level1/dry_cistern_prop.gd",
	"res://art/env/level1/windmill_basin_prop.gd",
	"res://art/env/level2/crusher_pit_prop.gd",
	"res://art/env/level3/bazaar_prop.gd",
	"res://art/env/level4/yard_prop.gd",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _make_prop(script_path: String, casts: bool) -> Node3D:
	var prop := Node3D.new()
	prop.set_script(load(script_path))
	prop.set("casts_shadow", casts)
	(Engine.get_main_loop() as SceneTree).root.add_child(prop)
	_box(prop, "FloorSlab", Vector3(12, 0.3, 12), Vector3.ZERO)
	_box(prop, "CeilingPlate", Vector3(10, 0.4, 10), Vector3(0, 6, 0))
	_box(prop, "ScatterBrick", Vector3(1.8, 1.5, 1.8), Vector3(2, 1, 0))
	_box(prop, "Rubble_Heap", Vector3(2.5, 1.8, 2.5), Vector3(4, 1, 0))
	_box(prop, "Pebble", Vector3(0.6, 0.6, 0.6), Vector3(6, 0.3, 0))
	_box(prop, "WallLong", Vector3(10, 5, 0.4), Vector3(0, 2.5, 6))
	_box(prop, "Pillar", Vector3(0.7, 4, 0.7), Vector3(-4, 2, 0))
	_box(prop, "Building", Vector3(8, 6, 8), Vector3(0, 3, -8))
	prop.call("_apply_shadows")
	return prop


func _cast(prop: Node3D, node_name: String) -> int:
	return (prop.get_node(node_name) as MeshInstance3D).cast_shadow


func test_small_and_flat_pieces_stop_casting_big_shapes_keep_casting() -> void:
	var off: int = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for path: String in LOADERS:
		var prop: Node3D = _make_prop(path, false)
		for n: String in ["FloorSlab", "CeilingPlate", "ScatterBrick", "Rubble_Heap", "Pebble"]:
			if _cast(prop, n) != off:
				fail("%s: %s should not cast a shadow" % [path.get_file(), n])
		for n: String in ["WallLong", "Pillar", "Building"]:
			if _cast(prop, n) == off:
				fail("%s: %s is a big shape and should keep casting" % [path.get_file(), n])
		prop.free()


func test_casts_shadow_true_turns_a_prop_back_on() -> void:
	var off: int = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for path: String in LOADERS:
		var prop: Node3D = _make_prop(path, true)
		for c: Node in prop.get_children():
			if (c as MeshInstance3D).cast_shadow == off:
				fail("%s: casts_shadow = true but %s still has shadows off" % [path.get_file(), c.name])
		prop.free()


func test_default_is_not_casting() -> void:
	for path: String in LOADERS:
		var prop := Node3D.new()
		prop.set_script(load(path))
		if prop.get("casts_shadow") != false:
			fail("%s: casts_shadow must default to false" % path.get_file())
		prop.free()

