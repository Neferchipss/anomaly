extends RefCounted
## #900/#927: every SAM 3D prop scene is inside its triangle and texture budget, VRAM compressed,
## has the collision it needs (box or cylinder, never trimesh) and is world sized.

const DIR := "res://art/props/sam3d/"
const SMALL := ["padlock", "jerry_can", "toolbox", "field_radio", "oil_lantern", "car_battery"]
const NO_COLLISION := ["dead_tree", "rubble_pile", "oil_lantern", "toolbox", "field_radio", "car_battery"]
## name: [measured axis ("height" or "longest"), target metres] — same table as the folder's README.
const SIZES := {
	"padlock": ["height", 0.7],
	"furnace_vent": ["longest", 3.0],
	"sandbags": ["longest", 1.2],
	"jerry_can": ["height", 0.45],
	"gas_cylinders": ["height", 1.4],
	"cable_spool": ["longest", 1.1],
	"toolbox": ["longest", 0.55],
	"field_radio": ["height", 0.5],
	"scrap_pile": ["longest", 1.6],
	"tyre_stack": ["height", 0.95],
	"pallet_stack": ["longest", 1.2],
	"ammo_crate": ["longest", 1.0],
	"wheelbarrow": ["longest", 1.4],
	"oil_lantern": ["height", 0.35],
	# batch 2 (#927)
	"hatch": ["longest", 1.0],
	"grapple_anchor": ["height", 0.8],
	"sealed_vent": ["longest", 0.9],
	"searchlight": ["height", 1.1],
	"road_barrier": ["longest", 1.8],
	"water_tank": ["longest", 1.8],
	"barrel": ["height", 0.9],
	"fuel_pump": ["height", 1.5],
	"generator": ["longest", 1.0],
	"crate_stack": ["longest", 1.2],
	"tarp_bundle": ["longest", 1.0],
	"car_battery": ["longest", 0.35],
	# batch 3 (#1675)
	"wreck_bus": ["longest", 10.15],
	"wreck_truck": ["longest", 5.0],
	"market_cart": ["longest", 2.9],
	"dead_tree": ["height", 4.2],
	"rubble_pile": ["longest", 2.1],
}
## Base deliberately set below the floor, in metres (same as SINK in sam3d_build.py).
const SINK := {"wreck_bus": 0.25, "wreck_truck": 0.06, "dead_tree": 0.08, "rubble_pile": 0.05}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_props_meet_budget_size_and_collision() -> void:
	for prop_name: String in SIZES:
		var packed := load(DIR + prop_name + ".tscn") as PackedScene
		if packed == null:
			fail("%s: scene does not load" % prop_name)
			continue
		var root := packed.instantiate() as Node3D
		_check_mesh(prop_name, root)
		_check_collision(prop_name, root)
		root.free()


func _check_mesh(prop_name: String, root: Node3D) -> void:
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1:
		fail("%s: expected 1 mesh, found %d" % [prop_name, meshes.size()])
		return
	var mi := meshes[0] as MeshInstance3D
	var tris := 0
	for s: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		tris += indices.size() / 3
	var budget := 3000 if prop_name in SMALL else 6000
	if tris <= 0 or tris > budget:
		fail("%s: %d tris, budget %d" % [prop_name, tris, budget])

	var material := mi.get_surface_override_material(0) as ShaderMaterial
	if material == null or material.next_pass == null:
		fail("%s: missing the comic material or its ink pass" % prop_name)
		return
	var texture := material.get_shader_parameter("albedo_texture") as Texture2D
	var limit := 512 if prop_name in SMALL else 1024
	if texture == null:
		fail("%s: no albedo texture" % prop_name)
	elif texture.get_width() > limit or texture.get_height() > limit:
		fail("%s: texture %dx%d over %d" % [prop_name, texture.get_width(), texture.get_height(), limit])
	var import := ConfigFile.new()
	if import.load(DIR + "textures/%s.png.import" % prop_name) != OK \
			or import.get_value("params", "compress/mode", -1) != 2:
		fail("%s: texture is not imported VRAM Compressed" % prop_name)

	var box: AABB = _to_root(mi, root) * mi.mesh.get_aabb()
	var spec: Array = SIZES[prop_name]
	var measured: float = box.size.y if spec[0] == "height" else box.get_longest_axis_size()
	if absf(measured - spec[1]) > spec[1] * 0.2:
		fail("%s: %s is %.2f m, target %.2f m" % [prop_name, spec[0], measured, spec[1]])
	var floor_y: float = -SINK.get(prop_name, 0.0)
	if absf(box.position.y - floor_y) > 0.03:
		fail("%s: base is at y=%.3f, expected %.3f" % [prop_name, box.position.y, floor_y])


func _check_collision(prop_name: String, root: Node3D) -> void:
	var shapes: Array[Node] = root.find_children("*", "CollisionShape3D", true, false)
	if prop_name in NO_COLLISION:
		if not shapes.is_empty():
			fail("%s: small prop must have no collision" % prop_name)
		return
	if not (root is StaticBody3D) or shapes.size() != 1:
		fail("%s: needs a StaticBody3D root with one shape" % prop_name)
		return
	var shape: Shape3D = (shapes[0] as CollisionShape3D).shape
	if not (shape is BoxShape3D or shape is CylinderShape3D):
		fail("%s: collision must be a box or cylinder" % prop_name)


func _to_root(node: Node3D, root: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node3D = node
	while current != root:
		xform = current.transform * xform
		current = current.get_parent() as Node3D
	return xform
