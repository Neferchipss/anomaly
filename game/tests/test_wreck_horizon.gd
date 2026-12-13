extends RefCounted
## #1950: in Levels 1-3 a horizon ridge hides the wreck's base, so no sky shows between it and the ground.

## Level 1's wreck stands 75 m up (#1042), which is what the playtest saw floating.
const LEVELS := {
	"res://levels/level1/level_1.tscn": {"y": 75.0, "share": 0.20},
	"res://levels/level2/level_2.tscn": {"y": -4.0, "share": 0.35},
	"res://levels/level3/level_3.tscn": {"y": 4.0, "share": 0.75},
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_ridge_hides_the_wreck_base_in_levels_1_to_3() -> void:
	for path: String in LEVELS:
		var level: Node = (load(path) as PackedScene).instantiate()
		var wreck: Node3D = level.get_node("WreckBackdrop") as Node3D
		level.remove_child(wreck)
		wreck.owner = null
		level.free()
		(Engine.get_main_loop() as SceneTree).root.add_child(wreck)
		_check(path, wreck)
		wreck.get_parent().remove_child(wreck)
		wreck.free()


func _check(path: String, wreck: Node3D) -> void:
	var want: Dictionary = LEVELS[path]
	# Size and direction in the sky are unchanged.
	if not is_equal_approx(wreck.position.y, want["y"]) or not is_equal_approx(wreck.get("scale_factor"), want["share"]):
		fail("%s: the wreck moved or changed size" % path)
	var ridge: MeshInstance3D = wreck.get_node_or_null("Ridge") as MeshInstance3D
	if ridge == null:
		fail("%s: no horizon ridge under the wreck" % path)
		return
	var model: AABB = _model_bounds(wreck)
	var far_layer: PackedVector3Array = ridge.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var lowest_crest: float = INF
	var bottom: float = INF
	var nearest: float = INF
	for vertex: Vector3 in far_layer:
		var at: Vector3 = wreck.global_transform * (ridge.transform * vertex)
		nearest = minf(nearest, at.z)
		bottom = minf(bottom, at.y)
		# Vertices come in (bottom, crest) pairs; only the crest is above the wreck's base level.
		if at.y > -100.0 and at.x >= model.position.x and at.x <= wreck.global_position.x + 0.40 * model.size.y:
			lowest_crest = minf(lowest_crest, at.y)
	# Every foot of the standing body ends below 18 % of the height; past 42 % across is the torn-off arm.
	# Seen from a high place (30 m), the nearer ridge must still reach that far up the wreck.
	var away: float = absf(wreck.global_position.z)
	var covered: float = 30.0 + (lowest_crest - 30.0) * away / (away - (nearest - wreck.global_position.z))
	var feet_top: float = model.position.y + 0.18 * model.size.y
	if covered < feet_top:
		fail("%s: ridge covers the wreck to %.1f m, its feet end up to %.1f m" % [path, covered, feet_top])
	if bottom > -300.0:
		fail("%s: ridge stops at %.1f m, sky could show under it from a high place" % [path, bottom])
	if nearest < model.end.z:
		fail("%s: ridge is not in front of the wreck" % path)


func _model_bounds(wreck: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node: Node in wreck.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var box: AABB = mesh_node.global_transform * mesh_node.mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds
