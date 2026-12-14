extends Node3D
## The Furnace Foundry's heat, crust and worn steel (#2125). A child of the arena at its origin, so it
## dresses the hall in every level that instances it. Visual only: no collider, no light, no navigation.
##  - the pit floor wears the boss hall's cracked crust (`l5_slag.gdshader`) with a painted dark shoreline
##  - walls, floors, ramps, decks and beams get the `l5_foundry_paint` overlay (wear and heat)
##  - roof purlins give the ceiling a height; three tank racks, emptied out, hang on the far (north) wall

const PAINT := preload("res://art/env/level5/l5_foundry_paint.gdshader")
const SLAG := preload("res://levels/level5/l5_slag.gdshader")
const COMIC := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const TANK := preload("res://art/props/sam3d/water_tank.tscn")
const BARREL := preload("res://art/props/sam3d/barrel.tscn")

const PIT_SURFACE_Y := -3.0
const PIT_HALF := Vector2(9.0, 6.0)
## Hand-picked widths (m) of the dark shore, walked round the pit every `SHORE_STEP_M`.
const SHORE_W: Array[float] = [
	0.9, 1.45, 1.1, 0.7, 0.95, 1.8, 1.25, 0.8, 0.65, 1.2, 1.55, 1.0, 0.8, 1.35, 0.95, 0.6, 1.5, 1.1,
]
const SHORE_STEP_M := 1.0
const SHORE_DARK := Color(0.062, 0.042, 0.047)
const SHORE_CRUST := Color(0.2, 0.085, 0.08)

const NORTH_WALL_Z := -18.0
const ROOF_Y := 15.0
const PURLIN_X: Array[float] = [-17.5, -10.5, -3.5, 3.5, 10.5, 17.5]
const PURLIN_COLOR := Color(0.215, 0.2, 0.215)
## Rack centres along the north wall, clear of the Kite brackets (x +-14) and the exit door (x -15).
const RACK_X: Array[float] = [-7.2, 0.0, 7.2]
const RACK_WIDTH := 5.6
## The outer ring's deck is at 6 m: the lowest cradle stays above a standing player's head.
const RACK_SHELF_Y: Array[float] = [8.3, 10.7]


func _ready() -> void:
	var hall := get_parent() as Node3D
	if hall == null:
		return
	_paint_hall(hall)
	_crust_pit(hall)
	_add_shore()
	_add_purlins()
	_add_racks()


## One overlay material per kind of surface, picked by the baked mesh's material name.
func _paint_hall(hall: Node3D) -> void:
	var inverse := Projection(hall.global_transform.affine_inverse())
	var plate := _paint_material(inverse, {})
	var wall := _paint_material(inverse, {"seams": 0.0, "wear": 0.8})
	var floor_heat := _paint_material(inverse, {"wear": 0.0})
	var beam := _paint_material(inverse, {
		"base_color": Color(0.34, 0.32, 0.34), "base_amount": 0.5, "plate_m": Vector2(1.6, 0.7)})
	var roof := _paint_material(inverse, {
		"base_color": Color(0.105, 0.092, 0.105), "base_amount": 0.85, "wear": 0.35,
		"plate_m": Vector2(3.5, 3.5)})
	var meshes: Array[Node] = hall.get_node(^"Geometry").find_children("*", "MeshInstance3D", true, false)
	var baked := hall.get_node_or_null(^"BakedMeshes")
	if baked != null:
		meshes.append_array(baked.find_children("*", "MeshInstance3D", true, false))
	for n: Node in meshes:
		var mi := n as MeshInstance3D
		var holder := String(mi.get_parent().name)
		var label := String(mi.name)
		if label.ends_with("m_slag") or label.ends_with("m_exit_warm"):
			continue
		if label.ends_with("m_ceiling"):
			mi.material_overlay = roof
		elif label.ends_with("m_floor"):
			mi.material_overlay = floor_heat
		elif label.ends_with("m_wall"):
			mi.material_overlay = wall
		elif label.ends_with("m_truss") or holder.begins_with("Truss"):
			mi.material_overlay = beam
		elif not label.ends_with("m_cable"):
			mi.material_overlay = plate


func _paint_material(inverse: Projection, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("hall_inverse", inverse)
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


func _crust_pit(hall: Node3D) -> void:
	var pit := hall.get_node_or_null(^"Geometry/Floors/PitFloor")
	if pit == null:
		return
	var crust := ShaderMaterial.new()
	crust.shader = SLAG
	for n: Node in pit.find_children("*", "MeshInstance3D", false, false):
		(n as MeshInstance3D).material_override = crust
	# The old lamp over the metal turns the same deep orange-red as the painted heat.
	var glow := hall.get_node_or_null(^"PitGlow") as OmniLight3D
	if glow != null:
		glow.light_color = Color(1.0, 0.42, 0.22)


## A flat, jagged, two-tone rim of cooled crust where the metal meets the pit walls.
func _add_shore() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector2] = [
		Vector2(-PIT_HALF.x, -PIT_HALF.y), Vector2(PIT_HALF.x, -PIT_HALF.y),
		Vector2(PIT_HALF.x, PIT_HALF.y), Vector2(-PIT_HALF.x, PIT_HALF.y),
	]
	var picked := 0
	for side: int in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var along: Vector2 = (b - a).normalized()
		var inward := Vector2(-along.y, along.x)
		var steps := int(round(a.distance_to(b) / SHORE_STEP_M))
		var widths: Array[float] = []
		for i: int in steps + 1:
			widths.append(SHORE_W[(picked + i) % SHORE_W.size()])
		picked += steps
		# Corners share one width so neighbouring sides meet.
		widths[0] = 1.2
		widths[steps] = 1.2
		for i: int in steps:
			var p0: Vector2 = a + along * float(i)
			var p1: Vector2 = a + along * float(i + 1)
			var q0: Vector2 = p0 + inward * widths[i]
			var q1: Vector2 = p1 + inward * widths[i + 1]
			_quad(st, p0, p1, q1, q0, PIT_SURFACE_Y + 0.03, SHORE_CRUST)
			var d0: Vector2 = p0 + inward * widths[i] * 0.6
			var d1: Vector2 = p1 + inward * widths[i + 1] * 0.55
			_quad(st, p0, p1, d1, d0, PIT_SURFACE_Y + 0.04, SHORE_DARK)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("Shoreline", st, mat)


func _quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float, color: Color) -> void:
	for v: Vector2 in [a, b, c, a, c, d]:
		st.set_color(color)
		st.add_vertex(Vector3(v.x, y, v.y))


## Ribs along the roof, between the trusses and the slab: the middle value of the three.
func _add_purlins() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rib := BoxMesh.new()
	rib.size = Vector3(0.55, 0.45, 36.0)
	for x: float in PURLIN_X:
		st.append_from(rib, 0, Transform3D(Basis.IDENTITY, Vector3(x, ROOF_Y - 0.23, 0.0)))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = PURLIN_COLOR
	_add_mesh("Purlins", st, mat)


## Where the tanks waited: three wall racks of cradles, nearly all of them empty now.
func _add_racks() -> void:
	var frame := SurfaceTool.new()
	var saddle := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	saddle.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := NORTH_WALL_Z
	var back := SurfaceTool.new()
	back.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cx: float in RACK_X:
		# A scorched blank behind each rack, so the empty cradles read as shapes from across the hall.
		_box(back, Vector3(RACK_WIDTH + 0.5, 5.0, 0.04), Vector3(cx, 10.0, z + 0.03))
		for dx: float in [-RACK_WIDTH * 0.5, 0.0, RACK_WIDTH * 0.5]:
			_box(frame, Vector3(0.3, 5.0, 0.22), Vector3(cx + dx, 10.0, z + 0.14))
		_box(frame, Vector3(RACK_WIDTH + 0.4, 0.22, 0.3), Vector3(cx, 12.5, z + 0.18))
		for y: float in RACK_SHELF_Y:
			_box(frame, Vector3(RACK_WIDTH + 0.3, 0.26, 0.2), Vector3(cx, y, z + 1.45))
			for dx: float in [-RACK_WIDTH * 0.5, 0.0, RACK_WIDTH * 0.5]:
				_box(frame, Vector3(0.16, 0.2, 1.5), Vector3(cx + dx, y, z + 0.75))
			# Two angled blocks per bay make the cradle an empty V.
			for bay: float in [-RACK_WIDTH * 0.25, RACK_WIDTH * 0.25]:
				for side: float in [-1.0, 1.0]:
					var tilt := Basis(Vector3.BACK, side * 0.55)
					_box(saddle, Vector3(0.85, 0.3, 1.2), Vector3(cx + bay + side * 0.72, y + 0.3, z + 0.85), tilt)
	var scorched := StandardMaterial3D.new()
	scorched.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scorched.albedo_color = Color(0.105, 0.085, 0.09)
	_add_mesh("RackBacks", back, scorched)
	_add_mesh("RackFrames", frame, _comic(Color(0.66, 0.44, 0.34)))
	_add_mesh("RackCradles", saddle, _comic(Color(0.72, 0.57, 0.46)))
	# The last few left behind: one tank shell and two drums.
	_add_prop(TANK, Vector3(RACK_X[0] - RACK_WIDTH * 0.25, 8.55, z + 0.85), Vector3(0.0, PI * 0.5, 0.0), 1.15)
	_add_prop(BARREL, Vector3(RACK_X[2] + RACK_WIDTH * 0.25, 11.1, z + 0.85), Vector3(0.0, 0.0, PI * 0.5), 1.3)
	_add_prop(BARREL, Vector3(RACK_X[1] + 2.1, 8.45, z + 0.85), Vector3(0.0, 0.3, 0.0), 1.25)


func _box(st: SurfaceTool, size: Vector3, at: Vector3, basis_: Basis = Basis.IDENTITY) -> void:
	var box := BoxMesh.new()
	box.size = size
	st.append_from(box, 0, Transform3D(basis_, at))


func _comic(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = COMIC
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("roughness_value", 0.9)
	m.set_shader_parameter("specular_strength", 0.1)
	return m


## A prop's model without its collider: the racks are out of reach and change no collision.
func _add_prop(scene: PackedScene, at: Vector3, turn: Vector3, size: float) -> void:
	var prop := scene.instantiate() as Node3D
	for n: Node in prop.find_children("*", "CollisionShape3D", true, false):
		n.get_parent().remove_child(n)
		n.free()
	prop.position = at
	prop.rotation = turn
	prop.scale = Vector3.ONE * size
	add_child(prop)


func _add_mesh(node_name: String, st: SurfaceTool, mat: Material) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
