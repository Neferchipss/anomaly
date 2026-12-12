class_name Level1
extends Node3D
## Level 1 assembled from its pieces (#338): Ridge -> A1 Dry Cistern -> Culvert -> A2 Windmill Basin -> exit.
## The pieces are instanced whole (no geometry is copied). Each was built as a stand-alone scene, so before they
## enter the tree this node removes what only makes sense stand-alone: extra sun / sky, their own Player + HUD
## + spawn markers, the walls of the closets used as stand-alone spawn rooms, the culvert's fake A2 floor and
## the duplicate distant wrecks. Piece scene files are untouched.

const InkHullMerge := preload("res://levels/level1/ink_hull_merge.gd")

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"A1DryCistern": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn",
		"Geometry/Walls/EntryAlcoveWallBack", "Geometry/WreckLandmark",
	],
	&"Culvert": [
		"WorldEnvironment", "DirectionalLight3D",
		"Geometry/Section6_ExitSurveyLedge/A2BasinPreviewFloor", "Geometry/WreckSilhouetteCloser",
	],
	&"A2WindmillBasin": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD",
		"Geometry/Walls/EntryTunnelBack",
	],
	&"Ridge": ["Geometry/VistaBackdrop/WreckSilhouette"],
}

## The Ledger reads this when a prop under this node reports Salvage.
var level_id: StringName = &"level_1"

@export var ambience_path: NodePath = NodePath("TraversalAmbience")
## The one wreck kept (the Windmill Basin's). The ambience groans come from it.
@export var wreck_path: NodePath = NodePath("A2WindmillBasin/Geometry/WreckLandmark")

var _ambience: Node = null
var _wreck: Node3D = null


func _enter_tree() -> void:
	for piece_name: StringName in STRIP:
		var piece: Node = get_node_or_null(NodePath(String(piece_name)))
		if piece == null:
			continue
		for rel: String in STRIP[piece_name]:
			var victim: Node = piece.get_node_or_null(NodePath(rel))
			if victim != null:
				victim.get_parent().remove_child(victim)
				victim.free()


func _ready() -> void:
	_ambience = get_node_or_null(ambience_path)
	_wreck = get_node_or_null(wreck_path) as Node3D
	_drop_flat_shadows(self)
	# Contract `tool-unlocks`: a first run starts with no tools (the grapple pocket is seen shut); a replay
	# brings every tool earned since (#1074).
	var unlocks: ToolUnlocks = get_node_or_null(^"Player/ToolUnlocks") as ToolUnlocks
	if unlocks != null:
		unlocks.start_with(ToolUnlocks.earned_tools(Progress.shared()))
	InkHullMerge.merge(self)


func _process(_delta: float) -> void:
	if _ambience == null or _wreck == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		# The wreck is hundreds of metres away; groans would be inaudible there, so point at it from 30-80 m.
		var to_wreck: Vector3 = _wreck.global_position - cam.global_position
		_ambience.set("wreck_offset", to_wreck.normalized() * clampf(to_wreck.length(), 30.0, 80.0))


## #782: floors, ceilings, scatter and tiny CSG pieces stop casting into the sun's shadow map; walls and
## cover keep casting. Per-piece pass so the piece scenes stay untouched.
const NO_SHADOW_WORDS: Array[String] = ["floor", "ceiling", "scatter", "litter", "laundry", "decal", "silt", "rubble", "debris"]


func _drop_flat_shadows(root: Node) -> void:
	for n: Node in root.find_children("*", "CSGShape3D", true, false):
		var csg := n as CSGShape3D
		var lower: String = String(csg.name).to_lower()
		var off: bool = false
		for w: String in NO_SHADOW_WORDS:
			if w in lower:
				off = true
		if not off and csg is CSGBox3D:
			var s: Vector3 = (csg as CSGBox3D).size * csg.global_transform.basis.get_scale().abs()
			off = maxf(s.x, maxf(s.y, s.z)) < 1.0
		if off:
			csg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var dims: Vector3 = ((mi.global_transform * mi.mesh.get_aabb()) as AABB).size
		if maxf(dims.x, maxf(dims.y, dims.z)) < 1.0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
