extends Node3D
## Proof-only overlay (#433): draws the Level 3 route and labels each piece. Not part of the game.

const ROUTE: Array[Vector3] = [
	Vector3(0, 40, -2), Vector3(0, 40, -229), Vector3(0, 40, -284), Vector3(0, 40, -300),
	Vector3(0, 40, -540), Vector3(0, 40, -562), Vector3(8, 40, -578), Vector3(8, 40, -584),
]
const LABELS: Array = [
	["1 SHANTY OVERPASS (start)", Vector3(26, 40, -110)],
	["2 SLANTED BAZAAR", Vector3(-26, 40, -255)],
	["3 BLAST BREACH", Vector3(26, 40, -400)],
	["4 OVERPASS PLAZA", Vector3(-26, 40, -555)],
	["EXIT", Vector3(22, 40, -583)],
]


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.albedo_color = Color(1, 0.1, 0.9)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	for p: Vector3 in ROUTE:
		mesh.surface_add_vertex(p + Vector3(-1.5, 0, 0))
		mesh.surface_add_vertex(p + Vector3(1.5, 0, 0))
	mesh.surface_end()
	var line := MeshInstance3D.new()
	line.mesh = mesh
	line.top_level = true
	add_child(line)
	for entry: Array in LABELS:
		var l := Label3D.new()
		l.text = entry[0]
		l.top_level = true
		l.position = entry[1]
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.pixel_size = 0.35
		l.font_size = 32
		l.outline_size = 16
		# labels left of the route are right-aligned, right-hand ones left-aligned
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if l.position.x < 0.0 else HORIZONTAL_ALIGNMENT_LEFT
		l.modulate = Color(1, 1, 0.2)
		l.no_depth_test = true
		l.shaded = false
		add_child(l)
