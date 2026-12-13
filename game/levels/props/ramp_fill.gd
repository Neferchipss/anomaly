class_name RampFill
extends Node3D
## #1946: the solid wedge under a ramp slab, so a ramp is not a floating plank with open air below. Give this node
## the ramp box's transform and `ramp_size`; the wedge runs from the floor (`floor_y`, parent space) up to the
## slab's middle plane, so the walking surface is untouched. It builds its own mesh and convex collider.

## Size of the ramp box this fills; the sloped side is the longer of x / z that tilts.
@export var ramp_size := Vector3(3.0, 0.4, 4.0)
## Floor the ramp stands on, in the parent's space.
@export var floor_y: float = 0.0
## The drawn ramp, whose material the wedge wears: the first of these that exists (the blockout's CSG box, else the
## baked scene's merged mesh), so both scenes hold the same list.
@export var material_sources: Array[NodePath] = []


func _ready() -> void:
	var points: PackedVector3Array = wedge_points()
	# Only the two sides are ever seen (the slope is inside the slab, the back and floor are against solids),
	# and the Dry Cistern has no triangles to spare (`test_perf_budget`).
	var faces: Array = [[0, 2, 4], [1, 5, 3]]
	var centre := Vector3.ZERO
	for p: Vector3 in points:
		centre += p / points.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in faces:
		var a: Vector3 = points[face[0]]
		var normal: Vector3 = (points[face[1]] - a).cross(points[face[2]] - a).normalized()
		var outward: bool = normal.dot(a - centre) > 0.0
		if not outward:
			normal = -normal
		for i: int in range(1, face.size() - 1):
			# Godot's front faces wind clockwise.
			var tri: Array = [a, points[face[i + 1]], points[face[i]]] if outward else [a, points[face[i]], points[face[i + 1]]]
			for v: Vector3 in tri:
				st.set_normal(normal)
				st.add_vertex(v)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = st.commit()
	mesh.material_override = _material()
	# The slab above already casts the ramp's shadow.
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var body := StaticBody3D.new()
	body.name = "Body"
	# Like the baked arena colliders: stays solid when section streaming disables the piece.
	body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	add_child(body)


## The wedge's six corners in local space: foot (2), back bottom (2), back top (2); even = one side, odd = the other.
func wedge_points() -> PackedVector3Array:
	var xf: Transform3D = transform
	var along_x: bool = absf(xf.basis.x.y) > absf(xf.basis.z.y)
	var up_dir: Vector3 = (xf.basis.x if along_x else xf.basis.z).normalized()
	if up_dir.y < 0.0:
		up_dir = -up_dir
	var side: Vector3 = (xf.basis.z if along_x else xf.basis.x).normalized()
	var length: float = ramp_size.x if along_x else ramp_size.z
	# Just inside the slab's sides, so the two never z-fight.
	var half_width: float = (ramp_size.z if along_x else ramp_size.x) * 0.5 - 0.02
	var head: Vector3 = xf.origin + up_dir * (length * 0.5 - 0.02)
	var foot: Vector3 = xf.origin + up_dir * ((floor_y - xf.origin.y) / up_dir.y)
	var back := Vector3(head.x, floor_y, head.z)
	var to_local: Transform3D = xf.affine_inverse()
	var out := PackedVector3Array()
	for p: Vector3 in [foot, back, head]:
		out.append(to_local * (p - side * half_width))
		out.append(to_local * (p + side * half_width))
	return out


func _material() -> Material:
	for path: NodePath in material_sources:
		var source: Node = get_node_or_null(path)
		if source is MeshInstance3D:
			return (source as MeshInstance3D).get_active_material(0)
		if source is CSGBox3D:
			return (source as CSGBox3D).material
	return null
