class_name Level2
extends Node3D
## Level 2 assembled from its pieces (#432): Rigger's Gap -> A1 Crusher Pit -> Cable Catwalk -> A2 Hanging Derrick
## -> exit run. Same approach as `Level1`: the pieces are instanced whole and, before they enter the tree, this
## node removes what only makes sense stand-alone (extra sun / sky, their own Player + HUD + spawn markers, the
## closet walls at the joints, duplicate wrecks and music). Piece scene files are untouched; the patch nodes in
## `level_2.tscn` (`GapExitWalls`, `CatwalkPatch`, `ExitRun`) close the joints again around the new openings.
##
## The player starts with no grapple (contract `tool-unlocks`: Level 2 = none until the Rigger's Gap); the
## pickup on the perch hands it over.

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"RiggersGap": [
		"Geometry/Walls/WallExit", "Geometry/Story/ExitFrame", "Geometry/Backdrop/WreckSilhouette",
	],
	&"A1CrusherPit": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn", "CombatMusic",
		"Geometry/Walls/AlcoveWallBack", "Geometry/Walls/ExitWallBack", "Geometry/WreckLandmark",
	],
	&"CableCatwalk": [
		"WorldEnvironment", "DirectionalLight3D",
		"Geometry/Walls/WallBack", "Geometry/Walls/WallEast", "Geometry/Walls/ExitFrame",
		"Geometry/Backdrop/WreckSilhouette", "Geometry/Backdrop/OverlookView",
	],
	&"A2HangingDerrick": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn",
		"Geometry/Walls/AlcoveWallBack", "Geometry/Walls/ExitWallBack",
	],
}

## The kit of a first run; a replay starts with `ToolUnlocks.earned_tools()` instead (#1074).
const START_TOOLS: Array[StringName] = []

## The Ledger reads this when a prop under this node reports Salvage.
var level_id: StringName = &"level_2"

@export var ambience_path: NodePath = NodePath("TraversalAmbience")
## The one wreck kept (the Derrick's). The ambience groans come from it.
@export var wreck_path: NodePath = NodePath("A2HangingDerrick/Geometry/WreckLandmark")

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
	var unlocks: Node = get_node_or_null(^"Player/ToolUnlocks")
	if unlocks != null:
		unlocks.call(&"start_with", START_TOOLS + ToolUnlocks.earned_tools(Progress.shared()))
		var gap: Node = get_node_or_null(^"RiggersGap")
		if gap != null and gap.has_signal(&"grapple_granted"):
			gap.connect(&"grapple_granted", func() -> void: unlocks.call(&"unlock", &"grapple"))


func _process(_delta: float) -> void:
	if _ambience == null or _wreck == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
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
