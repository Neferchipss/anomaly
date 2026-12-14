class_name Level2
extends Node3D
## Level 2 (#1510): A2 Hanging Derrick -> A1 Slanted Bazaar -> A2 Overpass Plaza -> exit. The arenas join
## alcove to alcove, with no walking connectors: the Derrick's exit opens into the Bazaar's entry alcove and
## the Bazaar's exit corridor into the Plaza's. Same approach as `Level1`: the pieces are instanced whole and,
## before they enter the tree, this node removes what only makes sense stand-alone (extra sun / sky, own
## Player + HUD + spawn markers, the walls that closed each joint, duplicate music and wrecks). Piece scene
## files are untouched; `Joins` in `level_2.tscn` closes what is left open beside each doorway.
##
## Tools (contract `tool-unlocks`): grapple on entry (rage is on by default); the volley gun sits on the
## first join and the satchel on the second, so both arrive where Level 3 handed them out.
##
## The dressing and Ledger layers are the old Level 2 and Level 3 ones. Their items are placed in the old
## levels' space, so `_place_layers` drops whatever belonged to a dropped connector and moves the rest with
## its arena.

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"A2HangingDerrick": [
		"Player", "HUD", "PlayerSpawn",
		"Geometry/Walls/ExitWallBack", "WreckBackdrop",
	],
	&"A1SlantedBazaar": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn", "CombatMusic",
		"Geometry/Walls/AlcoveBack", "Geometry/Walls/ExitCorridorEnd",
		"Containment/Contain_South", "Containment/Lip_South",
		"Containment/Contain_North", "Containment/Lip_North", "WreckBackdrop",
	],
	&"A2OverpassPlaza": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn",
		"Geometry/Walls/AlcoveWallBack", "Geometry/Walls/ExitStubBack", "Geometry/WreckLandmark",
		"GrapplePoints/Grapple_NE_Ledge", # the side task has its own hook there, `Loopback/LoopbackPoint`
	],
}

## #1774: each join wall wears the painted material of a wall in the arena beside it.
const JOIN_PAINT: Dictionary = {
	"Joins/DerrickWest": DERRICK_WALL, "Joins/DerrickEast": DERRICK_WALL,
	"Joins/BazaarWest": BAZAAR_WALL, "Joins/BazaarEast": BAZAAR_WALL,
	"ExitCorridor/WallW": PLAZA_WALL, "ExitCorridor/WallE": PLAZA_WALL, "ExitCorridor/Ceiling": PLAZA_WALL,
	"ExitCorridor/End": PLAZA_WALL, "ExitCorridor/Floor": PLAZA_FLOOR,
	"ExitCorridor/GateDoor": DERRICK_WALL,
}
## #2155: stand-in text, floating lamps (see `l2_reveal.gd`).
const REVEAL := preload("res://levels/level2/l2_reveal.gd")
const DERRICK_WALL := "A2HangingDerrick/Geometry/Walls/ExitWallWest"
const PLAZA_WALL := "A2OverpassPlaza/BakedMeshes/BakedMesh_7_m_wall_lower"
const PLAZA_FLOOR := "A2OverpassPlaza/BakedMeshes/BakedMesh_0_m_asphalt"
const BAZAAR_WALL := "A1SlantedBazaar/Geometry/Walls/ExitCorridorWall_W"

## Section streaming (#780): the three pieces in route order. The joins and the exit corridor stay on.
const PIECE_ORDER: Array[String] = ["A2HangingDerrick", "A1SlantedBazaar", "A2OverpassPlaza"]
## World z of the joins: where the Derrick opens into the Bazaar, and the Bazaar into the Plaza.
const BAZAAR_START_Z := -24.3
const PLAZA_START_Z := -80.2
## Level-wide lights and the beacon live in the Derrick piece; they move to the level root so they outlast it.
const KEPT_FROM_FIRST_PIECE: Array[String] = ["DirectionalLight3D", "WorldEnvironment"]
## #2016: the level's painted sky, set here because the Derrick's scene file keeps its own plain one (NEFER: leave it).
const SKY := preload("res://levels/sky/sky_l2.tres")
const SKY_YAW := -0.349066
const SKY_FOG := Color(0.85, 0.45, 0.31)
const WRECK_HOME := "WreckLandmark"
## Dressing no Level 2 kit loader builds.
const DRESSING_ROOTS: Array[String] = [
	"JunkDressing", "StreetDressing", "Ledger", "L3Ledger", "A2HangingDerrick/Dressing",
	"A1SlantedBazaar/Dressing", "A2OverpassPlaza/Dressing",
]

## Where each arena stood in the old level its layers were authored for. The new spot is the piece's own transform.
const OLD_DERRICK := Transform3D(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(36, 8, -479.8))
const OLD_BAZAAR_ORIGIN := Vector3(0.0, -4.72, -257.4)
const OLD_PLAZA_ORIGIN := Vector3(0.0, -5.37, -544.8)
## Layer items kept (all others belonged to a dropped connector). L2 items move with the Derrick.
const DERRICK_ITEMS: Array[String] = ["Breakables/M10_BermCrate", "Remnants/R4_Spoon", "Toys/YardSign"]
const BAZAAR_ITEMS: Array[String] = [
	"Breakables/M09_RoofCrate", "Breakables/CoverCrate_A1_1", "Breakables/CoverCrate_A1_2",
	"Breakables/CoverCrate_A1_3", "Remnants/R2_RationTag",
]
const PLAZA_ITEMS: Array[String] = [
	"Breakables/M10_OverpassJar", "Breakables/CoverCrate_A2_1", "Breakables/CoverCrate_A2_2",
	"Remnants/R4_WorkCard", "Toys/ShantySign",
]
## #1926: the rest of the level's Ledger (finds that stood on the dropped connectors) at new world spots, to make
## 12 Salvage, 5 Remnants, a padlock Secret, a grapple Secret and the Contraband inside it. Level 1 borrows other
## items of the Level 2 layer, so none of these are its. Arena floors only; piece scenes stay untouched.
const LEDGER_SPOTS: Dictionary = {
	# Derrick floor corners and entry alcove
	"Ledger/Breakables/M06_CatwalkYardCrate": Vector3(17.5, 0.0, 15.5),
	"Ledger/Breakables/M07_CatwalkYardDrum": Vector3(-17.5, 0.0, -15.5),
	"Ledger/Breakables/M08_DeckJar": Vector3(-17.8, 0.0, 15.8),
	"Ledger/Breakables/M09_LandingCrate": Vector3(-3.6, 3.5, 23.0),
	# Bazaar side alleys
	"L3Ledger/Breakables/M01_YardCrate": Vector3(11.8, -4.6, -52.0),
	"L3Ledger/Breakables/M02_YardDrum": Vector3(-11.8, -4.48, -52.3),
	# Plaza: behind the screens under the two north ledges
	"L3Ledger/Breakables/M04_PlazaJunk": Vector3(11.0, -9.27, -121.9),
	"Ledger/Remnants/R3_KeyRing": Vector3(-12.0, -9.27, -120.0),
}
## Secrets: under the Plaza's two overpass abutments, doors facing the middle. No signs: the whole Plaza is inside
## the clearance signs keep from spawn chutes (#854), so the padlock and the hook are what point the way.
const POCKET_SPOTS: Dictionary = {
	"L3Ledger/Secrets/OpenSecret": Transform3D(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(18.8, -9.27, -105.6)),
	"Ledger/Secrets/ToolSecret": Transform3D(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(-18.8, -9.27, -105.6)),
}
## The north-east ledge got the Loopback's health cache after the arena was built: its Pouncer gate stood inside
## the cache walls. It moves to the free front corner of the same ledge (world spot, same facing).
const PLAZA_GATE_PATH := "A2OverpassPlaza/Arena/SpawnPoints/jackal_pouncer_ne_ledge"
const PLAZA_GATE_SPOT := Vector3(16.4, -3.27, -118.2)
## Toys kept from the dropped connectors (D-006), moved to the two quiet ends of the run: the Derrick's entry
## alcove and the far end of the exit corridor.
const TOY_SPOTS: Dictionary = {
	"Ledger/Toys/YardSign": Vector3(3.4, 3.5, 23.2),
	"L3Ledger/Toys/ShantySign": Vector3(9.4, -9.27, -146.3), # 20 m from the Plaza Brute's spawn (test_level_signs)
}
## The Level 3 Remnants carried here take the ids of the two Level 2 ones lost with the dropped connectors,
## so they match the catalog and count for this level (#1517 settles the final totals).
const REMNANT_IDS: Dictionary = {
	"L3Ledger/Remnants/R2_RationTag": &"l2_tin_cup",
	"L3Ledger/Remnants/R4_WorkCard": &"l2_spectacles",
}
## Street dressing around the Plaza keeps this name prefix; the yard, road and breach clusters go.
const PLAZA_DRESSING_PREFIX := "A2"

const START_TOOLS: Array[StringName] = [&"grapple"]

## The Ledger reads this when a prop under this node reports Salvage.
var level_id: StringName = &"level_2"

@export var ambience_path: NodePath = NodePath("TraversalAmbience")
## The one wreck kept (the Derrick's). The ambience groans come from it.
@export var wreck_path: NodePath = NodePath("A2HangingDerrick/Geometry/WreckLandmark")

var _ambience: Node = null
var _wreck: Node3D = null
var _streaming: LevelStreaming = null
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
				_remove(victim)
	_place_layers()
	_paint_sky()
	Level1.paint_joins(self, JOIN_PAINT)


func _paint_sky() -> void:
	var world := get_node_or_null(^"A2HangingDerrick/WorldEnvironment") as WorldEnvironment
	if world == null:
		return
	var environment := world.environment.duplicate() as Environment
	environment.sky = SKY
	environment.sky_rotation = Vector3(0.0, SKY_YAW, 0.0)
	environment.fog_light_color = SKY_FOG
	environment.fog_sky_affect = 0.0
	world.environment = environment


func _remove(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _place_layers() -> void:
	var derrick: Node3D = get_node_or_null(^"A2HangingDerrick") as Node3D
	var bazaar: Node3D = get_node_or_null(^"A1SlantedBazaar") as Node3D
	var plaza: Node3D = get_node_or_null(^"A2OverpassPlaza") as Node3D
	if derrick == null or bazaar == null or plaza == null:
		return
	var from_old: Transform3D = derrick.transform * OLD_DERRICK.affine_inverse()
	var bazaar_shift: Vector3 = bazaar.position - OLD_BAZAAR_ORIGIN
	var plaza_shift: Vector3 = plaza.position - OLD_PLAZA_ORIGIN

	var junk: Node3D = get_node_or_null(^"JunkDressing") as Node3D
	if junk != null:
		junk.transform = from_old
		for group: String in ["RiggersGap", "A1", "Catwalk"]:
			var old_group: Node = junk.get_node_or_null(NodePath(group))
			if old_group != null:
				_remove(old_group)

	var street: Node3D = get_node_or_null(^"StreetDressing") as Node3D
	if street != null:
		street.position = plaza_shift
		for prop: Node in street.get_children():
			if not String(prop.name).begins_with(PLAZA_DRESSING_PREFIX):
				_remove(prop)

	var spots: Array = LEDGER_SPOTS.keys() + POCKET_SPOTS.keys()
	_trim_layer(get_node_or_null(^"Ledger"), DERRICK_ITEMS + _layer_paths(spots, "Ledger/"))
	for path: String in DERRICK_ITEMS:
		var item: Node3D = get_node_or_null(NodePath("Ledger/" + path)) as Node3D
		if item != null:
			item.transform = from_old * item.transform

	_trim_layer(get_node_or_null(^"L3Ledger"), BAZAAR_ITEMS + PLAZA_ITEMS + _layer_paths(spots, "L3Ledger/"))
	for path: String in BAZAAR_ITEMS + PLAZA_ITEMS:
		var item: Node3D = get_node_or_null(NodePath("L3Ledger/" + path)) as Node3D
		if item != null:
			item.position += bazaar_shift if path in BAZAAR_ITEMS else plaza_shift
	for path: String in LEDGER_SPOTS:
		var item: Node3D = get_node_or_null(NodePath(path)) as Node3D
		if item != null:
			item.position = LEDGER_SPOTS[path]
	for path: String in POCKET_SPOTS:
		var item: Node3D = get_node_or_null(NodePath(path)) as Node3D
		if item != null:
			item.transform = POCKET_SPOTS[path]
	var gate: Node3D = get_node_or_null(NodePath(PLAZA_GATE_PATH)) as Node3D
	if gate != null:
		gate.position = (get_node(^"A2OverpassPlaza") as Node3D).transform.affine_inverse() * PLAZA_GATE_SPOT
	_count_for_this_level(get_node_or_null(^"L3Ledger"))
	for path: String in REMNANT_IDS:
		var remnant: Node = get_node_or_null(NodePath(path))
		if remnant != null:
			remnant.set(&"remnant_id", REMNANT_IDS[path])

	for path: String in TOY_SPOTS:
		var toy: Node3D = get_node_or_null(NodePath(path)) as Node3D
		if toy != null:
			toy.position = TOY_SPOTS[path]


static func _layer_paths(paths: Array, prefix: String) -> Array[String]:
	var out: Array[String] = []
	for path: String in paths:
		if path.begins_with(prefix):
			out.append(path.trim_prefix(prefix))
	return out


## Everything left in the Level 3 layer (the pocket contents too) reports to this level.
func _count_for_this_level(layer: Node) -> void:
	if layer == null:
		return
	for node: Node in layer.find_children("*", "", true, false):
		if &"level_id" in node:
			node.set(&"level_id", level_id)


## Removes every marked prop, Remnant, Secret, sign and toy of a Ledger layer that is not listed in `keep`.
func _trim_layer(layer: Node, keep: Array[String]) -> void:
	if layer == null:
		return
	for group: String in ["Breakables", "Remnants", "Secrets", "Signs", "Toys"]:
		var holder: Node = layer.get_node_or_null(NodePath(group))
		if holder == null:
			continue
		for item: Node in holder.get_children():
			if not ("%s/%s" % [group, item.name]) in keep:
				_remove(item)


func _ready() -> void:
	_ambience = get_node_or_null(ambience_path)
	_wreck = get_node_or_null(wreck_path) as Node3D
	_drop_flat_shadows(self)
	_setup_loopback()
	REVEAL.apply(self)
	var unlocks: Node = get_node_or_null(^"Player/ToolUnlocks")
	if unlocks != null:
		# A replay adds every tool earned since (#1074).
		unlocks.call(&"start_with", START_TOOLS + ToolUnlocks.earned_tools(Progress.shared()))
	for dressing: String in DRESSING_ROOTS:
		var root := get_node_or_null(NodePath(dressing)) as Node3D
		if root != null:
			LevelStreaming.apply_visibility_range(root, true)
	_setup_streaming()


func _setup_streaming() -> void:
	for node_name: String in KEPT_FROM_FIRST_PIECE:
		var node: Node = get_node_or_null(NodePath("%s/%s" % [PIECE_ORDER[0], node_name]))
		if node != null:
			node.reparent(self)
	if _wreck != null and _wreck.get_parent() != self:
		_wreck.reparent(self, true)
		_wreck.name = WRECK_HOME
	var pieces: Array[Node3D] = []
	for piece_name: String in PIECE_ORDER:
		pieces.append(get_node_or_null(NodePath(piece_name)) as Node3D)
	_player = get_node_or_null(^"Player") as Node3D
	_streaming = LevelStreaming.new(pieces, 1)
	_stream_to_player()


## Route index of the piece a world point is in. The route runs straight down -z.
static func piece_index_at(p: Vector3) -> int:
	if p.z > BAZAAR_START_Z:
		return 0
	return 1 if p.z > PLAZA_START_Z else 2


## Switches the pieces if the player changed piece (also the immediate pass at level start).
func _stream_to_player() -> void:
	if _streaming == null or _player == null:
		return
	var idx: int = piece_index_at(_player.global_position)
	if idx != _piece_index:
		_piece_index = idx
		_streaming.update(idx)


## Side task (#1515): a release pad in the exit corridor loops the player back into the Plaza. Until then the
## hook over the NE satchel ledge is off (black-and-bone chevron posts beside it) and the health cache on the
## ledge is shut behind a blast shutter.
func _setup_loopback() -> void:
	var pad: Area3D = get_node_or_null(^"Loopback/ReleasePad") as Area3D
	if pad == null:
		return
	# the real Player is in no group, so the pad asks for a body that can be launched
	pad.body_entered.connect(func(body: Node3D) -> void:
		if body is CharacterBody3D and body.has_method(&"launch"):
			open_loopback.call_deferred())


## Lights the hook, takes the chevrons away and opens the cache. Safe to call twice.
func open_loopback() -> void:
	var point: Node = get_node_or_null(^"Loopback/LoopbackPoint")
	if point == null or bool(point.get(&"enabled")):
		return
	point.set(&"enabled", true)
	get_node(^"Loopback/LoopbackShutter").call(&"unlock")
	for mark: String in ["LockedMarkW", "LockedMarkE"]:
		(get_node("Loopback/" + mark) as Node3D).visible = false
	(get_node(^"Loopback/OpenLight") as Light3D).light_energy = 2.0


func _process(_delta: float) -> void:
	_stream_to_player()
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
