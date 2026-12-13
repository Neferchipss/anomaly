class_name BossSlagRamp
extends StaticBody3D
## The slag heap a torn Piston Arm leaves (#1547, DESIGN -> Final boss): a walkable wedge along the
## fallen arm, from the floor ring up to the catwalk edge at the arm's wall socket. Built in the arm's
## space: local -Z points at the core, z = 0 is the socket. `BossArm` adds and removes it.

const RUN_M := 12.5
const WIDTH_M := 3.2
## Flat spill past the socket onto the catwalk (an arm mounted inside the catwalk edge still reaches it).
const LIP_M := 2.5
const LIP_RISE_M := 0.02
const BODY_RADIUS_M := 0.45
const BODY_HEIGHT_M := 1.8
const CHUNKS := 64
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const HEAP_COLOR := Color(0.21, 0.18, 0.18)
const CHUNK_COLOR := Color(0.34, 0.29, 0.27)

static var _heap_mat: ShaderMaterial
static var _chunk_mat: ShaderMaterial

## Floor ring and catwalk heights in the arm's space.
var floor_y: float = 0.0
var top_y: float = 6.5


func setup(floor_local_y: float, catwalk_local_y: float) -> void:
	name = "SlagRamp"
	floor_y = floor_local_y
	top_y = catwalk_local_y + LIP_RISE_M
	collision_mask = 0
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [-WIDTH_M * 0.5, WIDTH_M * 0.5]:
		points.append_array([Vector3(x, floor_y, -RUN_M), Vector3(x, top_y, 0.0),
				Vector3(x, top_y, LIP_M), Vector3(x, floor_y, LIP_M)])
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	_build_heap()
	_build_chunks()


## Height of the walk surface at `z` (arm space).
func surface_y(z: float) -> float:
	return lerpf(floor_y, top_y, clampf((z + RUN_M) / RUN_M, 0.0, 1.0))


## True when a body standing at `feet` (arm space) would be caught inside the heap.
func would_trap(feet: Vector3) -> bool:
	return absf(feet.x) < WIDTH_M * 0.5 + BODY_RADIUS_M \
			and feet.z > -RUN_M - BODY_RADIUS_M and feet.z < LIP_M + BODY_RADIUS_M \
			and feet.y < surface_y(feet.z) - 0.1 and feet.y + BODY_HEIGHT_M > floor_y


static func _material(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", color)
	mat.set_shader_parameter(&"roughness_value", 0.93)
	mat.set_shader_parameter(&"specular_strength", 0.08)
	return mat


func _build_heap() -> void:
	if _heap_mat == null:
		_heap_mat = _material(HEAP_COLOR)
		_chunk_mat = _material(CHUNK_COLOR)
	var l := -WIDTH_M * 0.5
	var r := WIDTH_M * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var foot_l := Vector3(l, floor_y, -RUN_M)
	var foot_r := Vector3(r, floor_y, -RUN_M)
	var head_l := Vector3(l, top_y, 0.0)
	var head_r := Vector3(r, top_y, 0.0)
	var lip_l := Vector3(l, top_y, LIP_M)
	var lip_r := Vector3(r, top_y, LIP_M)
	var base_l := Vector3(l, floor_y, LIP_M)
	var base_r := Vector3(r, floor_y, LIP_M)
	# slope, lip, left side, right side (the back and bottom sit in the wall and floor)
	for tri: Array in [[foot_l, head_l, head_r], [foot_l, head_r, foot_r],
			[head_l, lip_l, lip_r], [head_l, lip_r, head_r],
			[foot_l, base_l, lip_l], [foot_l, lip_l, head_l],
			[foot_r, lip_r, base_r], [foot_r, head_r, lip_r]]:
		for v: Vector3 in [tri[0], tri[2], tri[1]]: # Godot's front faces wind clockwise
			st.add_vertex(v)
	st.generate_normals()
	var heap := MeshInstance3D.new()
	heap.name = "Heap"
	heap.mesh = st.commit()
	heap.material_override = _heap_mat
	add_child(heap)


## Broken plate and rubble, bigger along the edges so the middle reads as the way up.
func _build_chunks() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = box
	multi.instance_count = CHUNKS
	var rng := RandomNumberGenerator.new()
	rng.seed = 1547
	for i: int in CHUNKS:
		var edge: bool = i < CHUNKS * 2 / 3
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var x: float = side * rng.randf_range(0.42, 0.55) * WIDTH_M if edge else rng.randf_range(-0.3, 0.3) * WIDTH_M
		var z: float = rng.randf_range(-RUN_M, 0.4)
		var size := Vector3(rng.randf_range(0.35, 0.9), rng.randf_range(0.2, 0.55), rng.randf_range(0.35, 0.9))
		if not edge:
			size = Vector3(size.x, 0.1, size.z)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.0, TAU),
				rng.randf_range(-0.4, 0.4)))
		multi.set_instance_transform(i, Transform3D(tilt.scaled_local(size), Vector3(x, surface_y(z), z)))
	var chunks := MultiMeshInstance3D.new()
	chunks.name = "Rubble"
	chunks.multimesh = multi
	chunks.material_override = _chunk_mat
	add_child(chunks)
