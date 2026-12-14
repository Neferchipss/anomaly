class_name Level3
extends Node3D
## Level 3 (#1511, DESIGN "Levels: 3 levels + the boss"): A1 Checkpoint Rampart -> A2 Killing Yard -> A1 Furnace
## Foundry -> exit into the boss stage. The three arenas are the Level 4 and 5 pieces instanced whole, joined door to
## door (no walking connectors). Before they enter the tree this node removes what only makes sense stand-alone
## (extra sky / sun, their own Player + HUD + spawn markers, the walls that closed the joins). Piece scene files are
## untouched; `level_3.tscn` adds the small patches at the two seams and the exit run.
##
## The Foundry sits at y 0 (its Kite height band is in world space); the Yard is 5 m up and the Rampart 8.5 m up, so
## each piece's exit floor meets the next one's entry floor.

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"A1CheckpointRampart": [
		"Player", "HUD", "PlayerSpawn", "WreckBackdrop", "Geometry/Walls/ExitStubBack",
	],
	&"A2KillingYard": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn", "WreckBackdrop",
		"Geometry/Walls/AlcoveWallBack", "Geometry/Walls/ExitStubBack",
	],
	&"A1Foundry": [
		"WorldEnvironment", "Player", "HUD", "PlayerSpawn",
		"Geometry/Entry/AlcoveBack", "Geometry/ExitStub/StubEnd",
	],
	## The Level 5 and 4 Ledgers were mostly on the dropped walks. What stays in the arenas is kept, and the finds
	## `FIND_SPOTS` moves in (#1927) come along; the rest goes.
	&"L3Ledger": [
		"Breakables/M03_PistonLamp", "Breakables/M04_PistonJunk", "Breakables/M05_OverlookJar",
		"Breakables/M08_LandingLamp", "Breakables/M09_LandingJunk", "Breakables/M10_DeckCrate", "Remnants", "Secrets",
		"Signs", "Toys/PistonShell",
	],
	&"L4Ledger": [
		"Breakables/M02_TeethDrum", "Breakables/M07_ArmoryLamp", "Breakables/M08_DeckJunk", "Breakables/M09_DeckCrate",
		"Signs/Sign_TrenchScrawl", "Signs/Sign_GateChalk", "Signs/Tableau_Barricade",
	],
}

## #1774: each seam patch wears the painted material of a wall in the arena beside it.
const JOIN_PAINT: Dictionary = {
	"Seams/RampartJambW": RAMPART_WALL, "Seams/RampartJambE": RAMPART_WALL,
	"Seams/FoundryLintel": FOUNDRY_WALL,
	"ExitRun/WallWest": FOUNDRY_WALL, "ExitRun/WallEast": FOUNDRY_WALL, "ExitRun/WallBack": FOUNDRY_WALL,
	"ExitRun/Ceiling": FOUNDRY_WALL, "ExitRun/Floor": FOUNDRY_FLOOR,
}
const RAMPART_WALL := "A1CheckpointRampart/Geometry/Walls/BakedMeshes/BakedMesh_3_m_alcove"
const FOUNDRY_WALL := "A1Foundry/BakedMeshes/BakedMesh_0_m_wall"
const FOUNDRY_FLOOR := "A1Foundry/BakedMeshes/BakedMesh_7_m_floor"

## Full kit from the start.
const START_TOOLS: Array[StringName] = [&"grapple", &"volley", &"satchel"]

## Where the Level 4 dressing and Ledger were built for, and which of its nodes (name prefix) belong to an arena kept here.
const L4_PIECES: Dictionary = {
	"A1": [&"A1CheckpointRampart", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, -252.2))],
	"Yard": [&"A2KillingYard", Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(-63.1, -3.16, -455.0))],
}
## Which arena each kept Level 4 Ledger prop stands in.
const L4_LEDGER_SPOTS: Dictionary = {&"M05_RampartDrum": "A1", &"M10_YardJar": "Yard"}
## #1927: the finds moved off the dropped walks into the arenas, level-space spot (feet) of each. With the four that
## stayed (M05, M10, M06, M07) and the two props inside the open Secret, the level holds 12 Salvage, 5 Remnants (the
## fifth is in the tool Secret), 2 Secrets and the Contraband.
const FIND_SPOTS: Dictionary = {
	# Checkpoint Rampart: south-west corner, the north-west satchel ledge, behind the west bunker, on the east bunker
	"L4Ledger/Breakables/M01_YardCrate": Vector3(-14.8, 8.5, -7.8),
	"L4Ledger/Breakables/M06_ArmoryCrate": Vector3(-12.5, 14.7, -32.0),
	"L4Ledger/Remnants/R1_TinCup": Vector3(-14.5, 8.5, -25.5),
	"L4Ledger/Remnants/R2_Spectacles": Vector3(10.5, 14.5, -15.0),
	# Killing Yard: the south-east terrace and the two raised bunker tops
	"L4Ledger/Breakables/M03_TrenchLamp": Vector3(27.5, 8.3, -51.0),
	"L4Ledger/Breakables/M04_RimJunk": Vector3(-24.5, 11.5, -83.0),
	"L4Ledger/Remnants/R3_KeyRing": Vector3(18.5, 11.0, -87.0),
	# Furnace Foundry: the corners
	"L3Ledger/Breakables/M01_YardCrate": Vector3(-23.0, 0.0, -117.5),
	"L3Ledger/Breakables/M02_YardDrum": Vector3(11.0, 0.0, -149.5),
	"L4Ledger/Remnants/R4_Spoon": Vector3(-23.5, 0.0, -149.0),
	# along the side walls, away from the Brute gates they used to stand in front of
	"L3Ledger/Breakables/M06_FoundryDrum": Vector3(-26.2, 0.0, -124.0),
	"L3Ledger/Breakables/M07_FoundryCrate": Vector3(14.2, 0.0, -139.0),
	# Secrets: the padlock one against the Yard's east wall between its gates, the tool one behind the Rampart's drop-in (south-east
	# corner), its sign up in the start alcove (signs stay clear of chutes and lockdown volumes)
	"L4Ledger/Secrets/OpenSecret": Vector3(25.8, 5.0, -80.0),
	"L4Ledger/Secrets/ToolSecret": Vector3(14.0, 8.5, -9.8),
	"L4Ledger/Signs/Sign_ArmoryNotice": Vector3(1.8, 12.0, -3.8),
}
## Degrees about Y: a Secret's door faces its local +Z.
const FIND_YAWS: Dictionary = {
	"L4Ledger/Secrets/OpenSecret": -90.0,
	"L4Ledger/Secrets/ToolSecret": 180.0,
}
## The Level 4 Remnants take Level 3's catalog ids (names, hints and meshes), as the Ledger counts them here.
const REMNANT_IDS: Dictionary = {
	"L4Ledger/Remnants/R1_TinCup": &"l3_ration_tag",
	"L4Ledger/Remnants/R2_Spectacles": &"l3_boot",
	"L4Ledger/Remnants/R3_KeyRing": &"l3_wedding_wire",
	"L4Ledger/Remnants/R4_Spoon": &"l3_work_card",
	"L4Ledger/Secrets/ToolSecret/PocketRemnant": &"l3_radio_battery",
}
## Level-space spots (feet) for the two toys: the start alcove and the far end of the exit run, clear of every chute.
const TOY_SPOTS: Dictionary = {
	"IntakeSign": Vector3(-1.8, 12.0, -0.6),
	"LandingSign": Vector3(-19.6, 0.0, -168.2),
}
## Past this z the player is in the Foundry's alcove: its unshadowed key light comes on (the hall is enclosed, so the
## outdoor sun alone would leave it flat).
const FOUNDRY_SEAM_Z := -102.6

## The Ledger reads this when a prop under this node reports Salvage.
var level_id: StringName = &"level_3"

@export var ambience_path: NodePath = NodePath("TraversalAmbience")
## #2156: off only for the "before" half of the reveal walk.
@export var reveal_pass: bool = true
@export var wreck_path: NodePath = NodePath("WreckBackdrop")
## Horizontal direction from the player to the wreck (straight ahead, -Z, as in every other level).
@export var wreck_direction: Vector3 = Vector3(0.0, 0.0, -1.0)

var _ambience: Node = null
var _wreck: Node3D = null
var _foundry_key: DirectionalLight3D = null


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
	Level1.paint_joins(self, JOIN_PAINT)
	_adopt_ledger()
	_move_l4_layer(get_node_or_null(^"Dressing"))
	_move_l4_layer(get_node_or_null(^"L4Ledger/Breakables"))
	_place_finds()


func _ready() -> void:
	_ambience = get_node_or_null(ambience_path)
	_wreck = get_node_or_null(wreck_path) as Node3D
	_foundry_key = get_node_or_null(^"A1Foundry/DirectionalLight3D") as DirectionalLight3D
	_drop_flat_shadows(self)
	if reveal_pass:
		L3Reveal.apply(self)  # #2156: the reveal walk's paint fixes
	# The Level 4 Ledger makes its cover crates in its own `_ready`, so they are relabelled here, not on entry.
	_pay_into_this_level(get_node_or_null(^"L4Ledger"))
	var unlocks: Node = get_node_or_null(^"Player/ToolUnlocks")
	if unlocks != null:
		unlocks.call(&"start_with", START_TOOLS)
	_light_the_foundry()


## The wreck is on the horizon: it keeps its distance and bearing, so it fills the same share of sky everywhere.
func _process(_delta: float) -> void:
	_light_the_foundry()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _wreck == null:
		return
	var ahead: Vector3 = wreck_direction.normalized() * float(_wreck.get("view_distance_m"))
	_wreck.global_position = Vector3(cam.global_position.x, _wreck.global_position.y, cam.global_position.z) + ahead
	if _ambience != null:
		var to_wreck: Vector3 = _wreck.global_position - cam.global_position
		_ambience.set("wreck_offset", to_wreck.normalized() * clampf(to_wreck.length(), 30.0, 80.0))


func _light_the_foundry() -> void:
	# The camera, not the body: it is the player's eye in play, and any other view (proof shots) sees it right too.
	var eye: Node3D = get_viewport().get_camera_3d()
	if eye == null:
		eye = get_node_or_null(^"Player") as Node3D
	if _foundry_key != null and eye != null:
		_foundry_key.visible = eye.global_position.z < FOUNDRY_SEAM_Z


## The Level 5 Ledger's Foundry props now pay into this level.
func _adopt_ledger() -> void:
	var ledger: Node = get_node_or_null(^"L3Ledger")
	if ledger == null:
		return
	_pay_into_this_level(ledger)
	for toy_name: String in TOY_SPOTS:
		var toy: Node3D = ledger.get_node_or_null(NodePath("Toys/" + toy_name)) as Node3D
		if toy != null:
			toy.position = (ledger as Node3D).transform.affine_inverse() * (TOY_SPOTS[toy_name] as Vector3)


func _pay_into_this_level(layer: Node) -> void:
	if layer == null:
		return
	for prop: Node in layer.find_children("*", "Node3D", true, false):
		if &"level_id" in prop:
			prop.set(&"level_id", level_id)


## Before they enter the tree: a Remnant and the Contraband ask the Ledger about their level as they ready.
func _place_finds() -> void:
	_pay_into_this_level(get_node_or_null(^"L4Ledger"))
	for path: String in FIND_SPOTS:
		var find: Node3D = get_node_or_null(NodePath(path)) as Node3D
		if find == null:
			continue
		var local := Transform3D(Basis(Vector3.UP, deg_to_rad(float(FIND_YAWS.get(path, 0.0)))), FIND_SPOTS[path] as Vector3)
		# into the parent's space: the level sits at the origin and nothing is in the tree yet
		var chain: Array[Node3D] = []
		var parent: Node = find.get_parent()
		while parent != self:
			chain.push_front(parent as Node3D)
			parent = parent.get_parent()
		for step: Node3D in chain:
			local = step.transform.affine_inverse() * local
		find.transform = local
	for path: String in REMNANT_IDS:
		var remnant: Node = get_node_or_null(NodePath(path))
		if remnant != null:
			remnant.set(&"remnant_id", REMNANT_IDS[path])


## The Level 4 props (dressing camps, Ledger) of the two arenas kept here move with them; the walk ones go.
## Node names start with the arena they belong to ("A1...", "Yard..."), or are listed in `L4_LEDGER_SPOTS`.
func _move_l4_layer(layer: Node) -> void:
	if layer == null:
		return
	for prop: Node in layer.get_children():
		if FIND_SPOTS.has("%s/%s" % [get_path_to(layer), prop.name]):
			continue
		var moved: bool = false
		var label: String = L4_LEDGER_SPOTS.get(prop.name, String(prop.name))
		for prefix: String in L4_PIECES:
			var piece: Node3D = get_node_or_null(NodePath(String(L4_PIECES[prefix][0]))) as Node3D
			if piece != null and label.begins_with(prefix):
				var was: Transform3D = L4_PIECES[prefix][1]
				(prop as Node3D).transform = piece.transform * was.affine_inverse() * (prop as Node3D).transform
				moved = true
				break
		if not moved:
			layer.remove_child(prop)
			prop.free()


## #782: floors, ceilings, scatter and tiny CSG pieces stop casting into the sun's shadow map; walls and
## cover keep casting. Per-piece pass so the piece scenes stay untouched.
const NO_SHADOW_WORDS: Array[String] = ["floor", "ceiling", "scatter", "litter", "laundry", "decal", "silt", "rubble", "debris"]
## The Foundry is baked (#1808): its meshes are merged by material, so its floors, pit floor and ceiling are
## found by material name instead of by piece name.
const FOUNDRY_FLAT_MATERIALS: Array[String] = ["m_floor", "m_slag", "m_ceiling"]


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

	var foundry: Node = root.get_node_or_null(^"A1Foundry")
	if foundry == null:
		return
	for n: Node in foundry.find_children("BakedMesh_*", "MeshInstance3D", true, false):
		for label: String in FOUNDRY_FLAT_MATERIALS:
			if String(n.name).ends_with(label):
				(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
