extends RefCounted
## #1717: the spoon is one piece. Every triangle's extent along the long axis, merged, must make one
## interval: a bowl floating off its handle leaves a gap (3 cm before the fix).

const SPOON := preload("res://art/props/remnants/spoon.tscn")
const MAX_GAP := 0.002

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_spoon_has_no_gap_along_its_long_axis() -> void:
	var model := SPOON.instantiate() as MeshInstance3D
	var size := model.mesh.get_aabb().size
	var axis := size.max_axis_index()
	var faces := model.mesh.get_faces()
	model.free()

	var spans: Array[Vector2] = []
	for i in range(0, faces.size(), 3):
		var a: float = faces[i][axis]
		var b: float = faces[i + 1][axis]
		var c: float = faces[i + 2][axis]
		spans.append(Vector2(minf(a, minf(b, c)), maxf(a, maxf(b, c))))
	if spans.is_empty():
		fail("spoon mesh has no triangles")
		return
	spans.sort_custom(func(l: Vector2, r: Vector2) -> bool: return l.x < r.x)

	var reach := spans[0].y
	for span in spans:
		if span.x - reach > MAX_GAP:
			fail("gap of %.1f mm along the spoon at %.3f m" % [(span.x - reach) * 1000.0, reach])
		reach = maxf(reach, span.y)
