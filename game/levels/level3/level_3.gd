class_name Level3
extends Node3D
## Level 3 assembled from its pieces (#433): Shanty Overpass -> A1 Slanted Bazaar -> Blast Breach -> A2 Overpass Plaza
## -> exit corridor. Same approach as Level 1 (#338): each piece is instanced whole and, before it enters the tree,
## this node removes what only makes sense stand-alone (extra sun / sky, own Player + HUD + spawn markers, the walls
## that closed each piece's end, the placeholder plaza the Breach looked down on, the duplicate wrecks). Where a
## full-width wall had to let the route through, it is split around a gap instead of removed. Piece scene files are
## untouched. Pieces are laid end to end along -Z; their floors meet at the joins (see the `Join` notes below).

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"ShantyOverpass": [
		"PlayerSpawn", "Geometry/Walls/WallExit", "Geometry/Story/ExitFrame",
	],
	&"A1SlantedBazaar": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn", "CombatMusic",
		"Geometry/Walls/AlcoveBack", "Geometry/Walls/ExitCorridorEnd",
		"Containment/Contain_South", "Containment/Lip_South",
		"Containment/Contain_North", "Containment/Lip_North", "WreckBackdrop",
	],
	&"BlastBreach": [
		"WorldEnvironment", "DirectionalLight3D", "PlayerSpawn", "A2Frame",
		"Geometry/Walls/WallBack", "Geometry/Floors/PlazaFloorBelow",
		"Geometry/Story/ExitFrame", "Geometry/Backdrop/WreckSilhouette",
	],
	&"A2OverpassPlaza": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn",
		"Geometry/Walls/AlcoveWallBack", "Geometry/Walls/ExitStubBack", "Geometry/WreckLandmark",
	],
}

## Half width of the gaps the route passes through (outer width of the alcove / corridor walls it meets).
const ALCOVE_GAP_HALF := 2.7
const CORRIDOR_GAP_HALF := 2.15
const OVERLOOK_GAP_HALF := 3.65
## z (level space) where the Shanty Overpass ends and the A1 alcove begins.
const SHANTY_END_Z := -229.5
## Where the one kept wreck stands, and how much it is scaled: the Shanty's silhouette was sized to fill ~50% of the
## sky from 420 m away, so at ~1000 m it needs 1000 / 420 times the size.
const WRECK_POSITION := Vector3(0.0, -24.0, -1000.0)
const WRECK_SCALE := 2.4
## The overlook's Brute (#1188) walks the real plaza floor here (BlastBreach space): A2's floor top is 0.45 m above the
## breach origin, and x -5..5 at z 1 m past the plaza centre is clear of the piers (z -6.4 and 8.2) and the overpass.
const BRUTE_PREVIEW_PATH := "BlastBreach/Geometry/Story/PlazaBrutePatrol"
const BRUTE_PREVIEW_POS := Vector3(-5.0, 0.45, -254.9)

## Route order of the pieces and the world z each one starts at, for section streaming (#781).
const PIECE_ORDER: Array[String] = ["ShantyOverpass", "A1SlantedBazaar", "BlastBreach", "A2OverpassPlaza"]
const PIECE_STARTS: Array[float] = [0.0, -229.5, -284.4, -518.4]
## Where the wreck lives once streaming has lifted it out of its piece: the beacon seen from every piece.
const WRECK_HOME := "WreckLandmark"

@export var ambience_path: NodePath = NodePath("TraversalAmbience")
## The one wreck kept (the Shanty Overpass' silhouette). The ambience groans come from it.
@export var wreck_path: NodePath = NodePath("ShantyOverpass/Geometry/Backdrop/WreckSilhouette")

var _ambience: Node = null
var _wreck: Node3D = null
var _breach_tools_given: bool = false
## #781: pieces more than one away from the player's piece are hidden and not processed.
var _streaming: LevelStreaming = null
var _piece_starts: PackedFloat32Array = PackedFloat32Array(PIECE_STARTS)
var _player: Node3D = null
var _piece_index: int = -1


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
	var brute: Node3D = get_node_or_null(NodePath(BRUTE_PREVIEW_PATH)) as Node3D
	if brute != null:
		brute.position = BRUTE_PREVIEW_POS
	_open_joins()
	_place_wreck()


func _ready() -> void:
	_ambience = get_node_or_null(ambience_path)
	_wreck = get_node_or_null(wreck_path) as Node3D
	_drop_flat_shadows(self)
	var player: Node = get_node_or_null(^"Player")
	var shanty: Node = get_node_or_null(^"ShantyOverpass")
	if player != null and shanty != null and shanty.has_method(&"apply_entry_tools"):
		shanty.call(&"apply_entry_tools", player)
	var entry: Area3D = get_node_or_null(^"BreachEntry") as Area3D
	if entry != null:
		entry.body_entered.connect(_on_breach_entered)
	_setup_streaming()


## The wreck is seen from the whole route, so it leaves the Shanty Overpass just before that piece switches off.
func _lift_wreck() -> void:
	if _wreck != null and _wreck.get_parent() != self:
		_wreck.reparent(self, true)
		_wreck.name = WRECK_HOME


func _setup_streaming() -> void:
	var pieces: Array[Node3D] = []
	for piece_name: String in PIECE_ORDER:
		var piece := get_node_or_null(NodePath(piece_name)) as Node3D
		if piece != null:
			pieces.append(piece)
	_player = get_node_or_null(^"Player") as Node3D
	_streaming = LevelStreaming.new(pieces, 1)
	_stream_to_player()


## The piece the player stands in (route order); the pieces beside it stay on.
func current_piece_index() -> int:
	return _piece_index


## Re-evaluates the player's piece and switches the pieces if it changed (also called at level start).
func _stream_to_player() -> void:
	if _streaming == null:
		return
	var z: float = _player.global_position.z if _player != null else 0.0
	var idx: int = LevelStreaming.index_for_z(_piece_starts, z)
	if idx != _piece_index:
		_piece_index = idx
		if idx > 1:
			_lift_wreck()
		_streaming.update(idx)


func _process(_delta: float) -> void:
	_stream_to_player()
	if _ambience == null or _wreck == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		# The wreck is hundreds of metres away; groans would be inaudible there, so point at it from 30-80 m.
		var to_wreck: Vector3 = _wreck.global_position - cam.global_position
		_ambience.set("wreck_offset", to_wreck.normalized() * clampf(to_wreck.length(), 30.0, 80.0))


## The Breach hands the player its entry kit (grapple + volley) the first time they step into it.
func _on_breach_entered(body: Node3D) -> void:
	if _breach_tools_given or not body.is_in_group(&"player"):
		return
	_breach_tools_given = true
	var breach: Node = get_node_or_null(^"BlastBreach")
	if breach != null and breach.has_method(&"apply_entry_tools"):
		breach.call(&"apply_entry_tools", body)


## Re-cuts the walls that closed each piece's end so the route can run through to the next piece.
func _open_joins() -> void:
	# Shanty -> A1: the Shanty's end platform stops at the alcove; its end wall moves there with a gap for the alcove.
	var shanty: Node = get_node_or_null(^"ShantyOverpass")
	if shanty != null:
		var floor_box: CSGBox3D = shanty.get_node_or_null(^"Geometry/Floors/PlazaFloor") as CSGBox3D
		if floor_box != null:
			var start_z: float = floor_box.position.z + floor_box.size.z * 0.5
			floor_box.size.z = start_z - SHANTY_END_Z
			floor_box.position.z = (start_z + SHANTY_END_Z) * 0.5
		_add_split_wall(shanty.get_node_or_null(^"Geometry/Walls") as Node3D, "WallExit",
				Vector3(0.0, 2.0, SHANTY_END_Z), Vector3(32.0, 40.0, 1.0), ALCOVE_GAP_HALF)
	# A1 -> Breach: the A1 exit corridor ends in the Breach's yard; plug the rest of the Breach's back wall.
	var a1: Node = get_node_or_null(^"A1SlantedBazaar")
	if a1 != null:
		for side: String in ["Containment/Contain_West", "Containment/Contain_East"]:
			var wall: CSGBox3D = a1.get_node_or_null(NodePath(side)) as CSGBox3D
			if wall != null:
				# end the side containment where the corridor ends (local z -26.8) instead of 31 m past the street
				var top_z: float = wall.position.z + wall.size.z * 0.5
				wall.size.z = top_z + 26.8
				wall.position.z = (top_z - 26.8) * 0.5
	var breach: Node = get_node_or_null(^"BlastBreach")
	if breach != null:
		_add_split_wall(breach.get_node_or_null(^"Geometry/Walls") as Node3D, "WallBack",
				Vector3(0.0, 2.0, 4.5), Vector3(32.0, 40.0, 1.0), CORRIDOR_GAP_HALF)
		# The overlook rail opens onto the plaza's entry alcove.
		_add_split_wall(breach.get_node_or_null(^"Geometry/Story") as Node3D, "OverlookRailSplit",
				Vector3(0.0, 5.1, -229.5), Vector3(30.0, 2.2, 0.6), OVERLOOK_GAP_HALF)
		var old_rail: Node = breach.get_node_or_null(^"Geometry/Story/OverlookRail")
		if old_rail != null:
			old_rail.get_parent().remove_child(old_rail)
			old_rail.free()
		# The side walls ran on to 310 m (through where the plaza now stands): end them at the plaza's south wall.
		for side: String in ["Geometry/Walls/WallWest", "Geometry/Walls/WallEast"]:
			var w: CSGBox3D = breach.get_node_or_null(NodePath(side)) as CSGBox3D
			if w != null:
				var back_z: float = w.position.z + w.size.z * 0.5
				w.size.z = back_z + 236.5
				w.position.z = (back_z - 236.5) * 0.5


## Adds two wall boxes left and right of a centred gap (piece-local space, unrotated parents only).
func _add_split_wall(parent: Node3D, wall_name: String, center: Vector3, size: Vector3, gap_half: float) -> void:
	if parent == null:
		return
	var width: float = size.x * 0.5 - gap_half
	if width <= 0.0:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.17, 0.15)
	material.roughness = 1.0
	for sign_x: int in [-1, 1]:
		var box := CSGBox3D.new()
		box.name = "%s_%s" % [wall_name, "W" if sign_x < 0 else "E"]
		box.use_collision = true
		box.size = Vector3(width, size.y, size.z)
		box.material = material
		box.position = Vector3(sign_x * (gap_half + width * 0.5), center.y, center.z)
		parent.add_child(box)


## Keeps the Shanty's wreck silhouette as the only one and moves it to the far end of the avenue.
func _place_wreck() -> void:
	var wreck: Node3D = get_node_or_null(wreck_path) as Node3D
	if wreck == null:
		return
	wreck.position = WRECK_POSITION
	wreck.scale = Vector3.ONE * WRECK_SCALE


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
