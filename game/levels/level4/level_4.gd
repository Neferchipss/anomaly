class_name Level4
extends Node3D
## Level 4 assembled from its pieces (#602): Perimeter Trench -> A1 Checkpoint Rampart -> Armory Gallery ->
## A2 Killing Yard -> exit run. Same approach as `Level2`: the pieces are instanced whole and, before they enter
## the tree, this node removes what only makes sense stand-alone (extra sun / sky, their own Player + HUD + spawn
## markers, placeholders, the closet walls at the joints, duplicate wrecks). Piece scene files are untouched; the
## patch nodes in `level_4.tscn` close the joints again around the new openings.
##
## The A2 south wall is replaced (`YardOverlook`) by a lower wall with bars and an invisible barrier above, so the
## Armory Gallery still previews the yard and the arena stays sealed.

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"C4APerimeterTrench": [
		"PlayerSpawn", "Geometry/A1Placeholder", "Geometry/Backdrop/WreckSilhouette",
		"Geometry/Walls/WallWest", "Geometry/Walls/WallEast", "Geometry/Walls/WallEnd",
	],
	&"A1CheckpointRampart": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn", "WreckBackdrop",
		"Geometry/Walls/AlcoveBack", "Geometry/Walls/ExitStubBack",
	],
	&"C4BArmoryGallery": [
		"WorldEnvironment", "DirectionalLight3D", "PlayerSpawn", "GrapplePoints", "Geometry/Yard",
		"Geometry/Backdrop/WreckSilhouette", "Geometry/Floors/Ground", "Geometry/Floors/YardFloor",
		"Geometry/Walls/WallBack", "Geometry/Walls/WallEnd", "Geometry/Walls/MassNorth", "Geometry/Walls/MassWest",
		# stand-in text a player must not read (#2157)
		"Geometry/Story/AmmoCrateStub_1/Label", "Geometry/Story/AmmoCrateStub_2/Label",
		"Geometry/Story/AmmoCrateStub_3/Label", "Geometry/Story/StoryPlaceholder_CommandBunkerStatusBoard/Label",
	],
	&"A2KillingYard": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn", "WreckBackdrop",
		"Geometry/Walls/AlcoveWallBack", "Geometry/Walls/ExitStubBack",
		"Geometry/Walls/SouthWallWest", "Geometry/Walls/SouthWallEast",
	],
}

const L4Reveal := preload("res://levels/level4/l4_reveal.gd")
const FlushTrim := preload("res://levels/flush_trim.gd")

## Spacing of the visible bars on the yard overlook.
const BAR_SPACING_M := 1.6

@export var wreck_path: NodePath = NodePath("WreckBackdrop")
## Horizontal direction from the player to the wreck (straight ahead, -Z, the same direction as every other level).
@export var wreck_direction: Vector3 = Vector3(0.0, 0.0, -1.0)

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
	# the gallery's steel sits flush in its concrete and flickered (#2259)
	FlushTrim.lift(self, {"C4BArmoryGallery/BakedMeshes/BakedMesh_2_m_gunmetal": 0.004})
	_wreck = get_node_or_null(wreck_path) as Node3D
	_build_overlook_bars()
	L4Reveal.apply(self)


## The wreck is on the horizon: it keeps its distance and bearing, so it fills the same share of sky everywhere.
func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _wreck == null:
		return
	var ahead: Vector3 = wreck_direction.normalized() * float(_wreck.get("view_distance_m"))
	_wreck.global_position = Vector3(cam.global_position.x, _wreck.global_position.y, cam.global_position.z) + ahead


## Bars on top of each `YardOverlook/Wall*`, visual only (the `Barrier*` bodies do the blocking).
func _build_overlook_bars() -> void:
	var overlook: Node3D = get_node_or_null(^"YardOverlook") as Node3D
	if overlook == null:
		return
	for wall: CSGBox3D in [overlook.get_node(^"WallWest"), overlook.get_node(^"WallEast")]:
		var count: int = int(wall.size.x / BAR_SPACING_M)
		for i: int in range(count + 1):
			var bar := CSGBox3D.new()
			bar.size = Vector3(0.14, 11.0, 0.14)
			bar.material = wall.material
			bar.position = Vector3(wall.position.x - wall.size.x * 0.5 + i * BAR_SPACING_M, 12.5, wall.position.z)
			overlook.add_child(bar)
