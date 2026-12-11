extends Node3D
## Proof viewer for the overhead machine (#1116): looks up at it through a round opening, as from the hall floor.
## `time_s` picks the pose; `mask` off shows the bare band for the contact sheet.

const OPENING_RADIUS_M := 3.5
const CEILING_BELOW_M := 2.2
const CEILING_COLOR := Color("1d1415")
const LIP_COLOR := Color("4e312d")

@export var time_s: float = 0.0
@export var mask: bool = true


func _ready() -> void:
	($Machine as Node3D).call("set_time", time_s)
	if mask:
		_add_ring("Ceiling", OPENING_RADIUS_M + 0.35, 80.0, -CEILING_BELOW_M, CEILING_COLOR)
		_add_ring("Lip", OPENING_RADIUS_M, OPENING_RADIUS_M + 0.35, -CEILING_BELOW_M - 0.01, LIP_COLOR)


func _add_ring(label: String, inner: float, outer: float, y: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 64
	for i: int in steps:
		var a := Vector3(cos(TAU * i / steps), 0, sin(TAU * i / steps))
		var b := Vector3(cos(TAU * (i + 1) / steps), 0, sin(TAU * (i + 1) / steps))
		var up := Vector3(0, y, 0)
		for v: Vector3 in [a * inner, a * outer, b * outer, a * inner, b * outer, b * inner]:
			st.add_vertex(v + up)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = st.commit()
	mi.material_override = material
	add_child(mi)
