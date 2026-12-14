extends RefCounted
## #2155: picture-only fixes from the reveal walk, applied by `level_2.gd` once the level is up. No collision.

const POST_HEIGHT := 0.77
## From the lamp's centre down to the middle of its post (the housing is 0.26 tall).
const POST_DROP := 0.13 + POST_HEIGHT * 0.5
const POST_COLOR := Color(0.14, 0.12, 0.12)


static func apply(level: Node) -> void:
	_stand_lamps_on_posts(level)
	_blank_stand_in_signs(level)
	_hold_stand_in_captions(level)


## The breadcrumb lamps' housings float 0.9 m up. One MultiMesh of thin posts per group, so one draw each.
static func _stand_lamps_on_posts(level: Node) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, POST_HEIGHT, 0.08)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = POST_COLOR
	mat.roughness = 1.0
	for lamps: Node in level.find_children("BreadcrumbLamps", "BreadcrumbLamps", true, false):
		var points: Array[Node3D] = (lamps as BreadcrumbLamps).lamp_points()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = points.size()
		for i: int in points.size():
			multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i].position + Vector3.DOWN * POST_DROP))
		var posts := MultiMeshInstance3D.new()
		posts.name = "Posts"
		posts.multimesh = multi
		posts.material_override = mat
		posts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamps.add_child(posts)


## A sign still reading "SIGN TEXT 06" stays a weathered blank board until the real line is written.
static func _blank_stand_in_signs(level: Node) -> void:
	for label: Label3D in level.find_children("*", "Label3D", true, false):
		if label.text.begins_with("SIGN TEXT"):
			label.visible = false


## A story beat whose only text is its "[STORY BEAT: …]" placeholder is marked as already told on the HUD. A line
## written in `story_lines.tres` shows as usual.
static func _hold_stand_in_captions(level: Node) -> void:
	var captions := level.get_node_or_null(^"HUD/StoryCaptions") as StoryCaptions
	if captions == null or captions.lines == null:
		return
	var shown: Dictionary = captions.get(&"_shown")
	for marker: Node in level.find_children("StoryBeat_*", "Node3D", true, false):
		var meta: String = str(marker.get_meta(StoryCaptions.META, ""))
		if captions.lines.text_for(String(marker.name), meta).begins_with("[STORY BEAT"):
			shown[marker.get_instance_id()] = true
