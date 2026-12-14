extends RefCounted
## #1950: in Levels 1-3 a horizon ridge hides the wreck's base, so no sky shows between it and the ground.

## The ground the player sees it from: a level's start, a high place (30 m) and Level 1's far end (its exit).
const VIEWERS := [Vector3(0.0, 2.0, 0.0), Vector3(0.0, 30.0, -30.0), Vector3(115.0, -10.0, -334.0)]
## Level 1's wreck stands 75 m up (#1042), which is what the playtest saw floating.
const LEVELS := {
	"res://levels/level1/level_1.tscn": {"y": 75.0, "share": 0.62},
	"res://levels/level2/level_2.tscn": {"y": 75.0, "share": 0.80},
	"res://levels/level3/level_3.tscn": {"y": 130.0, "share": 1.0},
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
	# Size and direction in the sky: one step bigger per level (2026-12-14).
	if not is_equal_approx(wreck.position.y, want["y"]) or not is_equal_approx(wreck.get("scale_factor"), want["share"]):
		fail("%s: the wreck moved or changed size" % path)
	var ridge: MeshInstance3D = wreck.get_node_or_null("Ridge") as MeshInstance3D
	if ridge == null:
		fail("%s: no horizon ridge under the wreck" % path)
		return
	var model: AABB = _model_bounds(wreck)
	# Every foot of the standing body ends below 18 % of the height; past 42 % across is the torn-off arm.
	var feet_top: float = model.position.y + 0.18 * model.size.y
	var vertices: PackedVector3Array = ridge.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var viewers: Array = VIEWERS if path.contains("level1") else VIEWERS.slice(0, 2)
	for viewer: Vector3 in viewers:
		if wreck.has_method("place_ridge"):
			wreck.call("place_ridge", viewer)
		_check_view(path, wreck, ridge, vertices, viewer, model, feet_top)


func _check_view(path: String, wreck: Node3D, ridge: MeshInstance3D, vertices: PackedVector3Array,
		viewer: Vector3, model: AABB, feet_top: float) -> void:
	var yaws: Array[float] = []
	var covered: float = INF
	var bottom: float = INF
	var to_wreck: float = Vector2(wreck.global_position.x - viewer.x, wreck.global_position.z - viewer.z).length()
	for vertex: Vector3 in vertices:
		var at: Vector3 = ridge.global_transform * vertex
		bottom = minf(bottom, at.y)
		if at.y < -100.0:
			continue
		var flat := Vector2(at.x - viewer.x, at.z - viewer.z)
		yaws.append(flat.angle())
		# Where this crest point lands on the wreck's plane, seen from the viewer.
		var reach: float = (wreck.global_position.z - viewer.z) / (at.z - viewer.z)
		if reach <= 0.0 or flat.length() >= to_wreck:
			continue
		var across: float = viewer.x + (at.x - viewer.x) * reach
		if across >= model.position.x and across <= wreck.global_position.x + 0.40 * model.size.y:
			covered = minf(covered, viewer.y + (at.y - viewer.y) * reach)
	if covered < feet_top:
		fail("%s from %s: ridge covers the wreck to %.1f m, its feet end up to %.1f m"
				% [path, viewer, covered, feet_top])
	if bottom > -300.0:
		fail("%s: ridge stops at %.1f m, sky could show under it from a high place" % [path, bottom])
	# No end to see at any yaw: the crest goes all the way round the viewer.
	yaws.sort()
	var gap: float = yaws[0] + TAU - yaws[-1]
	for i: int in yaws.size() - 1:
		gap = maxf(gap, yaws[i + 1] - yaws[i])
	if gap > deg_to_rad(3.0):
		fail("%s from %s: the ridge has a %.0f degree opening" % [path, viewer, rad_to_deg(gap)])


func _model_bounds(wreck: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node: Node in wreck.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var box: AABB = mesh_node.global_transform * mesh_node.mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds
