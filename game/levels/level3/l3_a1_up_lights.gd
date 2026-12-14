extends Node3D
## #2256: thin warm-white light along the way up (the street ramp, roof edges, bridges, walkways), so the roofs read
## as somewhere to go from the first view. One merged unshaded mesh (one draw); visual only, no collision. Bone white
## like the exit lamps: none of the reserved colours. Points are in this node's space, which carries the street's tilt.

const COLOR := Color(1.0, 0.945, 0.84)
const WIDE := 0.09
## [from, to] of each strip, along a walkable edge.
const STRIPS: Array = [
	# the street ramp: both edges, foot to head
	[Vector3(1.55, 0.04, 19.5), Vector3(1.55, 4.54, 9.1)],
	[Vector3(4.25, 0.04, 19.5), Vector3(4.25, 4.54, 9.1)],
	# roof edges over the street
	[Vector3(-4.93, 4.54, -22.0), Vector3(-4.93, 4.54, -1.0)],
	[Vector3(-4.93, 4.54, 4.0), Vector3(-4.93, 4.54, 11.0)],
	[Vector3(4.93, 4.54, -22.0), Vector3(4.93, 4.54, -4.0)],
	[Vector3(4.93, 4.54, 1.0), Vector3(4.93, 4.54, 9.1)],
	# bridge edges (the north bridge's near edge leaves the ramp's mouth open)
	[Vector3(-5.0, 4.53, 9.08), Vector3(1.5, 4.53, 9.08)],
	[Vector3(-5.0, 4.53, 6.92), Vector3(5.0, 4.53, 6.92)],
	[Vector3(-5.0, 4.53, -13.12), Vector3(5.0, 4.53, -13.12)],
	# the alley walkways
	[Vector3(-11.45, 4.54, -1.0), Vector3(-11.45, 4.54, 4.0)],
	[Vector3(11.45, 4.54, -4.0), Vector3(11.45, 4.54, 1.0)],
]
## Cross bars up the street ramp, at these fractions of its length.
const RAMP_BARS: Array[float] = [0.04, 0.22, 0.4, 0.58, 0.76, 0.94]


func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strip: Array in STRIPS:
		_bar(st, strip[0], strip[1], WIDE)
	for f: float in RAMP_BARS:
		var left: Vector3 = (STRIPS[0][0] as Vector3).lerp(STRIPS[0][1], f)
		var right: Vector3 = (STRIPS[1][0] as Vector3).lerp(STRIPS[1][1], f)
		_bar(st, left, right, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COLOR
	var mesh := MeshInstance3D.new()
	mesh.name = "Strips"
	mesh.mesh = st.commit()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


## A square bar of side `wide` from `a` to `b`.
func _bar(st: SurfaceTool, a: Vector3, b: Vector3, wide: float) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(wide, wide * 0.6, a.distance_to(b))
	var z: Vector3 = (b - a).normalized()
	var x: Vector3 = Vector3.UP.cross(z).normalized()
	st.append_from(box, 0, Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5))
